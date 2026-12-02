# Windows capture, OCR, recording and live viewing

Fully extract the Windows ZIP. If components are missing, use **安装 / 修复组件** in settings or double-click `Install-Components.cmd`. This installs local components in the app folder without replacing system Python. The first component installation needs Internet access. The new tools are Windows features; the Mac edition remains a countdown app.

## F1 screenshots

Press F1, drag a region and release. The screenshot stays at its original position and size, with a separate toolbar beside it. Drag the image or toolbar background to move it. **复制** copies the image; **保存** saves a PNG. Only clicking **提取文本** starts local PP-OCR. Opening, moving or saving a screenshot never automatically invokes OCR. Edit the result and click **复制全部文本** to copy it. Escape cancels a selection or closes a screenshot; right-clicking a screenshot also closes it.

## F2 recording

Press F2 and select a region. Recording starts on release and a persistent red frame marks the region. Press F2 to pause, and again to resume. Click **停止并保存** to export H264 MP4. Pauses are excluded from the merged recording. Settings control the video output folder, frame rate and cursor. Current recording is video-only, without system or microphone audio. Exiting the app finishes an active recording first. On export failure the notification identifies the recovery segments; successful export removes temporary segments.

## F3 live viewing

Press F3, select a region, then move the selection or adjust its corners. Click **开始推流** inside it to start. Selection alone does not start streaming; the minimum region is 100 × 44 pixels. Copy the complete viewing URL from the control window and open it on another device on the same LAN. **停止直播** stops streaming. **收起** hides the control window; F3 shows it again.

The DLL manages native lighttpd, FFmpeg H264 publishing and MediaMTX/WebRTC delivery. Each session has a new random viewing path. Old URLs stop working when streaming ends. Select the real LAN address rather than 127.0.0.1. Port 8765 is preferred; an available port is selected if it is already occupied. Windows may ask you to allow lighttpd and MediaMTX network access; the app does not change firewall rules. Web-page HTTP and WebRTC media are separate connections. No public Internet relay or remote-control feature is configured.

Defaults are 15 FPS, quality 75 and a 10-viewer cap. The cap can be set to 1–100; actual capacity depends on CPU and network bandwidth. Two simultaneous receiving peers have been tested. One capture/encode pipeline is shared between viewers. Streaming currently sends video without audio.

## Settings and hotkey conflicts

**截屏设置**, **录屏设置**, **直播设置** and **下班倒计时设置** separate the four functions. The countdown retains work/income, appearance and label subpages. F1/F2/F3 defaults can be changed independently. If Snipaste already owns F1/F3, exit it or choose different shortcuts. F12 is reserved by Windows.
