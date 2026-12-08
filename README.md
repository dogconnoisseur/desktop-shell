# Islet

A Quickshell (QML) shell for Hyprland: an Apple-style "Dynamic Island" floating at the top center of the screen.

The island shows, in order of priority:
0. **Password prompts**: the shell is the polkit agent, so when an app asks for admin rights (pkexec, GParted, …) the island asks for your password. Enter authenticates, Esc cancels.
1. **Volume/brightness OSD**: a draggable slider when the value changes.
2. **Notifications**: the shell is the notification daemon. Hover the island to see the full text and actions; click to pin it open.
3. **Status events**: charger plugged/unplugged, low battery, network connect/disconnect, workspace switch.
4. **Now playing**: album art and an equalizer; hover for the full player.
5. **Idle**: a small pill. Hover it to see the time, date and notification count.

With two things going on at once (music, a timer, a recording, Claude Code), the second shows in a small bubble beside the island: a timer as a ring and the minutes left, a recording as its red dot, music as its cover. Claude Code always keeps the island itself while it works. Otherwise, click the bubble (or `qs ipc -p … call island swap`) to swap the two. It can be turned off in Settings → Island ("Split island").

Around the island:
- **Dashboard** (SUPER+D): battery, Wi-Fi, Bluetooth and sound tiles, media, Claude usage, your next shift, and GitHub reviews waiting for you. Click the date for the month calendar
- **Launcher** (SUPER+Space): apps, a calculator, clipboard history (`>`), emoji (`:`), open windows (`/`), notes (`;`), timers and work shifts
- **Desktop**: icons for `~/Desktop` you can drag, select, rename and trash, and **gadgets** on empty workspaces: GitHub contributions, projects to commit or push, what to wear today, and the daylight left. SUPER+G brings them forward; right-click the desktop → Gadgets… to add or remove them
- **Lock screen** (SUPER+L): your wallpaper blurred, the time, and your password in the island's style
- **Workspace overview** (SUPER+N), **cheat sheet** (SUPER+/) and a **Settings** app (SUPER+comma)

## Screenshots
![The island](docs/screenshots/island.webp)
The island: at rest, an AI agent working, two things at once (the timer in the bubble), and a pop-up when the agent is done

| | |
|---|---|
| ![Dashboard](docs/screenshots/dashboard.webp) Dashboard (SUPER+D) | ![Launcher](docs/screenshots/launcher.webp) Launcher (SUPER+Space) |
| ![Overview](docs/screenshots/overview.webp) Workspace overview (SUPER+N) | ![Settings](docs/screenshots/settings.webp) Settings: Appearance |
| ![About](docs/screenshots/about.webp) Settings: About | ![Calendar](docs/screenshots/calendar.webp) Month calendar with your shifts (click the dashboard's date) |
| ![Gadgets](docs/screenshots/gadgets.webp) Desktop gadgets, on an empty workspace | ![Gadget gallery](docs/screenshots/gallery.webp) The gadget gallery (right-click the desktop → Gadgets…) |

![Keyboard shortcuts](docs/screenshots/cheatsheet.webp)
Cheat sheet (SUPER+/)

## Install
Islet is made for **Arch Linux** with **Hyprland** using its Lua config (`~/.config/hypr/hyprland.lua`), and **Quickshell**.

```sh
git clone https://github.com/dogconnoisseur/islet.git   # anywhere you like
cd islet
scripts/install            # checks what's needed, then adds islet to hyprland.lua (it asks first, and keeps a backup)
scripts/start              # or log out and back in
```
`scripts/install` lists what each feature uses and prints one `sudo pacman -S` line for what's missing; nothing is installed for you. A missing tool only turns its feature off (no `hyprsunset`, no night light). `scripts/install --check` only reports.

Good to know:
- Islet is the notification daemon: stop swaync, dunst or mako and take them out of your autostart (the installer warns if one is running).
- Its keys are in `hypr/shell.lua` (SUPER+Space, SUPER+D, SUPER+L, …), and the cheat sheet (SUPER+/) lists them all. If one of your own binds uses the same keys, both run, so take yours out.
- Folders open in `$TERMINAL`, or the first of Alacritty, kitty, foot, Ghostty, WezTerm, Konsole, GNOME Terminal and xterm that's installed.
- Picking a colour theme in Settings also recolours Alacritty, Neovim, Zellij, Starship, eza, Yazi and fastfetch, for those you have. It writes a config file for each only if there's none yet or islet wrote it: a config of your own (your `starship.toml`, say) is left alone. Anything it replaces is copied to `~/.local/share/islet/theme-backup/` first.
- GitHub in the dashboard and the gadget need `gh auth login`.
- Claude Code on the island: merge what `scripts/install --claude` prints into `~/.claude/settings.json`. Neovim diagnostics: the lazy.nvim spec `scripts/install` prints.
- `scripts/start` runs `qs -p <this folder>` without transparent huge pages (less memory), and the shell reloads as you save its files. SUPER+Shift+B restarts it.

## Layout
- `shell.qml`: entry point, one `IslandWindow` per screen
- `config/`: `Theme` (looks) and `Config` (timeouts, toggles)
- `services/`: data singletons (Audio, Brightness, Media, Notifs, Battery, Network, Hypr) plus `IslandState`, which decides what the island shows
- `island/`: the island window, the pill, and its views
- `desktop/`: the desktop, Windows-style: icons for what's in `~/Desktop` (files, folders, app shortcuts) that you can drag around, select, open, rename and trash; a right-click menu; click-and-drag selection
- Notes: type `;` in the launcher (or SUPER+Shift+N), then a note and Enter to add it; the launcher stays open on your notes, newest first, filtering as you type. Enter copies one, Delete removes it. One per line in `~/.local/share/islet/notes.txt`
- GitHub: a row in the dashboard while something needs you (pull requests waiting for your review, unread notifications); click it for the review, or the inbox. From `scripts/github.py` through the `gh` CLI, every 10 minutes
- Work shifts: type `shift fri 2-10:30, sat 6-2:30` in the launcher (SUPER+Space) to add them, `shift` to see or remove them, or open the week's schedule ("Schedule" in the launcher, a click on the shift line in the dashboard, or `qs ipc -p . call shifts open`): j/k day, h/l week, a add, x twice to remove, m the month. The month is a calendar with a dot on the days you work: click the dashboard's date, type "calendar" in the launcher, or `qs ipc -p . call shifts calendar` (h/l day, j/k week, Enter that week). The island reminds you an hour and 15 minutes before; the dashboard shows the next one. Saved to `~/.local/share/islet/shifts.json`, not in this repo
- Bluetooth and sound: the Bluetooth and sound tiles in the dashboard (or "bluetooth" / "sound" in the launcher) open pickers in the island. Bluetooth: Enter connects, disconnects or pairs, x twice forgets, b turns it on/off (it starts off each session; needs `bluez`, and `systemctl enable --now bluetooth`; devices that ask for a PIN still need `bluetoothctl`). Sound: Enter makes the speaker, headphones or microphone the default, m mutes it
- Tray: apps that run in the background (Discord, Steam, …) show their icons in a row in the dashboard. Click one to open the app, right-click (or Enter from the keyboard) for its menu, which opens in the island: j/k, Enter, l into a submenu, h back
- Updates: checked a minute after login, then hourly (`checkupdates`, plus the AUR with yay). Settings → Apps says how many, with Update (in a terminal) and Check again; "updates" in the launcher upgrades too
- Copying: the island briefly shows what you copied (the text, a thumbnail of an image, or the files). Passwords marked as such by a password manager show as "hidden"
- `gadgets/`: desktop gadgets, Windows 7 style but in the island's look: your GitHub contributions (the last 20 weeks and this year's total; click for your profile), your projects that need a commit or a push (each git repo anywhere under `~/Documents`: files changed, commits to push, branches never pushed; click one for a terminal there; `scripts/projects`, local only, every 5 minutes and on SUPER+G), the daylight (today's arc from sunrise to sunset with the sun on it, and the light left) and what to wear (from how cold it'll feel over the next 9 hours: a coat, a jacket, long sleeves, a T-shirt…, and what to bring: an umbrella, boots, something windproof, sunglasses, a layer for later; weather from wttr.in). They show on an empty workspace only (fading in once you've switched, gone as soon as a window opens), so they never peek through while you switch workspaces; elsewhere SUPER+G brings them to the front over dimmed windows (again, Esc or a click outside sends them back). The gallery (right-click the desktop → Gadgets…, or "gadgets" in the launcher) lists every gadget: click one (or h/l and Enter) to add or remove it, and Reset positions (r) puts them back in their columns. Drag them anywhere (saved in `~/.local/share/islet/gadgets.json`); hover for × to close one, "Show gadgets" in the launcher brings them back. They redraw only when their data changes: GitHub every 10 minutes, the weather every 30 (one fetch for what to wear and the daylight), the sun's place every 5
- `overview/`: the workspace overview (SUPER+N, or the top-right hot corner): every workspace with its windows as app icons; drag windows between workspaces
- `settings/`: the Settings app (SUPER+comma, or Settings among the launcher's apps: the shell adds it as an app, `~/.local/share/applications/islet-settings.desktop`, so other launchers list it too; `qs ipc -p … call settings open`). Profile (you, at the top of the page list): the name the shell shows (`~/.local/share/islet/profile.json`) and a picture from `~/Pictures`, cropped to `~/.face`. Appearance: pick a colour theme, which recolours the shell, Alacritty, Neovim (running ones too), Zellij, Starship, eza (and `LS_COLORS`), Yazi (from its next start), fastfetch and the window border together, and, apart from it, Neovim's code colours: the theme's own (Match accent), Islet's original set, or AstroNvim's AstroDark, Catppuccin Mocha, Tokyo Night, Gruvbox or Kanagawa Dragon, on the theme's neutral background (`themes/code/`); and a wallpaper from `~/Pictures/Wallpapers` (or `~/Pictures` without that folder). Island: where it sits (left, centre or right, at the top or the bottom, where it opens upward; SUPER+ALT+Left/Right move it a step, SUPER+ALT+Up/Down to the top or bottom, or `qs ipc -p … call island move left|right|up|down|center`), rest as a dot, hover delay, hot corner, which pop-ups show and for how long (saved in `~/.local/share/islet/island.json`, read by `config/Config.qml`). Wi-Fi & Bluetooth: Wi-Fi and Bluetooth on or off, nearby networks (connect, forget, type a password) and devices (pair, connect, forget, battery). Keyboard & Touchpad: layout and a second one to switch to, what Caps Lock does, key repeat, tap to click, natural scrolling, palm rejection, right-click style, scroll and pointer speed, acceleration and TrackPoint speed (`scripts/input` writes `~/.config/hypr/islet-input.lua`). Date & Time: 12 or 24-hour clock everywhere the shell shows the time, the time zone (search and pick, in the page) and syncing; the island asks for your password. Storage: how full each disk is, and cleaning up the package cache, unused packages, the trash, system logs, thumbnails and clipboard history (`scripts/storage`; the ones needing root run in a terminal). Sound: volume and mute, which speaker plays and which mic records, and each playing app's volume. Apps: the default app for web links, files, images, videos, music, PDFs and text (`xdg-mime`), and every installed app with its package and size: open it, hide it from the launcher, or uninstall it (in a terminal, with `sudo pacman -Rns`). Languages: the coding languages, tools (Git, LÖVE, Make…) and AI assistants (Claude Code, Ollama…) installed, with their version, package manager and path (`scripts/langs`). Display & Power: brightness, scale, night light (needs `hyprsunset`), battery details and power mode, and when to dim, turn off, lock and suspend (saved in `~/.local/share/islet/system.json`; `scripts/power` writes `~/.config/hypr/hypridle.conf` and `islet-display.lua`). Shortcuts: every key binding from `config/Shortcuts.qml` (the cheat sheet's list), as key caps. About: the shell's version and this computer's hardware and software, from fastfetch (`qs ipc -p … call settings about` opens it; / searches every setting and detail (j/k pick, Enter opens), 1–9 and 0 switch pages, h from a page's left edge reaches the page list). Themes are `themes/*.json`; `themes/templates/` holds each app's colour config, which `scripts/theme` fills in and writes out (so change colours in the template, not the written file). The originals from before the first switch are in `~/.local/share/islet/theme-backup/`
- `lock/`: the lock screen (SUPER+L, Lock in the launcher, and hypridle after idle and before sleep; `qs ipc -p … call lock lock`). Your wallpaper blurred, the time, your picture and name, the password (checked by PAM with `/etc/pam.d/hyprlock`; Enter unlocks, Esc clears), battery and Wi-Fi. There's no unlocking over IPC, and the lock outlives the shell's hot reloads (`services/Lock.qml`). When the shell isn't running, hyprlock locks instead. **If the shell dies while locked**, the screen stays locked (Hyprland says the lock screen died): switch to a TTY (Ctrl+Alt+F3), log in, run `hyprctl --instance 0 dispatch 'hl.dsp.exec_cmd("hyprlock")'`, go back (Ctrl+Alt+F1 or F2) and unlock with hyprlock, then SUPER+Shift+B restarts the shell (which also brings back your windows: they're hidden while locked, so unlocking can fade them in)
- `cheatsheet/`: the shortcut overlay (SUPER+/); the list is in `config/Shortcuts.qml`
- `components/`: small reusable widgets

## Test it
```sh
wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+
brightnessctl set 10%-
notify-send -A ok=OK "Hello" "This is the island"
notify-send -u critical "Critical" "Stays until dismissed"
playerctl play-pause
nmcli radio wifi off; sleep 3; nmcli radio wifi on
```
