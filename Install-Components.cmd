@echo off
cd /d "%~dp0"
echo Installing local OCR, recording and streaming components...
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\setup-runtime.ps1"
if errorlevel 1 (
  echo Installation failed. Check the messages above and try again.
) else (
  echo Installation complete. You can close this window.
)
pause
