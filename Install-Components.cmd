@echo off
chcp 65001 >nul
title 办工具王 - 可选组件
cd /d "%~dp0"
set "component=%~1"
if defined component goto install
echo 办工具王 2.4.0-dev - 安装或修复可选组件
echo.
echo 1. OCR 文字识别
echo 2. 录屏系统组件检查
echo 3. 桌面直播 lighttpd / SRS
echo 4. 全部可选组件
echo.
echo 截图、离线二维码、IM文件共享和时钟无需安装这些组件。
choice /c 1234 /n /m "选择项目 (1-4): "
if errorlevel 4 set "component=All"
if errorlevel 3 if not defined component set "component=Live"
if errorlevel 2 if not defined component set "component=Recording"
if errorlevel 1 if not defined component set "component=OCR"
:install
echo 正在准备本机 %component% 组件...
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\setup-runtime.ps1" -Component "%component%"
if errorlevel 1 (
  echo 安装失败，请查看上方提示后重试。
) else (
  echo 准备完成，可以关闭此窗口。
)
pause
