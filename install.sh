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
    common=(git alacritty python python-gobject gtk3 ttf-jetbrains-mono-nerd brightnessctl udisks2 libpulse networkmanager nm-connection-editor bluez bluez-utils blueman)
    if [[ $session != hyprland ]]; then
        common+=(rofi base-devel libx11 libxinerama libxft libxrender libxi libxrandr fontconfig freetype2 imlib2
                 xorg-server xorg-xinit xorg-xrandr xorg-xrdb xorg-xset xorg-xsetroot xorg-setxkbmap xorg-xinput dash feh slock xcompmgr)
        if ! command -v eww >/dev/null; then
            common+=(rust libdbusmenu-gtk3)
        fi
    fi
    if [[ $session != dwm ]]; then
        common+=(hyprland quickshell upower fuzzel hyprlock hypridle swaybg thunar grim slurp wl-clipboard libnotify
                 xdg-desktop-portal-hyprland xdg-desktop-portal-gtk)
    fi
    if ((sddm)); then common+=(sddm); fi
    sudo pacman -S --needed "${common[@]}" </dev/tty
fi

config=${XDG_CONFIG_HOME:-$HOME/.config}
source=${BASH_SOURCE[0]:-}
if [[ -n $source && -f $source && -f $(dirname -- "$source")/dwm/start.sh ]]; then
    project=$(cd -- "$(dirname -- "$source")" && pwd -P)
else
    project="$config/AsterDesk"
    if [[ ! -e $project ]]; then
        mkdir -p -- "$config"
        git clone https://github.com/ib699/AsterDesk.git "$project"
    fi
fi
if [[ ! -x $project/hyprland/start.sh ]]; then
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
        printf 'Keeping the existing session entry %s\n' "$target"
        return
    fi
    {
        printf '[Desktop Entry]\nName=%s\nExec=%s\nType=Application\n' "$title" "$command"
        if [[ $directory == */wayland-sessions ]]; then
            printf 'DesktopNames=Hyprland\n'
        fi
    } >"$scratch/$filename"
    sudo install -Dm644 -- "$scratch/$filename" "$target" </dev/tty
}

link_config() {
    local target=$1 link=$2 previous=$3 current
    if [[ -L $link ]]; then
        current=$(readlink -- "$link")
        if [[ $current != /* ]]; then
            current=$(dirname -- "$link")/$current
        fi
        current=$(realpath -ms -- "$current")
        if [[ $current == "$previous" ]]; then
            ln -sfnT -- "$target" "$link"
        fi
    elif [[ ! -e $link ]]; then
        mkdir -p -- "$(dirname -- "$link")"
        ln -s -- "$target" "$link"
    fi
}

if [[ $session != hyprland ]]; then
    make -C "$project/dwm"
    mkdir -p -- "$HOME/.local/bin"
    pending=$(mktemp "$HOME/.local/bin/.asterdesk-install.XXXXXX")
    trap 'rm -rf -- "$scratch"; rm -f -- "$pending"' EXIT
    install -m755 -- "$project/dwm/dwm" "$pending"
    mv -fT -- "$pending" "$HOME/.local/bin/asterdesk"
    if ! command -v eww >/dev/null && [[ ! -x $HOME/.local/bin/eww ]]; then
        git clone --depth 1 --branch v0.6.0 https://github.com/elkowar/eww.git "$scratch/eww"
        (cd "$scratch/eww" && cargo build --release --locked --no-default-features --features x11)
        install -Dm755 "$scratch/eww/target/release/eww" "$HOME/.local/bin/eww"
    fi
    link_config "$project/dwm/eww" "$config/eww" \
        "$project/config/eww"
    if ((login)); then
        write_session /usr/share/xsessions asterdesk.desktop AsterDesk "$project/dwm/start.sh"
    fi
fi

if [[ $session != dwm ]]; then
    ASTERDESK_DIR="$project" Hyprland --verify-config -c "$project/hyprland/hyprland.lua"
    if [[ -d $config/hypr && ! -L $config/hypr ]]; then
        link_config "$project/hyprland/hyprland.lua" "$config/hypr/hyprland.lua" \
            "$project/config/hyprland/hyprland.lua"
    else
        link_config "$project/hyprland" "$config/hypr" \
            "$project/config/hyprland"
    fi
    if ((login)); then
        write_session /usr/share/wayland-sessions asterdesk-hyprland.desktop 'AsterDesk (Hyprland)' "$project/hyprland/start.sh"
    fi
    printf 'TTY launch command\n  %q\n' "$project/hyprland/start.sh"
fi
if ((sddm)); then
    sudo systemctl enable --force sddm.service </dev/tty
    printf 'SDDM will be used after reboot.\n'
fi
printf 'AsterDesk installed from %s\n' "$project"
