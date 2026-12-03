@echo off
cd /d "%~dp0"
set "component=%~1"
if defined component goto install
echo 1. OCR text extraction
echo 2. Screen recording
echo 3. Desktop streaming
echo 4. All components
choice /c 1234 /n /m "Choose a component (1-4): "
if errorlevel 4 set "component=All"
if errorlevel 3 if not defined component set "component=Live"
if errorlevel 2 if not defined component set "component=Recording"
if errorlevel 1 if not defined component set "component=OCR"
:install
echo Installing local %component% components...
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\setup-runtime.ps1" -Component "%component%"
if errorlevel 1 (
  echo Installation failed. Check the messages above and try again.
) else (
  echo Installation complete. You can close this window.
)
pause
