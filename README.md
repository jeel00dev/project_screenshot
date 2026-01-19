# Screenshot

A lightweight, menu driven screenshot script written in **Bash**.

It allows you to:

- Take **area** or **full-screen** screenshots
- Automatically **copy screenshots to the clipboard**
- Optionally **rename screenshots**
- Use the best available menu UI (`zenity`, `rofi`, or `dmenu`)
- Fall back to **terminal prompts** if no GUI menu is available

Although this script was created for **i3wm**, it works on **any Linux window manager or desktop environment**.

---

## Features

- Area or full screen screenshots
- Clipboard support (PNG)
- Optional rename prompt
- Automatically chooses the best available UI:
  - `zenity` → `rofi` → `dmenu` → terminal
- Screenshots saved with timestamps

---

## Screenshot Save Location

By default, screenshots are saved to:

~/Pictures/screenshot/

Each file is named like:

screenshot_YYYY-MM-DD_HH-MM-SS.png

---

## Prerequisites

Make sure the following tools are installed:

### Required

- `bash`
- `maim` – for taking screenshots
- `xclip` – for clipboard support
- `notify-send` (from `libnotify`) – for notifications

### Optional (any one is enough)

- `zenity` (recommended)
- `rofi`
- `dmenu`

---

## Installation

### Arch Linux

```bash
sudo pacman -S maim xclip libnotify rofi
```
