# OffWorkCountdown · Native desktop tools

Settings and the media index share one `config.json`. Existing settings migrate automatically with backups. F1/F2/F3 are customizable defaults.

By **ohnobug** · [https://github.com/ohnobug/OffWorkCountdown](https://github.com/ohnobug/OffWorkCountdown)

V16 is a **local Windows test build, not a published release**. It uses Lazarus / Free Pascal, native LCL controls and Canvas in a compact 720 × 540 logical-pixel window. No WebView2 or Electron is required. The UI and the current [illustrated V16 guide](docs/V16使用说明.md) are Chinese; the guide also has an offline HTML version in the ZIP.

Ongoing development and test updates use the `dev` branch.

Single-click the tray icon to open the workspace. The ten sidebar pages cover recordings, screenshots, capture settings, recording settings, desktop streaming, file sharing, cursor themes, desktop clocks, hotkeys and help.

- **F1:** select a screenshot region and edit it in place with the outside dimmed and the drawing/color toolbar visible. Double-click to copy and close; choose Pin to screen to remove the mask and hide the toolbar. Pen and text tools use matching pointers. OCR runs only when explicitly requested.
- **F2:** prepare a recording region and click REC. Press F2 again while recording to stop, or Ctrl+F2 to pause/resume. Start, stop and pause bindings are independently configurable.
- **F3:** restore the last streaming region and click Start; press F3 while streaming to stop. Viewers open the complete URL in a browser. Multiple viewers and a configurable limit are supported.
- Native Free Pascal HTTP sharing provides directory browsing, downloads and optional browser drag-and-drop uploads (100 MB per file, no overwrite). It listens on `0.0.0.0` by default and provides a separate address row with a Copy button. Upload permission can change while running, takes effect immediately and preserves the URL and downloads. Revoking it rejects unfinished uploads.
- 25 cursor themes, 17 roles, adjustable hotspots and scale, native ANI waiting animation, and restoration on exit.
- 36 clock styles with multiple independent instances, work/income schedules excluding lunch, time zones/DST, monitor placement, locking and click-through.

Use Adjust desktop position above the clock library to open a fullscreen wallpaper-only editor. Choose a monitor, select and drag clocks, or use the eight edge/corner handles to resize proportionally (60–200%). Right-click to configure, lock, enable click-through or delete the selected clock; Delete also removes the selection. Save applies the draft; Cancel preserves the original desktop. A clock card's checkbox selects and toggles it in one click. Pure countdown styles only ask for start/end times and working days; income styles retain lunch and pay settings.

The workspace has one reusable window. Screenshot lists omit duration; recording lists retain it. During recording or pause, drag the frame's header to move the capture region without changing video size, output file or elapsed time.

Before the first show, settings pages prepare their native controls, layout and first paint; later switches reuse them. Cursor preview images are cached. Clocks and service state remain live, and file data refreshes on demand.

![Native Windows workspace](docs/screenshots/v16-recordings.png)
![Recording frame](docs/screenshots/recording-frame-v5.png)
![Desktop clocks](docs/screenshots/v16-clock.png)

Recording and streaming encode through **Windows Media Foundation**, without external FFmpeg/ffprobe executables. Metadata uses the system SourceReader. Windows N editions may require the optional Media Feature Pack. Native RTMP publishing feeds SRS; optional lighttpd/SRS components provide browser WebRTC under native DLL control. SRS is pinned to the native Windows `v8.0-d3` (8.0.74 prerelease), with no WSL, Docker or system Python requirement. Local PP-OCR uses its optional portable Python/ONNX runtime. Recording and streaming currently capture video only.

Portable packages include `portable.ini`: preferences live in `data`, with default `screenshots` and `recordings` folders beside the executable. Keep these folders when moving or upgrading. Existing installs without the marker retain their AppData preferences. See [portable details](docs/PORTABLE.md).

Build on Windows x64 with Lazarus 4.8 / FPC 3.2.2:

```powershell
.\build.ps1 -LazarusDir 'D:\lazarus' -Test
.\package-release.ps1 -Version '2.2.0-v16-local'
# Optional complete offline runtime:
.\package-release.ps1 -Version '2.2.0-v16-local' -FullRuntime
# SRS included, OCR runtime omitted:
.\package-release.ps1 -Version '2.3.0-srs-dev' -NoOCR
```

The default tests use synthetic images and isolated offscreen hosts; they do not replace system cursors or attach test clocks to Explorer. Legacy desktop-capture, system-cursor and Explorer checks require the explicit `-Test -InteractiveEffects` option and an idle test desktop. Production units and synthetic-capture test units are built separately.

The separate [Mac basic edition](docs/macOS使用说明.md) remains under `macos/`; this V16 migration targets Windows first.

Own source code is [MIT](LICENSE). Third-party components and supplied artwork retain their own terms; see [notices](THIRD_PARTY_NOTICES.md). The supplied person-image cursor assets require licensing review before public distribution; this build remains local.
