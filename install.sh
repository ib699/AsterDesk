#!/usr/bin/env bash
set -euo pipefail

session=
packages=1
login=1
sddm=0
extras=0
build_eww=0
usage() {
    printf '%s\n' \
        'Usage: install.sh [--session dwm|hyprland|both] [--extras] [--build-eww] [--skip-packages] [--no-login] [--sddm]' \
        '  --extras      Add networking, Bluetooth, USB, audio, and desktop utilities.' \
        '  --build-eww   Build the optional Quick Settings panel for DWM.'
}
while (($#)); do
    case "$1" in
        --session) session=${2:?Missing session name}; shift ;;
        --extras) extras=1 ;;
        --build-eww) build_eww=1 ;;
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

if [[ $session == hyprland ]] && ((build_eww)); then
    printf '%s\n' '--build-eww is available for DWM sessions.' >&2
    exit 2
fi

config=${XDG_CONFIG_HOME:-$HOME/.config}
source=${BASH_SOURCE[0]:-}
if [[ -n $source && -f $source && -f $(dirname -- "$source")/dwm/start.sh ]]; then
    project=$(cd -- "$(dirname -- "$source")" && pwd -P)
else
    project="$config/AsterDesk"
fi
if command -v eww >/dev/null || [[ -x $HOME/.local/bin/eww ]]; then
    build_eww=0
fi

if ((packages)); then
    required=(alacritty quickshell ttf-jetbrains-mono-nerd xkeyboard-config)
    if [[ ! -e $project ]] && ! command -v git >/dev/null; then
        required+=(git)
    fi
    if [[ $session != hyprland ]]; then
        required+=(gcc make libxinerama libxft libxrender libxi libxrandr imlib2
                   xorg-server xorg-xinit xorg-xrandr xorg-xrdb xorg-xset xorg-xsetroot
                   xorg-setxkbmap rofi feh slock)
        if ((extras)); then required+=(xorg-xinput xcompmgr flameshot); fi
        if ((build_eww)); then
            required+=(pkgconf rust libdbusmenu-gtk3)
            if [[ -e $project ]] && ! command -v git >/dev/null; then required+=(git); fi
        fi
    fi
    if [[ $session != dwm ]]; then
        required+=(hyprland fuzzel hyprlock hypridle swaybg upower)
        if ((extras)); then
            required+=(grim slurp wl-clipboard xdg-desktop-portal-hyprland xdg-desktop-portal-gtk)
        fi
    fi
    if ((extras)); then
        required+=(brightnessctl udisks2 libpulse networkmanager nm-connection-editor
                   bluez bluez-utils blueman thunar libnotify)
    fi
    if ((sddm)); then required+=(sddm); fi
    if ! command -v sudo >/dev/null; then
        printf '%s\n' 'Install sudo and grant your desktop user access, or use --skip-packages --no-login with packages already installed.' >&2
        exit 1
    fi
    sudo pacman -S --needed "${required[@]}" </dev/tty
fi

if [[ ! -e $project ]]; then
    mkdir -p -- "$config"
    git clone https://github.com/ib699/AsterDesk.git "$project"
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
    if ((build_eww)); then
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
