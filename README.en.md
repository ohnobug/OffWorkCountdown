# 办工具王 · Native Windows desktop tools

Portable screenshots, recording, desktop streaming, IM file sharing, cursor themes and desktop clocks. The current version is **2.4.0-dev**, a **local test build with no published Release**. The repository retains its original OffWorkCountdown name.

By **ohnobug** · [https://github.com/ohnobug/OffWorkCountdown](https://github.com/ohnobug/OffWorkCountdown)

It uses Lazarus / Free Pascal, native LCL controls and Canvas in a compact 720 × 540 logical-pixel window. No WebView2 or Electron is required. Fully extract the ZIP and run **`办工具王.exe`**. The UI and [illustrated guide](docs/V16使用说明.md) are Chinese; [capture instructions](docs/CAPTURE.en.md) are also available in English. Both guides have offline HTML versions in the ZIP.

Ongoing development and test updates use the `dev` branch.

Single-click the tray icon to open the workspace. The ten sidebar pages cover recordings, screenshots, capture settings, recording settings, desktop streaming, file sharing, cursor themes, desktop clocks, hotkeys and help.

- **F1:** hover and click to select a window, or drag a custom region. In temporary editing, the default Move tool moves the selection and recrops its new location from the frozen desktop. Eight red handles adjust its bounds. Double-click to copy and close; click outside the selection or choose Pin to screen to keep a pin. A pinned image then moves as a whole, and double-clicking copies it without closing it. Clicking outside a pin hides its toolbar. OCR and QR recognition run only when requested; links never open automatically.
- **F2:** prepare a recording region and click REC. Press F2 again while recording to stop, or Ctrl+F2 to pause/resume. Start, stop and pause bindings are independently configurable.
- **F3:** restore the last streaming region and click Start; press F3 while streaming to stop. Viewers open the complete URL in a browser. Multiple viewers and a configurable limit are supported.
- **IM file sharing:** native Free Pascal HTTP with directory browsing, thumbnails, downloads, optional drag-and-drop uploads and live LAN chat. Check Allow receiving files to enable uploads (100 MB per file, no overwrite). Upload permission can change while running without changing the address, downloads or chat.
- The page assigns a random visitor number automatically. Users may change their nickname; only that preference is kept in same-origin `localStorage`, with an in-memory fallback if storage is blocked. Chat shows the session's last 200 messages. A service restart starts a fresh conversation; an old page offers Refresh to obtain current send credentials.
- Random and fixed address modes control the URL path. A **fixed path does not fix the computer's IP**; after network, IP or port changes, check and copy the complete address again. `127.0.0.1` is local-only; `0.0.0.0` is a listening setting, not a viewer address.
- 25 cursor themes, 17 roles, adjustable hotspots and scale, native ANI waiting animation, and restoration on exit.
- 36 clock styles with multiple independent instances, work/income schedules excluding lunch, time zones/DST, monitor placement, locking and click-through.

Use Adjust desktop position above the clock library to edit **enabled clocks only**. Select and drag clocks, or use the eight handles to resize proportionally (60–200%). The context menu can configure, lock, enable click-through, delete or move a clock to another monitor. Save applies the draft; Cancel preserves the desktop. The real desktop clock menu also provides Move to monitor. A clock card's checkbox selects and toggles it in one click.

Six global actions—screenshot, recording start/stop/pause and streaming start/stop—use synchronized dropdowns on the central hotkey page and individual feature pages. Choose Disabled to remove a binding. Start/stop for the same feature may share one key and toggle by state; unrelated actions cannot conflict. Local editor actions have separate dropdowns.

Chat is provided **only on the sharing web page**; the native window controls the service. **帮助与关于 → 启动设置 → 开机启动** is off by default. Enable and save it to start in the background at the current user's Windows sign-in, without opening settings or requiring administrator rights. After moving the portable folder, open settings and save to update the enabled startup path.

The workspace has one reusable window. Screenshot lists omit duration; recording lists retain it. During recording or pause, drag the frame's header to move the capture region without changing video size, output file or elapsed time.

Settings show the current page first, then prepare other pages in idle batches. Later switches reuse page instances, native controls and cached images. Clocks and service state remain live, and file data refreshes on demand.

![Native Windows workspace](docs/screenshots/v16-recordings.png)
![Recording frame](docs/screenshots/recording-frame-v5.png)
![Desktop clocks](docs/screenshots/v16-clock.png)
![IM file sharing and live chat; synthetic example](docs/screenshots/im-share-desktop.png)

Recording and streaming encode through **Windows Media Foundation**, without external FFmpeg/ffprobe executables. Metadata uses the system SourceReader. Windows N editions may require the optional Media Feature Pack. Native RTMP publishing feeds SRS; optional lighttpd/SRS components provide browser WebRTC under native DLL control. SRS is pinned to the native Windows `v8.0-d3` (8.0.74 prerelease), with no WSL, Docker or system Python requirement. Local PP-OCR uses its optional portable Python/ONNX runtime. Recording and streaming currently capture video only.

QR recognition uses the bundled offline `QRCodeNative.dll` without Python. Copy a decoded result or manually open a supported web link. Local PP-OCR remains a separate optional component.

Portable packages include `portable.ini`: one `data/config.json` holds settings and the media index, with default `screenshots` and `recordings` folders beside the executable. Keep these folders when moving or upgrading. Existing installs without the marker retain their AppData preferences and migration backups. See [portable details](docs/PORTABLE.md).

Build on Windows x64 with Lazarus 4.8 / FPC 3.2.2:

```powershell
.\build.ps1 -LazarusDir 'D:\lazarus' -Test
.\package-release.ps1 -Version '2.4.0-dev'
# Optional complete offline runtime:
.\package-release.ps1 -Version '2.4.0-dev' -FullRuntime
# SRS included, OCR runtime omitted:
.\package-release.ps1 -Version '2.4.0-dev' -NoOCR
```

The default tests use synthetic images and isolated offscreen hosts; they do not replace system cursors or attach test clocks to Explorer. Legacy desktop-capture, system-cursor and Explorer checks require the explicit `-Test -InteractiveEffects` option and an idle test desktop. Production units and synthetic-capture test units are built separately.

The separate [Mac basic edition](docs/macOS使用说明.md) remains under `macos/`; this V16 migration targets Windows first.

Own source code is [MIT](LICENSE). Third-party components and supplied artwork retain their own terms; see [notices](THIRD_PARTY_NOTICES.md). The supplied person-image cursor assets require licensing review before public distribution; this build remains local.
