#!/usr/bin/env bash
set -euo pipefail

session=
packages=1
login=1
sddm=0
usage() {
    printf '%s\n' 'Usage: install.sh [--session dwm|hyprland|both] [--skip-packages] [--no-login] [--sddm]'
}
while (($#)); do
    case "$1" in
        --session) session=${2:?Missing session name}; shift ;;
        --skip-packages) packages=0 ;;
        --no-login) login=0 ;;
        --sddm) sddm=1 ;;
        -h|--help) usage; exit ;;
        *) usage >&2; exit 2 ;;
    esac
    shift
done
if [[ -z $session ]]; then
    printf 'Choose a session\n  1. DWM (X11)\n  2. Hyprland (Wayland)\n  3. Both\nSelection: '
    read -r selection </dev/tty
    case "$selection" in
        1) session=dwm ;; 2) session=hyprland ;; 3) session=both ;;
        *) printf 'Choose 1, 2, or 3.\n' >&2; exit 2 ;;
    esac
fi
case "$session" in dwm|hyprland|both) ;; *) usage >&2; exit 2 ;; esac
if ((EUID == 0)); then
    printf 'Run this installer as the desktop user. It requests sudo for system changes.\n' >&2
    exit 1
fi

if ((packages)); then
    common=(git alacritty rofi python python-gobject gtk3 ttf-jetbrains-mono-nerd brightnessctl udisks2 libpulse networkmanager nm-connection-editor bluez bluez-utils blueman)
    if [[ $session != hyprland ]]; then
        common+=(base-devel libx11 libxinerama libxft libxrender libxi libxrandr fontconfig freetype2 imlib2
                 xorg-server xorg-xinit xorg-xrandr xorg-xrdb xorg-xset xorg-xsetroot xorg-setxkbmap xorg-xinput dash feh slock xcompmgr)
        if ! command -v eww >/dev/null; then
            common+=(rust libdbusmenu-gtk3)
        fi
    fi
    if [[ $session != dwm ]]; then
        common+=(hyprland hyprlock hypridle swaybg swayidle grim slurp wl-clipboard gtk-layer-shell python-cairo
                 xdg-desktop-portal-hyprland xdg-desktop-portal-gtk)
    fi
    if ((sddm)); then common+=(sddm); fi
    sudo pacman -S --needed "${common[@]}" </dev/tty
fi

config=${XDG_CONFIG_HOME:-$HOME/.config}
source=${BASH_SOURCE[0]:-}
if [[ -n $source && -f $source && -f $(dirname -- "$source")/scripts/session/run.sh ]]; then
    project=$(cd -- "$(dirname -- "$source")" && pwd -P)
else
    project="$config/KestrelDesk"
    if [[ ! -e $project ]]; then
        mkdir -p -- "$config"
        git clone https://github.com/ib699/kestreldesk.git "$project"
    fi
fi
if [[ ! -x $project/scripts/session/run-hyprland.sh ]]; then
    printf 'The checkout at %s does not contain this installer version.\n' "$project" >&2
    exit 1
fi

scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
write_session() {
    local directory=$1 filename=$2 title=$3 launcher=$4 escaped command target
    target="$directory/$filename"
    # Escape field-code percent signs. LightDM's Xsession wrapper needs a bare
    # path for simple commands because it expands its arguments with exec $@.
    [[ $launcher != *$'\n'* && $launcher != *$'\r'* && $launcher != *'"'* &&
       $launcher != *'\'* && $launcher != *'$'* && $launcher != *'`'* ]] || {
        printf 'The checkout path contains characters unsupported by the session entry.\n' >&2
        exit 1
    }
    escaped=${launcher//%/%%}
    command=$escaped
    if [[ ! $command =~ ^[[:alnum:]_./+-]+$ ]]; then
        command="\"$escaped\""
    fi
    if [[ -e $target || -L $target ]]; then
        # Replace only the original installer entry, preserving local edits.
        if [[ $directory != */wayland-sessions || -L $target ]] ||
           ! printf '[Desktop Entry]\nName=%s\nExec="%s"\nType=Application\n' "$title" "$escaped" | cmp -s - "$target"; then
            printf 'Keeping the existing session entry %s\n' "$target"
            return
        fi
    fi
    {
        printf '[Desktop Entry]\nName=%s\nExec=%s\nType=Application\n' "$title" "$command"
        if [[ $directory == */wayland-sessions ]]; then
            printf 'DesktopNames=Hyprland\n'
        fi
    } >"$scratch/$filename"
    sudo install -Dm644 -- "$scratch/$filename" "$target" </dev/tty
}

if [[ $session != hyprland ]]; then
    make -C "$project/KestrelDesk"
    mkdir -p -- "$HOME/.local/bin"
    pending=$(mktemp "$HOME/.local/bin/.kestreldesk-install.XXXXXX")
    trap 'rm -rf -- "$scratch"; rm -f -- "$pending"' EXIT
    install -m755 -- "$project/KestrelDesk/dwm" "$pending"
    mv -fT -- "$pending" "$HOME/.local/bin/kestreldesk"
    if ! command -v eww >/dev/null && [[ ! -x $HOME/.local/bin/eww ]]; then
        git clone --depth 1 --branch v0.6.0 https://github.com/elkowar/eww.git "$scratch/eww"
        (cd "$scratch/eww" && cargo build --release --locked --no-default-features --features x11)
        install -Dm755 "$scratch/eww/target/release/eww" "$HOME/.local/bin/eww"
    fi
    mkdir -p -- "$config"
    if [[ ! -e $config/eww && ! -L $config/eww ]]; then
        ln -s -- "$project/config/eww" "$config/eww"
    fi
    if ((login)); then
        write_session /usr/share/xsessions kestreldesk.desktop KestrelDesk "$project/scripts/session/run.sh"
    fi
fi

if [[ $session != dwm ]]; then
    KESTRELDESK_DIR="$project" Hyprland --verify-config -c "$project/config/hyprland/hyprland.lua"
    if [[ ! -e $config/hypr && ! -L $config/hypr ]]; then
        mkdir -p -- "$config"
        ln -s -- "$project/config/hyprland" "$config/hypr"
    elif [[ -d $config/hypr && ! -L $config/hypr && ! -e $config/hypr/hyprland.lua && ! -L $config/hypr/hyprland.lua ]]; then
        ln -s -- "$project/config/hyprland/hyprland.lua" "$config/hypr/hyprland.lua"
    fi
    if ((login)); then
        write_session /usr/share/wayland-sessions kestreldesk-hyprland.desktop 'KestrelDesk (Hyprland)' "$project/scripts/session/run-hyprland.sh"
    fi
    printf 'TTY launch command\n  %q\n' "$project/scripts/session/run-hyprland.sh"
fi
if ((sddm)); then
    sudo systemctl enable --force sddm.service </dev/tty
    printf 'SDDM will be used after reboot.\n'
fi
printf 'KestrelDesk installed from %s\n' "$project"
