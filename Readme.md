# MinimizeMonitor

A lightweight, portable Windows utility that minimizes and restores windows on the active monitor (the display where the mouse cursor is located).

## Features
* **Active Monitor Only:** Minimizes only visible, standard windows located on the monitor containing the cursor, leaving other displays untouched.
* **Toggle / Undo Action:** Pressing the hotkey again (or double-clicking the tray icon) restores the previously minimized windows on that monitor in their original Z-order.
* **Global Low-Level Hotkey:** Uses `Ctrl+Alt+M` by default via a low-level keyboard hook (`WH_KEYBOARD_LL`) for instant response regardless of keyboard layout.
* **Portable & Zero-Clutter:** Runs as a standalone `.exe` in the system tray without auto-startup. Does not create config files unless customized.
* **Optional Hotkey Config:** Right-click the tray icon and select **Configure hotkey (hotkey.txt)** to create/edit a custom shortcut (e.g., `Alt+Q`, `Ctrl+Shift+F1`) in your default text editor and apply it via **Reload hotkey.txt**. Falls back to `Ctrl+Alt+M` if the file is missing or invalid.
* **Safe Window Filtering:** Ignores desktop shells, taskbars, system tray overflow popups, cloaked UWP apps, and tool windows without a minimize button.

## Build
Run the PowerShell build script to compile `MinimizeMonitor.exe`:
```powershell
powershell -ExecutionPolicy Bypass -File .\Build-MinimizeMonitor.ps1
```
