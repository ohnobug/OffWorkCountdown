# Windows capture, OCR, recording and live viewing

Fully extract the Windows ZIP. If components are missing, use **安装 / 修复组件** in settings or double-click `Install-Components.cmd`. This installs local components in the app folder without replacing system Python. The first component installation needs Internet access. The new tools are Windows features; the Mac edition remains a countdown app.

## F1 screenshots

Press F1, drag a region and release. The screenshot stays at its original position and size, with a soft shadow and separate toolbar. Use the move tool to drag the image; dragging the toolbar background also moves it. **复制** copies the image; **保存** saves a PNG. Only clicking **提取文本** starts local PP-OCR. Opening, moving or saving a screenshot never automatically invokes OCR. Edit the result and click **复制全部文本** to copy it. Escape cancels a selection or closes a screenshot. Right-clicking the image opens a menu.

The toolbar provides move, rectangle, ellipse, arrow, pen, translucent highlight, mosaic, text, eraser, undo/redo, color and stroke width. Hover to see tool names. The eraser restores the original pixels of the current source image. Ctrl+Z undoes; Ctrl+Y redoes. Copy/save/OCR use the edited image. **贴图** hides the toolbar and returns to moving the image.

The context menu controls toolbar and shadow visibility, zoom, display opacity, rotation/flip/grayscale, clipboard image replacement, position lock and close. Zoom and opacity affect display only: exported images retain source pixel dimensions. The window shadow is excluded from exports and OCR. Image transforms and replacement can be undone.

While selecting with F1, hold **Alt** to see a pixel magnifier, crosshair, desktop coordinates and RGB color. Negative multi-monitor coordinates are retained. While holding Alt, press **Shift** to toggle RGB/HEX and **C** to copy the color. Copying a color does not finish capture or invoke OCR.

## F2 recording

Press F2 and select a region. A hollow, independent frame remains on the live desktop. Drag its toolbar background to move it, and edges or corners to resize. Click **开始录屏**, or press F2 again, to start. A persistent red frame marks the fixed recording region. F2 pauses/resumes. Click **停止并保存** to export H264 MP4 and open the recording list with the new video selected. Pauses are excluded from the merged recording. Current recording is video-only. Exiting finishes an active recording first. Failed exports retain recovery segments; successful exports remove them.

## F3 live viewing

Press F3 and select a region. An independent hollow frame leaves the desktop live and interactive. Drag the toolbar background to move it, and edges/corners to resize. Click **开始推流** on its attached toolbar to start. Minimum frame size is 192 × 100 pixels. Capture bounds stay fixed while recording/streaming; stop to adjust again. Copy the full viewing URL and open it on another LAN device. **停止直播** stops streaming. **收起** hides the control window; F3 shows it again.

The DLL manages native lighttpd, FFmpeg H264 publishing and MediaMTX/WebRTC delivery. Each session has a new random viewing path. Old URLs stop working when streaming ends. Select the real LAN address rather than 127.0.0.1. Port 8765 is preferred; an available port is selected if it is already occupied. Windows may ask you to allow lighttpd and MediaMTX network access; the app does not change firewall rules. Web-page HTTP and WebRTC media are separate connections. No public Internet relay or remote-control feature is configured.

Defaults are 15 FPS, quality 75 and a 10-viewer cap. The cap can be set to 1–100; actual capacity depends on CPU and network bandwidth. Two simultaneous receiving peers have been tested. One capture/encode pipeline is shared between viewers. Streaming currently sends video without audio.

## Settings and hotkey conflicts

The sidebar separates screenshot, recording, live, clock and shortcut settings. The central **快捷键** page and individual feature pages edit the same F1/F2/F3 values with two-way synchronization. Clock position adjustment is inside **时钟 → 外观**. F12 is reserved by Windows. If Snipaste owns F1/F3, exit it or choose different shortcuts.

Double-click the tray icon to open **截图与录像**, with separate screenshot and video lists. Double-click an entry to open it; reveal it in Explorer or refresh the list. Screenshot originals are automatically archived by default; turn off **自动保存截图到列表** in screenshot settings to disable that. Manually saved edits are also indexed. Double-clicking a pinned screenshot copies it without darkening its content. Right-click the tray for settings or **调整倒计时位置**.
