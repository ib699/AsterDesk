# AsterDesk

AsterDesk is a keyboard-first Linux desktop with a DWM session based on [ChadWM](https://github.com/siduck/chadwm) and a Hyprland session for Wayland. Both use six workspaces, Quick Settings, and one app for connections, displays, power, themes, and shortcuts.

[Screenshots](#screenshots) · [Install](#install-on-arch-linux) · [Shortcuts](#shortcuts) · [Connections](#connections) · [Themes](#wallpapers-and-bar-themes) · [Project layout](#project-layout)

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

Run the installer as your desktop user. It prompts for **DWM**, **Hyprland**, or **Both** and requests sudo for packages and session entries.

```sh
curl -fsSL https://raw.githubusercontent.com/ib699/AsterDesk/main/install.sh | bash
```

You can also install from a checkout.

```sh
git clone https://github.com/ib699/AsterDesk.git ~/.config/AsterDesk
cd ~/.config/AsterDesk
./install.sh --session both
```

Use `--session dwm` or `--session hyprland` for one session. Hyprland uses the Lua configuration supported by Hyprland 0.57. The installer uses your existing checkout when run from a clone. It preserves existing Eww links and customized AsterDesk login entries.

The default install includes the selected session, bar, launcher, terminal, lock screen, and AsterDesk Settings. On a minimal Arch install, set up your network connection and sudo access before running the installer. Use the feature table below to install individual tools as needed.

- Add `--extras` for NetworkManager, Bluetooth, USB, audio controls, Thunar, and other desktop utilities.
- DWM and Hyprland share a Quickshell bar, calendar, and Quick Settings. DWM's built-in bar returns if Quickshell exits. Add `--build-eww` to install the optional Quick Settings panel for the built-in bar.
- Use `--skip-packages` if the dependencies are already installed. Use `--no-login` to launch from a TTY without registering a login entry.

### Start DWM

Select **AsterDesk** in an X11 login manager, or run this from a text console.

```sh
startx "$HOME/.config/AsterDesk/dwm/start.sh"
```

### Start Hyprland

Log out of DWM before selecting **AsterDesk (Hyprland)** at the login screen. With LightDM’s default Arch session wrapper, keep the checkout path free of spaces. To repair the login entry from an earlier install, run `./install.sh --session hyprland --skip-packages` from the checkout. To use SDDM, pass `--sddm` to the installer. This changes the default display manager for the next boot. [SDDM on Arch](https://wiki.archlinux.org/title/SDDM)

To start Hyprland from a text console, press **Ctrl+Alt+F3** and sign in at the console before running

```sh
~/.config/AsterDesk/hyprland/start.sh
```

Hyprland uses Quickshell for the bar, Quick Settings, notifications, the calendar, and Monocle tabs. Fuzzel launches apps, Hyprlock and Hypridle manage locking and idle time, Swaybg sets wallpaper, and Thunar opens files.

Click the clock to open notification history on the left and the calendar on the right. Banners appear at the top center for two seconds. Use **Do Not Disturb** to hide banners while keeping notifications in the list. Click the muted bell beside the clock to restore banners. Click the grouped network, sound, battery, and power icons to open Quick Settings. The header shows battery charge alongside Settings, Lock, and Power. Open Wi-Fi or Bluetooth inside the panel to connect or right-click a connected row to disconnect. The sound controls include volume, mute, and output selection. Click the layout icon beside the keyboard indicator or press **Alt+Space** to switch between tiling and Monocle. Press **Alt+Ctrl+Q** to leave the session.

The installer links `~/.config/hypr` and `~/.config/eww` directly to their session folders when available. Both sessions use the Quickshell Settings app in [`settings/`](settings/). Display and theme preferences are saved per user.

The Quickshell design draws from [Minflair](https://github.com/t4lentles5/minflair) and [OkShell](https://github.com/JohnOberhauser/OkShell). Settings takes inspiration for its rounded panels and short transitions from [shell-fedora-hyprland](https://github.com/mj42584/shell-fedora-hyprland).

## Enable the features you use

| Feature | Arch packages | Setup |
| --- | --- | --- |
| Wi-Fi and Ethernet | `networkmanager`, `nm-connection-editor` | NetworkManager must manage the adapters. The editor package opens advanced settings. |
| Bluetooth | `bluez`, `bluez-utils`, `blueman` | Start `bluetooth.service`. Blueman handles pairing prompts. |
| AsterDesk Settings | `quickshell` | Shared by Hyprland and DWM. Rebuilding a system-wide DWM install may require `sudo`. |
| USB drives | `udisks2`, `polkit` | Uses the permissions of your active local desktop session. |
| USB automount | `udiskie` | Optional. Enable it as described under [USB drives](#usb-drives). |
| Mouse & touchpad | `xorg-xinput` on DWM | Hyprland uses its native input settings. |
| Audio | `libpulse` | Provides `pactl`. Use a running PulseAudio server or PipeWire with `pipewire-pulse` and `wireplumber`. |
| Brightness | `brightnessctl` | Requires a backlight device. If installed, `xorg-xbacklight` also sets the initial brightness on supported displays. |
| Lock and sleep | `slock` on DWM, `hyprlock` and `hypridle` on Hyprland | AsterDesk uses systemd for suspend and hibernate. Configure hibernation on your system before using it. |
| Update count | `pacman-contrib` | Adds the `checkupdates` command used by the bar. |
| Shadows and transparency | `xcompmgr` | Starts automatically when installed. |
| Extra shortcuts | `flameshot`, `chromium`, `thunar` | Powers Print Screen, Alt+D, and Alt+E respectively. |

If you're setting up Bluetooth, run `sudo systemctl enable --now bluetooth.service`. If NetworkManager is your chosen network manager, run `sudo systemctl enable --now NetworkManager.service`. Migrate any existing connections before switching from another network service.

## Shortcuts

| Keys | Action |
| --- | --- |
| Alt+Ctrl+U | Toggle Quick Settings |
| Alt+U | Mount a USB drive at `~/media` |
| Alt+Shift+U | Unmount the USB drive from `~/media` or select a privately mounted USB drive |
| Alt+Shift+T | Open the desktop theme switcher |
| Alt+V | Open Stashd clipboard history when installed |
| Alt+Shift+S | Open AsterDesk Settings |
| Alt+Enter | Open Alacritty |
| Alt+C | Open Rofi on DWM or Fuzzel on Hyprland |
| Alt+1 to Alt+6 | Switch workspace |
| Alt+, / Alt+. | Focus the previous or next monitor |
| Alt+P | Refresh the display layout |
| F6 / F7 | Lower or raise brightness |
| Alt+L | Lock and request hibernation |
| Alt+Ctrl+Q | End the session |

Click the network, Bluetooth, audio, or power icon in the bar or press **Alt+Ctrl+U** to open Quick Settings. Wi-Fi refreshes in the background when the panel opens. Use the Wi-Fi and Bluetooth arrows to browse connections and right-click a connected row for **Disconnect**. Select **AsterDesk Settings** to open the Connections page.

In Hyprland, **Alt+L** locks the screen when hibernation is unavailable. **Lock** in Quick Settings locks without requesting sleep. The lock screen uses your current wallpaper.

Click the keyboard layout code in the bar or press **Shift+Space** to cycle through your layouts.

The bar shows workspaces as dots. Larger dots indicate open windows. The active workspace uses a rounded accent marker. Click a dot or use **Alt+1** through **Alt+6**.

Install Stashd and enable its user service to use **Alt+V**. The clipboard picker opens at the pointer. Type to filter and press **Enter** to paste, or press **Esc** to clear the search and close the picker. [Stashd installation guide](https://github.com/d7omdev/stashd#install)

### Keyboard layouts and shortcuts

Open **Keyboard** in AsterDesk Settings to add, remove, or reorder up to four layouts. Select **Apply layouts** to use the new order in your current session and save it for both sessions. The first layout is the default.

Choose **Keyboard shortcuts** on that page to edit bindings. Open it directly with `~/.config/AsterDesk/settings/run.sh --shortcuts`. Browse by category or search by action or key combination. Press **Ctrl+F** to focus shortcut search or **Ctrl+K** to find a Settings section.

Click a shortcut row to edit it. Record a new combination or type it if the desktop already captures those keys. Conflicts appear in the editor before you assign a shortcut. Use **Select multiple** to batch-edit shortcuts, or open **Edited** to review or undo pending changes.

On Hyprland, select **Apply Shortcuts** to reload the bindings immediately. On DWM, select **Apply & Rebuild** to compile and install your changes. Enter your sudo password in Alacritty if prompted. After installation, choose **Reload DWM** to apply the new shortcuts in the current session, or **Later** to apply them at the next DWM start. If you are upgrading an older running DWM build, press **Alt+Shift+R** once to load the updated build.

Press **F5** in AsterDesk Settings to reload the app and reopen the same page. From a terminal, run `~/.config/AsterDesk/settings/run.sh --reload`.

### Connections

Open **AsterDesk Settings → Connections** for a quick status overview. Choose **Wi-Fi & Ethernet** or **Bluetooth** for the matching controls. Use the back arrow in the header to return to Connections.

- **Wi-Fi & Ethernet** groups active, nearby, and saved connections. Use **Refresh Wi-Fi** to scan. Open a Wi-Fi or Ethernet row to see live IPv4 and IPv6 addresses, the IPv4 subnet and mask, gateways, DNS servers, and adapter details. Network values can be selected and copied. Use **Connect** or **Disconnect** beside a Wi-Fi row, or expand a saved profile to forget it. **Network settings** opens the editor for static IPs, VPNs, and other advanced configuration.
- **Bluetooth** groups connected, paired, and available devices. Use **Scan for devices** to discover devices. Connect, pair, or disconnect directly from a row. Expand it for the device address, trust status, and battery level when BlueZ reports one. **Bluetooth settings** opens Blueman.

### DWM Monocle and window tabs

Monocle stacks the tiled windows on the current workspace so the focused window fills the available space. With two or more windows open, a tab bar appears at the bottom. Click a tab to switch windows. Each layout has a bar icon from the bundled font requirement. Monocle uses a single-window icon with the window count beside it. [Nerd Fonts icon reference](https://www.nerdfonts.com/cheat-sheet)

| Keys | Action |
| --- | --- |
| Alt+Shift+F | Switch to Monocle |
| Alt+T | Return to regular tiling |
| Alt+J / Alt+K | Focus the next or previous window |
| Alt+Shift+J / Alt+Shift+K | Move the focused window forward or backward in the tab order |
| Alt+Ctrl+W | Switch the bottom tab bar between automatic and hidden |
| Alt+Space | Toggle between the current and previous layout for this workspace |

### USB drives

In **AsterDesk Settings → USB drives**, choose **Mount** beside an available drive. Mounted drives show their location and have **Open folder** and **Unmount** actions. A manual mount is accessible at `~/media`, which must be empty before mounting. Drives mounted by UDiskie appear here with their own paths under `/run/media/$USER`.

**Alt+U** mounts a USB drive. If several USB filesystems are available, pick one in Rofi on DWM or Fuzzel on Hyprland. While a drive is mounted, a USB icon appears beside the keyboard indicator. Press **Alt+Shift+U** and wait for confirmation before unplugging it. The shortcut unmounts `~/media` first and offers a picker if several other USB drives are mounted. You can also run [`usb-media.sh`](scripts/hardware/usb-media.sh) with `mount` or `unmount` from your terminal.

For automatic mounting, install [UDiskie](https://archlinux.org/packages/extra/any/udiskie/) and turn on **Automatic mounting** in Settings. To enable it from the terminal for the next login, run the commands below.

```sh
sudo pacman -S udiskie
mkdir -p "${XDG_STATE_HOME:-$HOME/.local/state}/AsterDesk"
touch "${XDG_STATE_HOME:-$HOME/.local/state}/AsterDesk/usb-automount"
```

Sign out and back in to start UDiskie. It mounts media as your desktop user. The manual controls also work with USB drives mounted automatically.

### Displays

Open **AsterDesk Settings → Displays** and choose Extend, Mirror, Primary display only, External display only, or Selected display only. The diagram uses each monitor’s reported physical dimensions and shows its diagonal size. Select a screen to edit its resolution or scale. You can preview changes to several screens together. Mirror mode uses a resolution shared by all connected displays and a single scale. External-only falls back to the built-in display when the external display is unplugged.

After applying a change, select **Keep Changes** within 10 seconds or AsterDesk restores the previous layout. Confirmed settings are restored at login and when displays reconnect. **Alt+P** reapplies the saved layout.

### Power

Open **AsterDesk Settings → Power** to see charge, battery health, and estimated time remaining when the hardware reports it. Choose a power profile and select **Apply Profile**. The app uses the system power profiles service when available and otherwise offers the profiles exposed by the firmware. Applying a firmware profile may require administrator authorization. [Power profiles API](https://upower.pages.freedesktop.org/power-profiles-daemon/gdbus-org.freedesktop.UPower.PowerProfiles.html) · [Linux firmware profiles](https://www.kernel.org/doc/html/latest/userspace-api/sysfs-platform_profile.html)

In Hyprland, **Automatically lock after** opens the lock screen after your chosen period of inactivity. Choose a preset, enter a custom number of minutes, or choose **Never** to turn automatic locking off. The lock timer is independent of the display timeout.

Under **Turn off display after**, choose a timeout preset, **Never**, or **Custom**. Apply the change with **Apply timeout**. The timeout is saved for future logins. [ArchWiki display power management](https://wiki.archlinux.org/title/Display_Power_Management_Signaling)

### System controls

- **Brightness & Night Light** adjusts the built-in backlight with `brightnessctl`. In Hyprland, use Night Light manually or set start and end times. The filter applies to the rendered screen and can appear in captures.
- **Sound** selects PipeWire speakers, headphones, or a microphone and adjusts their volume and mute state.
- **Notifications** manages banner visibility, duration, and Do Not Disturb for the Hyprland calendar and bar.
- **Date & Time** manages time synchronization, the time zone, and manual clock entry. **Region & Language** sets the system language and regional formats using glibc locales. System-wide changes may prompt for administrator authorization.
- **Airplane Mode** in Hyprland Quick Settings blocks Wi-Fi, Bluetooth, and mobile broadband. Turning it off restores the radios that were enabled before.

### Mouse & touchpad

Open **AsterDesk Settings → Mouse & Touchpad** to adjust pointer speed, natural scrolling, and tap-to-click. Use **Apply changes** to save or **Discard changes** to return to the last saved values. The available controls follow your libinput devices. Saved preferences are applied at login.

## Wallpapers and bar themes

Press **Alt+Shift+T** to open **Appearance**, then choose **Desktop palette & wallpaper**. Select a desktop palette to filter the wallpaper gallery immediately. Choose **All wallpapers** or **Shikai** to browse another collection, or search by name. Use **Apply palette**, **Apply wallpaper**, or **Apply both** to save your choices. Selecting a palette keeps your current wallpaper until you choose a different one and apply it.

The active desktop palette also sets the background, panel colors, and controls throughout AsterDesk Settings. Under **Appearance → Window controls**, move the title-bar buttons to the left or right and choose which of Minimize, Maximize, and Close to show.

Open **Launcher** to preview or apply a Rofi theme. Fuzzel on Hyprland follows the desktop palette. The bundled **LinUtil** option comes from the SideTab Nord configuration used by earlier LinUtil releases. [DWM Titus theme source](https://github.com/ChrisTitusTech/dwm-titus/blob/8a178bcf7aff2c79061ea1997d3d4dc9cdb5aad0/config/rofi/themes/sidetab-nord.rasi)

On **App themes**, choose one of the bundled DWM Titus themes and select **Apply GTK theme**. Reopen GTK applications to see the change. [DWM Titus GTK themes](https://github.com/ChrisTitusTech/dwm-titus/tree/8e98f59093028fa695fdea64a1b2bbad345088a9/assets/themes)

If the Shikai LightDM greeter is installed, its login wallpapers also appear in **Appearance → Desktop palette & wallpaper**. Choose **Shikai**, select an image, and choose **Apply wallpaper** to use it on your desktop. Shikai’s login-screen shuffle is controlled from the greeter. [Shikai](https://github.com/TheWisker/Shikai)

The gallery includes the **220 images** in the [ML4W wallpaper collection](https://github.com/mylinuxforwork/wallpaper) at the pinned revision. Curated images appear first in each palette, followed by images grouped by color similarity. Choose **Download missing wallpapers** or run the command below. The full collection is about 790 MB. Downloads use `curl`, skip complete files, resume partial files, and store images in the ignored `assets/wallpapers/ml4w/` directory.

```sh
~/.config/AsterDesk/scripts/appearance/theme-menu.sh --download
```

The bar blends between palettes.

If upgrading an existing installation, [rebuild AsterDesk](#customize) and start a fresh session once to load the shortcut and live bar colors. Subsequent switches apply in the running session.

## Project layout

| Folder | Contents |
| --- | --- |
| [`dwm/`](dwm/) | DWM source, Eww, Rofi, and X11 session configuration. |
| [`hyprland/`](hyprland/) | Hyprland, Quickshell, Fuzzel, Mako, and Hyprlock. |
| [`settings/`](settings/) | Quickshell Settings window and native command adapters shared by both sessions. |
| [`scripts/`](scripts/) | Shared hardware, theme, and session helpers. |
| [`themes/`](themes/) | Shared palettes, GTK themes, and wallpaper catalog. |
| [`assets/`](assets/) | Default wallpaper, downloaded wallpapers, and screenshots. |

Start the sessions with [`dwm/start.sh`](dwm/start.sh) or [`hyprland/start.sh`](hyprland/start.sh). Settings uses QML. Session services and hardware shortcuts use shell scripts and the desktop’s native commands.

## Customize

- Edit [`dwm/config.def.h`](dwm/config.def.h) for native keybindings, layouts, and window colors. Edit [`themes/bar/`](themes/bar/) for switchable bar palettes.
- Edit [`hyprland/quickshell/`](hyprland/quickshell/) for the shared bar and popups. Click the clock for the calendar or the system icons for Quick Settings. Set `ASTERDESK_NATIVE_BAR=1` in the DWM session environment to use the built-in DWM bar and optional Eww panel.
- Try the bundled Rofi configuration with `rofi -config "$HOME/.config/AsterDesk/dwm/rofi/config.rasi" -show drun`.
- Automatic display settings keep the laptop primary in extended mode. The `DP-2` preset uses 1080p and 80% desktop zoom.

<details>
<summary>Rebuild after editing config.def.h</summary>

Save any local changes to the generated `config.h` before copying over it.

```sh
cd "$HOME/.config/AsterDesk/dwm"
cp config.def.h config.h
make
make PREFIX="$HOME/.local" install
```

Start a new AsterDesk session to load the rebuilt binary.

</details>

## Troubleshooting

- **AsterDesk doesn't start.** Check `~/.local/bin/asterdesk` first. The session launcher also checks `PATH` for a system-wide install.
- **DWM is showing its built-in bar.** Rebuild and install DWM, then log back in to AsterDesk DWM. Check the shared shell with `quickshell list --path ~/.config/AsterDesk/hyprland/quickshell`.
- **Wi-Fi or Bluetooth is missing.** Check that the corresponding service is active and the adapter is available. The feature table above lists the packages for each control.
