# Niri desktop dotfiles

A portable Niri desktop with a Quickshell bar, Control Center, dock, Spotlight,
notification center, power menu, clipboard, and wallpaper
picker. It also includes the Hyprlock theme, Dolphin styling, a btop task manager
launcher, and the greetd theme source.

## Install

On a Niri setup, review the files under `home/` and run `./install.sh`.
It copies missing files into your home directory and reports differing files
it skipped. You can pass a destination directory to stage everything first.
Use a conventional XDG directory layout and add `~/.local/bin` to your
session's `PATH`.

The core setup uses Niri, Quickshell, Python 3, PipeWire/WirePlumber,
NetworkManager, and wl-clipboard. Control Center uses brightnessctl for the
backlight, BlueZ for Bluetooth, and GSettings with the GNOME desktop schemas
for appearance. Optional features use cliphist, swaybg,
hyprlock, swayidle, swaylock, Dolphin, qt6ct, Kitty, btop and FeatherPad. Check the Niri bindings before
using them. Terminal, screenshot, and recording
shortcuts point to specific apps that you can swap for your own.

Install the [MacTahoe icon theme](https://github.com/vinceliuice/MacTahoe-icon-theme)
for the matching desktop icons. The shell uses Geist Sans.
The font and desktop photo are supplied separately.

For Dolphin, set the qt6ct palette path to
`~/.config/dolphin/palette.conf` and choose the MacTahoe icon theme in qt6ct.
Set Dolphin as the file manager with
`xdg-mime default org.kde.dolphin.desktop inode/directory`.

## Desktop settings

Open Control Center and choose Desktop settings. Changes are saved to
`~/.config/rice-settings.json`. You can edit it directly while the shell runs.
Escape goes back one level inside Control Center and closes standalone menus.

Sound uses `pactl` with PipeWire Pulse. Select Sound output to change
devices or inspect disconnected ports. Wi-Fi uses NetworkManager and
`nmcli`. Install `iw` for the band and link speed. Click the connected
network for details or search Saved networks to manage auto-join.

## Calendar and captures

Open Calendar from Spotlight or select a day under the clock. The calendar
uses Python `icalendar` and stores local events in `~/.local/share/rice/calendar`.
Select a day to create a timed or all-day event. Select an event to edit
it, choose another date to move it, or confirm deletion. The editor handles
single-day events created in the shell. Other calendar files are read-only.

The capture stack uses PyGObject to watch `~/Pictures/Screenshots`,
`~/.config/openscreen/recordings` and `~/Videos/gpu-screenrecordings`.
Hover to expand the last three captures. Open uses the default app and
Show in folder selects the file in Dolphin. Do Not Disturb silences the stack.

## Lock screen

Hold the eye or F2 to reveal the password at login or on the lock screen.
Release it to mask the text again.

The lock shortcut, Power menu and before-sleep hook run `rice-lock`. It starts
a separate Quickshell process using the Wayland session lock and the system
Hyprlock PAM service. Install Hyprlock, Swaylock and swayidle for this setup.
The launcher waits for the compositor to confirm the lock. If startup fails,
it tries Swaylock and then Hyprlock. The fallback screens do not offer reveal.

## Notifications

Click a notification to run its default action. More shows clipped text and
extra actions. Hovering pauses the banner timer. Swipe sideways or use × to
dismiss. Click the clock to find earlier notifications.

## Emoji picker

`Mod+.` opens it, and so does the Emoji command in Spotlight. It stays open
while you pick. It needs `wtype`, wl-clipboard, and an emoji font such as
`noto-fonts-emoji`. It draws whichever font fontconfig picks for `emoji`.

If Apple Color Emoji is installed under `/usr/share/fonts/apple-color-emoji/`,
run `rice-emoji-size` to make a larger local copy. Run it again after font
updates. Restart apps to pick up the change. To undo it, remove
`~/.config/fontconfig/conf.d/49-rice-emoji.conf` and
`~/.local/share/fonts/rice/apple-color-emoji.ttf`, then restart apps.

Foot, Kitty, and Ghostty get the emoji typed directly. Other apps get a paste,
because Chromium drops most typed emoji. The paste borrows the clipboard, then
restores one format of what was there. To add another terminal, put its app ID
in `insert-emoji.sh`.

The emoji list in `emojis.json` comes from
[emojibase-data](https://github.com/milesj/emojibase) 17.0.0, under the license
in `emojis.LICENSE`.

## Machine-specific configuration

- Dock pins ship with one starter entry. Hover an app tile and left-click its
  plus or minus badge to update the pin list.
- Put a wallpaper in `~/Pictures/Wallpapers/default.jpg`, or select an image
  in the wallpaper picker. Hyprlock uses the greeter images under `~/.config/quickshell/rice-greeter/`.
- Greeter installation is separate. Review the included greetd configuration
  and deploy both `shell.qml` and `PasswordField.qml` under `/etc/greetd/rice-greeter`. Supply a greeter-readable
  `lock-background.jpg` for the wallpaper. To start at the password field, set
  `defaultUser` and `accountLabel` in the deployed QML. You can place an optional
  `account-avatar.png` beside it.
- If you use GNOME Keyring, add its optional auth and session hooks to greetd's
  PAM stack so it can unlock the login keyring. The account and keyring passwords
  must match. Follow the [Arch keyring setup instructions](https://wiki.archlinux.org/title/GNOME/Keyring#PAM_step)
  and keep a known working login available.
- Portal routing expects the LXQt and wlr backends. Install and set up
  `niri-screenshare` separately for its window picker. The Secret portal entry
  refers to GNOME Keyring. Adjust it to match the credential provider in use.
- Run `systemctl --user daemon-reload` after installing user units.
- The screen recording helper expects OpenScreen, flock, and notify-send. Review its shortcut before
  enabling it.

The repository contains config and shell assets. User credentials, notes,
history, real dock favorites, wallpapers, and display layout stay on the
source machine.
