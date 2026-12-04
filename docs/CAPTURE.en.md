# Windows capture, OCR, recording and live viewing

Fully extract the Windows ZIP. If components are missing, use **安装 / 修复组件** in settings or double-click `Install-Components.cmd`. This installs local components in the app folder without replacing system Python. The first component installation needs Internet access. The new tools are Windows features; the Mac edition remains a countdown app.

## F1 screenshots

Press F1, drag a region and release. The screenshot stays at its original position and size, with the area outside dimmed and the drawing/color toolbar visible. Use the move tool to drag the image; dragging the toolbar background also moves it. Double-click or **复制** copies the image and closes this temporary editor. **保存** saves a PNG and keeps editing available. Only clicking **提取文本** starts local PP-OCR. Opening, moving or saving a screenshot never automatically invokes OCR. Edit the result and click **复制全部文本** to copy it. Escape cancels a selection or closes a screenshot. Right-clicking the image opens a menu.

The toolbar provides move, rectangle, ellipse, arrow, pen, translucent highlight, mosaic, text, eraser, undo/redo, color and stroke width. Pen and text tools have matching pointers. Hover to see tool names. The eraser restores the original pixels of the current source image. Ctrl+Z undoes; Ctrl+Y redoes. Copy/save/OCR use the edited image. Explicitly choosing **贴到屏幕** removes the outside mask and hides the toolbar; double-clicking this pinned image copies it while keeping the pin.

The context menu controls toolbar and shadow visibility, zoom, display opacity, rotation/flip/grayscale, clipboard image replacement, position lock and close. Zoom and opacity affect display only: exported images retain source pixel dimensions. The window shadow is excluded from exports and OCR. Image transforms and replacement can be undone.

While selecting with F1, hold **Alt** to see a pixel magnifier, crosshair, desktop coordinates and RGB color. Negative multi-monitor coordinates are retained. While holding Alt, press **Shift** to toggle RGB/HEX and **C** to copy the color. Copying a color does not finish capture or invoke OCR.

## F2 recording

Press F2 to prepare a recording region. Drag its toolbar background to move it, and edges or corners to resize. Click **REC** to start. A persistent red frame marks the captured region. During recording or pause, dragging the header moves the capture origin while preserving video size, file and elapsed time; stop before resizing. The default F2 stops; Ctrl+F2 pauses/resumes. Start, stop and pause bindings can be configured independently. Stopping saves H.264 MP4 and opens the recording list. Pauses are excluded from the recording duration. Recording is currently video-only.

## F3 live viewing

Press F3 to restore the previous streaming region, or use the default size on first use. Drag the toolbar background to move it, and edges/corners to resize. Click **开始推流** on its attached toolbar to start. Capture bounds stay fixed during streaming; stop to adjust again. Copy the full viewing URL on the frame or live settings page and open it on another LAN device. The default F3 stops an active stream; Escape and screenshot cancellation do not stop it. No separate control window appears.

The DLL manages native lighttpd and SRS, with Windows Media Foundation H.264 encoding and project-native RTMP publishing. Each session has a new random viewing path. Old URLs stop working when streaming ends. Select the real LAN address rather than 127.0.0.1. Port 8765 is preferred; an available port is selected if it is already occupied. Windows may ask you to allow lighttpd and SRS network access; the app does not change firewall rules. Web-page HTTP and WebRTC media are separate connections. No public Internet relay or remote-control feature is configured. SRS is pinned to the native Windows v8.0-d3 prerelease; see the current V16 guide for controls and configurable shortcuts.

Defaults are 15 FPS, quality 75 and a 10-viewer cap. The cap can be set to 1–100; actual capacity depends on CPU and network bandwidth. Two simultaneous receiving peers have been tested. One capture/encode pipeline is shared between viewers. Streaming currently sends video without audio.

## Settings and hotkey conflicts

The sidebar separates screenshot, recording, live, clock and shortcut settings. The central **快捷键** page and individual feature pages edit the same customizable global shortcuts with two-way synchronization. Clock position adjustment is above the clock library. F12 is reserved by Windows. If Snipaste owns F1/F3, exit it or choose different shortcuts.

Single-click the tray icon to open the workspace, defaulting to the recording list. Repeated clicks reuse the same window. Screenshot lists omit duration; video lists retain it. Double-click an entry to open it; reveal it in Explorer or refresh the list. Screenshot originals are automatically archived by default; turn off **自动保存截图到列表** in screenshot settings to disable that. Manually saved edits are also indexed. Right-click the tray for settings, capture, recording or desktop streaming. All three action labels show their current saved hotkeys and omit disabled keys.
