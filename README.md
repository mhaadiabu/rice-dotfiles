# Niri desktop dotfiles

A portable Niri desktop with a Quickshell bar, Control Center, dock, Spotlight,
notification center, power menu, clipboard history, and wallpaper picker. It also includes the Hyprlock theme, Dolphin styling, a btop task manager
launcher, and the greetd theme source.

## Install

Run these commands from the repository root on a Niri setup. Review `home/`
first, or stage the files in a separate directory:

```sh
./install.sh /tmp/rice-stage
```

To install missing files into your home directory:

```sh
./install.sh
systemctl --user daemon-reload
```

The installer copies missing files. It skips existing files, including files that
have changed, and prints their paths. It does not install packages, replace your
config, or activate the greeter. Add `~/.local/bin` to your session's `PATH`.
The supplied Niri config includes `desktop.kdl` and `bindings.kdl`; keep those
files together. Niri starts the shell, wallpaper service, and both clipboard
watchers on login.

The core setup uses Niri, Quickshell, Python 3, PipeWire/WirePlumber,
NetworkManager, and wl-clipboard. Control Center uses brightnessctl for the
backlight, BlueZ for Bluetooth, and GSettings with the GNOME desktop schemas
for appearance. Optional features use cliphist, swaybg,
hyprlock, swayidle, swaylock, Dolphin, qt6ct, btop, FeatherPad, and
khal. The terminal bindings use Foot and Ghostty. Startup also invokes kanshi,
lxqt-policykit-agent, and xwayland-satellite. Swaylock locks the screen before sleep. Check the Niri bindings before
using them. Terminal, screenshot, and recording
shortcuts point to specific apps that you can swap for your own.

Install the [MacTahoe icon theme](https://github.com/vinceliuice/MacTahoe-icon-theme)
for the matching desktop icons. The shell uses Aptos Narrow when installed.
Aptos files and the desktop photo are supplied separately.

For Dolphin, set the qt6ct palette path to
`~/.config/dolphin/palette.conf` and choose the MacTahoe icon theme in qt6ct.
Set Dolphin as the file manager with
`xdg-mime default org.kde.dolphin.desktop inode/directory`.

## Clipboard

`Mod+V` opens history. Selecting an entry copies it back; use `Ctrl+V` in
its destination to paste. Text and image watchers capture both formats when an
app offers both. Restored entries use an explicit MIME type so images stay images.
Images show inline previews with their format, dimensions, and size. Text, links,
and copied file paths have separate labels, and the search includes type labels.
Previews are cached privately under `$XDG_CACHE_HOME/rice/clipboard` (default
`~/.cache/rice/clipboard`); reopening history removes previews of deleted entries.
This requires `cliphist`, `wl-clipboard`, and `file`.

History selection puts an entry on the clipboard; it does not type or paste into
the previous app. The history services store entries for later selection. They
do not keep every original clipboard format available after its source exits.

## Updating an existing setup

Running the installer again will not update existing files. Compare the changed
files with your installed copies, keep any local settings, then copy or merge
the changes into the matching paths under your home directory.

For the clipboard and screenshot popup fixes, these files belong together:

| Path under `home/` | Purpose |
| --- | --- |
| `.local/bin/rice-desktop` | Starts both watchers and restores history entries |
| `.config/systemd/user/rice-clipboard.service` | Text history watcher |
| `.config/systemd/user/rice-clipboard-images.service` | Image history watcher |
| `.config/quickshell/rice/clipboard-history.py` | Entry labels and private image previews |
| `.config/quickshell/rice/RiceUtilities.qml` | Clipboard, wallpaper, and power picker UI |
| `.config/quickshell/rice/shell.qml` | Dismisses live popups when Flameshot opens |

For example, compare the installed helper before replacing or merging it:

```sh
diff -u "$HOME/.local/bin/rice-desktop" home/.local/bin/rice-desktop
```

After updating the files:

```sh
systemctl --user daemon-reload
systemctl --user restart rice-clipboard.service rice-clipboard-images.service
systemctl --user is-active rice-clipboard.service rice-clipboard-images.service
```

Both services should report `active`. Quickshell normally reloads QML changes
automatically. If it does not, log out and back in. To inspect clipboard service
errors:

```sh
journalctl --user -b -u rice-clipboard.service -u rice-clipboard-images.service
```

## Shortcuts and screenshots

`Mod` is the Super key in the supplied bindings.

| Shortcut | Action |
| --- | --- |
| `Mod+Space` | Spotlight |
| `Mod+V` | Clipboard history |
| `Mod+.` | Emoji picker |
| `Mod+N` | Notification center |
| `Mod+Y` | Wallpaper picker |
| `Super+X` | Power menu |
| `Print` | Flameshot capture and editor |
| `Shift+Print` | Copy a selected region with grim, slurp, and wl-copy |
| `Mod+Shift+R` | Start or stop an OpenScreen recording |

Flameshot captures the desktop with any open popup included. When its editor
window opens, the shell closes the live settings, clipboard, wallpaper, power,
and Spotlight popups. The captured popup stays in the screenshot, while Flameshot
gets keyboard focus for editing and Escape. This dismissal applies to Flameshot;
it is not a general rule for every screenshot tool.

## Emoji picker

`Mod+.` opens it, and so does the Emoji command in Spotlight. It stays open
while you pick. It needs `wtype`, wl-clipboard, and an emoji font such as
`noto-fonts-emoji`. It draws whichever font fontconfig picks for `emoji`.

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
  in the wallpaper picker. Set the Hyprlock image path independently.
- Greeter installation is separate. Review the included greetd configuration
  and deploy the QML under `/etc/greetd/rice-greeter`. Supply a greeter-readable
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
