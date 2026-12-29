# AsterDesk

A keyboard-first Arch Linux desktop with [ChadWM](https://github.com/siduck/chadwm)-based DWM and Hyprland sessions. Both share six workspaces, a Quickshell bar, Quick Settings, and one Settings app.

## Screenshots

### Hyprland desktop

![AsterDesk desktop with the Quickshell bar and Quick Settings open](assets/screenshots/desktop-quick-settings.png)

<details>
<summary>Quick Settings close-up</summary>

![Battery, audio, brightness, radios, Night Light, and Airplane Mode in Quick Settings](assets/screenshots/quick-settings.png)

</details>

### AsterDesk Settings

![Display arrangement, resolution, and scaling controls](assets/screenshots/settings-displays.png)

<details>
<summary>More Settings pages</summary>

![Battery, power profile, automatic lock, and display timeout settings](assets/screenshots/settings-power.png)

![Audio input and output devices with volume and mute controls](assets/screenshots/settings-sound.png)

![Desktop palettes and matching wallpaper thumbnails](assets/screenshots/settings-wallpaper-picker.png)

![Keyboard shortcuts grouped by category](assets/screenshots/settings-keyboard.png)

![Wi-Fi, Ethernet, and Bluetooth overview](assets/screenshots/settings-connections.png)

![Mouse and touchpad controls](assets/screenshots/settings-pointer.png)

![Fuzzel palette and Rofi theme settings](assets/screenshots/settings-rofi-picker.png)

</details>

## Install on Arch Linux

Run the installer as your desktop user. It asks which session to install and uses sudo for packages and login entries.

```sh
curl -fsSL https://raw.githubusercontent.com/ib699/AsterDesk/main/install.sh | bash
```

### Install from a clone

```sh
git clone https://github.com/ib699/AsterDesk.git ~/.config/AsterDesk
cd ~/.config/AsterDesk
./install.sh --session both --extras
```

Use `--session dwm` or `--session hyprland` for one session. Hyprland uses the Lua config supported by Hyprland 0.57. `--extras` adds networking, Bluetooth, audio, USB, and other desktop utilities.

Choose **AsterDesk** for DWM or **AsterDesk (Hyprland)** at login. To start from a text console, use the command for your session.

- **DWM** — `startx "$HOME/.config/AsterDesk/dwm/start.sh"`
- **Hyprland** — `~/.config/AsterDesk/hyprland/start.sh`

### Optional packages

| Feature | Arch packages |
| --- | --- |
| Wi-Fi, Ethernet, and advanced network settings | `networkmanager`, `nm-connection-editor` |
| Bluetooth | `bluez`, `bluez-utils`, `blueman` |
| USB mounting | `udisks2`, plus `udiskie` for automatic mounting |
| Audio and brightness | `libpulse`, `brightnessctl` |

Enable `NetworkManager.service` and `bluetooth.service` if you use those services. DWM falls back to its built-in bar if Quickshell exits. Add `--build-eww` to install the optional panel for that bar.

## Shortcuts

| Keys | Action |
| --- | --- |
| Alt+C / Alt+Enter | Open the app launcher / terminal |
| Alt+Shift+S / Alt+Ctrl+U | Open Settings / Quick Settings |
| Alt+1 through Alt+6 | Switch workspace |
| Alt+, / Alt+. | Focus the previous / next monitor |
| Alt+P | Refresh displays |
| Alt+Space | Toggle layouts |
| Alt+U / Alt+Shift+U | Mount / unmount a USB drive |
| Alt+Shift+T / Alt+V | Open Appearance / Stashd clipboard history |
| Shift+Space | Switch keyboard layout |
| F6 / F7 | Lower / raise brightness |
| Alt+L / Alt+Ctrl+Q | Lock and request hibernation / end the session |

Click the clock for the calendar and notifications, or the system icons for Quick Settings. In DWM, **Alt+Shift+F** opens Monocle, **Alt+T** returns to tiling, and **Alt+J/K** switches windows. **Alt+Shift+J/K** reorders tabs, and **Alt+Ctrl+W** changes tab bar visibility.

## Settings

- **Connections** manages Wi-Fi and Bluetooth and shows network details.
- **Displays** sets the arrangement, resolution, and scale. Confirm changes within 10 seconds to keep them.
- **Keyboard** manages layouts and shortcuts. After rebuilding DWM shortcuts, choose **Reload DWM**. Press **F5** to reload Settings.
- **Appearance** sets the palette, wallpaper, GTK theme, launcher, and window buttons. Download [ML4W wallpapers](https://github.com/mylinuxforwork/wallpaper) from the wallpaper gallery. [Shikai](https://github.com/TheWisker/Shikai) wallpapers appear when its greeter is installed.
- **USB drives** mounts drives at `~/media` and can enable automatic mounting with UDiskie.

## Project layout

- [`dwm/`](dwm/) and [`hyprland/`](hyprland/) contain the session configs. The [shared Quickshell bar](hyprland/quickshell/) lives under `hyprland/`.
- [`settings/`](settings/) contains the Settings app. [`scripts/`](scripts/) contains the shared shell helpers.
- [`themes/`](themes/) and [`assets/`](assets/) contain palettes, wallpapers, and screenshots.
