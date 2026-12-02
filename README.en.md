# OffWorkCountdown

**English** | [简体中文](README.md)

A portable Windows x64 desktop widget showing the time until the end of a work shift, including milliseconds. After saving its position, it attaches to the wallpaper layer behind ordinary windows. Built with Lazarus / Free Pascal. The UI is currently Chinese.

## Download

Get `OffWorkCountdown.exe` from [Releases](https://github.com/ohnobug/OffWorkCountdown/releases/latest), or extract `OffWorkCountdown-v1.0.0-windows-x64.zip`. Run it directly. No installer, administrator rights or extra graphics libraries are required. Release assets include `SHA256SUMS.txt` for the EXE and ZIP.

## Usage

1. Set start and end times on first launch. Default: 09:00–18:00.
2. Drag the card by its title, numbers or progress area. Adjust position and opacity.
3. Click **保存并嵌入桌面** (Save and attach). The attached widget is mouse-transparent and has no persistent taskbar button.
4. Right-click the green clock in the system tray for settings and placement. It may be in the tray overflow menu.
5. Running the EXE again opens settings in the existing instance. **仅调整桌面位置** returns the card to placement mode.
6. Choose **退出** in the tray menu to exit.

In placement mode, Enter saves and Esc cancels changes to an existing saved position. On first launch, use the save button.

## Features

- Uses the system clock and supports daytime and overnight shifts.
- Shows before-work, working and finished states; stops at zero and attempts a tray notification when work ends.
- Independent title and work-progress toggles, both hidden by default.
- Adjustable 40%–100% opacity in placement mode, defaulting to 90%.
- Persists schedule, position and display settings; supports negative monitor coordinates and constrains placement to current monitors.
- DirectComposition bitmap rendering, reattachment attempts after desktop changes, and visible fallback placement mode if rendering fails.
- Keeps existing wallpaper and desktop icons. Does not enable autostart. Repeats every day, including weekends.

## Settings and compatibility

Settings are stored at `%LOCALAPPDATA%\OffWorkCountdown\settings.ini`. Schedule changes are saved separately; placement is committed with the save-and-attach button. Configuration uses temporary-file replacement.

Intended for Windows 10 / 11 x64. Desktop attachment relies on Explorer's undocumented WorkerW protocol; Windows updates or third-party wallpaper software can affect compatibility. Workday/holiday filtering is not implemented. Not every Windows version, monitor transition or Explorer restart scenario has been tested.

Only the Windows-provided `d3d11.dll` and `dcomp.dll` are needed. To update or restore an older version, exit through the tray menu before replacing the EXE. Retain `settings.ini` to preserve preferences.

## Build

Development environment: Lazarus 4.8 / Free Pascal 3.2.2 / x86_64-win64. On Windows:

```powershell
.\build.ps1 -LazarusDir 'D:\lazarus' -Test
.\package-release.ps1 -Version '1.0.0' -LazarusDir 'D:\lazarus'
```

The build script generates resources and `bin\OffWorkCountdown.exe`. `-Test` runs clock/configuration and DirectComposition checks. Run the script once to generate `app.res` before opening `OffWorkCountdown.lpi` in Lazarus. Controls are created in Pascal without `.lfm` files.

Source modules cover the UI (`mainform.pas`), shift calculations (`workclock.pas`), configuration (`appconfig.pas`), desktop hosting (`desktophost.pas`), and bitmap composition (`compositionrenderer.pas`). `tests/` also contains desktop diagnostic tools.

## Releases

See [release notes](RELEASE_NOTES.md). Personal settings, build output and local run records are excluded from source control. Portable ZIPs contain the EXE, Chinese/English documentation and checksums.
