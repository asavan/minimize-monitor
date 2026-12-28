# ![MinimizeMonitor](app_icon.png) MinimizeMonitor

A lightweight, portable Windows system tray utility that minimizes and restores windows strictly on the active monitor (the display where the mouse cursor is currently located).

## Features

- **Active Monitor Targeting:** Minimizes only visible, standard windows on the display containing the cursor, leaving windows on secondary monitors untouched.
- **Toggle / Undo Action:** Pressing the hotkey again (or double-clicking the tray icon) restores the previously minimized windows on that monitor in their original Z-order.
- **Instant Low-Level Hotkey:** Uses `Ctrl+Alt+M` by default via a low-level keyboard hook (`WH_KEYBOARD_LL`) for zero-latency execution regardless of active keyboard layout.
- **Portable & Zero-Clutter:** Runs as a standalone executable (`MinimizeMonitor.exe`) in the system tray with no auto-startup entries and no external dependencies.
- **Optional Hotkey Configuration:** Does not create configuration files on normal launch. Right-click the tray icon and choose **Configure hotkey (hotkey.txt)** to create/open `hotkey.txt` in your default text editor (e.g., `Alt+Q`, `Ctrl+Shift+F1`), then apply changes via **Reload hotkey.txt**. Automatically falls back to `Ctrl+Alt+M` if `hotkey.txt` is deleted or invalid.
- **Safe Window Filtering:** Ignores desktop shells (`Progman`, `WorkerW`), taskbars, system tray overflow popups (`NotifyIconOverflowWindow`, `TopLevelWindowForOverflowXamlIsland`), cloaked UWP apps (`DWMWA_CLOAKED`), and tool windows lacking a minimize button (`WS_MINIMIZEBOX`).

## Requirements

- Windows 10 or Windows 11
- PowerShell 5.1+ (built into Windows) for building the executable

## Build

1. Save the build script as `Build-MinimizeMonitor.ps1`.
2. Open PowerShell in the script directory and run:

```powershell
powershell -ExecutionPolicy Bypass -File .\Build-MinimizeMonitor.ps1
```

3. Run the generated `MinimizeMonitor.exe`.

> **Note:** If `MinimizeMonitor.exe` is already running when you rebuild, close it first via **Exit** in the system tray menu so the build script can overwrite the file.

## Usage

| Action | Trigger |
| :--- | :--- |
| **Minimize / restore windows on cursor monitor** | `Ctrl+Alt+M` (default) or double-click tray icon |
| **Open context menu** | Right-click tray icon |
| **Edit custom hotkey** | Right-click tray icon -> **Configure hotkey (hotkey.txt)** |
| **Apply edited hotkey** | Right-click tray icon -> **Reload hotkey.txt** |
| **Quit application** | Right-click tray icon -> **Exit** |

### Custom Hotkey Format (`hotkey.txt`)

Write a single combination using `+` separators with modifiers (`Ctrl`, `Alt`, `Shift`) and any valid .NET `Keys` name:

```text
Ctrl+Alt+M
```

Examples: `Alt+Q`, `Ctrl+Shift+Z`, `Alt+F1`, `Ctrl+Oemtilde`.

```powershell
powershell -ExecutionPolicy Bypass -File .\Generate-AppIcon.ps1
```

```powershell
powershell -ExecutionPolicy Bypass -File .\Generate-AppIcon.ps1 -Scale 2
```
