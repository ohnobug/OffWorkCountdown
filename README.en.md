# OffWorkCountdown

**English** | [简体中文](README.md)

A Windows/macOS desktop countdown widget. Windows includes income estimation, lunch and working-day rules, and three layouts. The native Mac edition provides a basic daily/overnight countdown with menu-bar controls and desktop placement. The UI is currently Chinese.

Start with the **[illustrated user guide](docs/GUIDE.en.md)**. Portable ZIPs also include browser-readable HTML instructions and screenshots.

Windows 2.2 is a local test build and has not been released. It adds region screenshots, explicit PP-OCR text extraction, pausable recording and browser LAN streaming. See the [capture tools guide](docs/CAPTURE.en.md).

Screenshots include soft shadows, a context menu, annotation tools, undo/redo and pinning. Hold Alt during selection for a pixel magnifier; Shift toggles RGB/HEX and C copies the color. Display zoom/opacity preserve exported source dimensions.

| Default key | Action |
| --- | --- |
| F1 | Select a region and drag the screenshot; click **提取文本** to run OCR |
| F2 | Select a recording region; keep a red frame visible; press again to pause/resume |
| F3 | Select a region, click **开始推流** inside it, then share the browser viewing URL |

Settings are separated by function. A DLL controls native lighttpd, H264 publishing and MediaMTX/WebRTC fan-out. The default viewer cap is 10 and can be changed; two concurrent receiving peers have been tested. Recording/streaming currently capture video without audio. Streaming is intended for the same LAN.

## Download

Download and fully extract the Windows `windows-x64.zip` from [Releases](https://github.com/ohnobug/OffWorkCountdown/releases); the new tools need its helper files. Use **安装 / 修复组件** in settings to prepare the encoder before first recording/streaming. Mac users can choose Apple Silicon `macos-arm64.zip` or Intel `macos-x64.zip` and require macOS 13+. Release assets include SHA-256 checksums.

## Screenshots

### Three Windows layouts

These layouts are exported directly by the app using a sample daily pay of 300. The digital countdown, analog clock, income, progress and labels can be configured separately.

| Compact strip | Information card | Clock layout |
| :---: | :---: | :---: |
| ![Compact strip with clock, milliseconds and income](docs/screenshots/layout-strip.png) | ![Card with millisecond countdown and income](docs/screenshots/layout-card.png) | ![Analog clock with countdown and income](docs/screenshots/layout-clock.png) |

See the [illustrated guide](docs/GUIDE.en.md) for schedule, lunch, daily-pay and label settings.

### macOS settings

![Mac settings](docs/images/macos-settings.png)

## Usage

1. Set start and end times on first launch. Default: 09:00–18:00.
2. On Windows, enter placement mode from the tray, drag the card and right-click it for the adjustment panel. On Mac, drag the placement card and adjust opacity directly.
3. Click **保存** on Windows or **保存并嵌入桌面** on Mac. The attached widget is mouse-transparent and stays behind ordinary windows.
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
- Windows adds lunch, daily pay and working-day rules, income estimation and three layouts. These extensions are not included in the basic Mac edition, which repeats daily including weekends.
- Keeps existing wallpaper and desktop icons. Does not enable autostart.

## Settings and compatibility

Settings are stored at `%LOCALAPPDATA%\OffWorkCountdown\settings.ini`. Schedule changes are saved separately; placement is committed with the save-and-attach button. Configuration uses temporary-file replacement.

Windows requires 10 / 11 x64. Its desktop attachment relies on Explorer's undocumented WorkerW protocol. Mac uses a native desktop-level window and a menu-bar clock. System updates, wallpaper software and desktop-space settings may affect compatibility; not every configuration has been visually tested. See the guide for platform differences.

Only the Windows-provided `d3d11.dll` and `dcomp.dll` are needed. To update or restore an older version, exit through the tray menu before replacing the EXE. Retain `settings.ini` to preserve preferences.

## Build

Development environment: Lazarus 4.8 / Free Pascal 3.2.2 / x86_64-win64. On Windows:

```powershell
.\build.ps1 -LazarusDir 'D:\lazarus' -Test
.\tools\setup-runtime.ps1
.\package-release.ps1 -Version '2.2.0' -LazarusDir 'D:\lazarus'
```

The build script generates resources and `bin\OffWorkCountdown.exe`. `-Test` runs clock/configuration and DirectComposition checks. Run the script once to generate `app.res` before opening `OffWorkCountdown.lpi` in Lazarus. Controls are created in Pascal without `.lfm` files.

Source modules cover the UI (`mainform.pas`), shift calculations (`workclock.pas`), configuration (`appconfig.pas`), desktop hosting (`desktophost.pas`), and bitmap composition (`compositionrenderer.pas`). `tests/` also contains desktop diagnostic tools.

Mac source is in `macos/`; run `bash macos/build.sh 2.1.1` on a Mac. Mac packages are not Developer ID signed or Apple notarized; see the guide for first-open notes.

## Releases

See [release notes](RELEASE_NOTES.md). Personal settings, build output and local run records are excluded from source control. Portable ZIPs contain the EXE, Chinese/English documentation and checksums.

## License

This project is available under the [MIT License](LICENSE).
