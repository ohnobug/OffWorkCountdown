# OffWorkCountdown · 下班倒计时

[English](README.en.md) | **简体中文**

Windows x64 桌面倒计时小组件，显示距离下班的时、分、秒和毫秒。保存位置后嵌入桌面壁纸层，普通窗口可以覆盖它。使用 Lazarus / Free Pascal 编写，当前界面为中文。

## 下载与运行

从 [Releases](https://github.com/ohnobug/OffWorkCountdown/releases/latest) 下载 `OffWorkCountdown.exe` 直接运行，或解压 `OffWorkCountdown-v1.0.0-windows-x64.zip`。无需安装、管理员权限或额外图形库。发布页附 EXE、ZIP 的 `SHA256SUMS.txt` 校验文件。

## 使用

1. 首次运行设置上班、下班时间，默认 09:00–18:00。
2. 在卡片标题、数字或进度区域按住鼠标左键拖动，调整位置和不透明度。
3. 点击“保存并嵌入桌面”。卡片进入桌面层后，不接收鼠标输入，不占用常驻任务栏。
4. 右键托盘绿色时钟图标，打开时间设置或调整位置；图标可能位于托盘折叠菜单中。
5. 再次双击 EXE 可唤起正在运行程序的设置。“仅调整桌面位置”恢复为可拖动模式。
6. 使用托盘右键菜单中的“退出”关闭程序。

调整模式下 Enter 保存位置，Esc 取消已有位置的调整；首次无保存位置时请点击保存按钮。

## 功能

- 使用系统时钟计算倒计时，支持日班和跨午夜夜班，例如 22:00–次日 06:00。
- 显示待上班 / 上班中 / 已下班状态，下班后归零并尝试发送托盘提醒。
- 标题、工作进度可分别开关，默认均隐藏。关闭进度时同时隐藏百分比和进度条。
- 调整模式提供 40%–100% 不透明度，默认 90%，保存后下次启动恢复。
- 保存时间、位置和显示选项；支持多显示器负坐标，并将位置限制在现有显示器范围内。
- 通过 DirectComposition 提交卡片位图，桌面层重建后尝试重新挂接，渲染失败时返回可见的调整模式。
- 不更改原壁纸或桌面图标，不自动添加开机启动；每天重复，包括周末。

## 设置和兼容性

设置位于 `%LOCALAPPDATA%\OffWorkCountdown\settings.ini`。时间设置独立保存；位置调整在点击“保存并嵌入桌面”后写入。配置采用临时文件替换。

适用于 Windows 10 / 11 x64。桌面嵌入依赖 Explorer 未公开的 WorkerW 协议，系统版本和第三方动态壁纸软件可能影响兼容性。当前没有工作日 / 节假日筛选，未对所有 Windows 版本、显示器切换和 Explorer 重启组合做完整验证。

运行时使用 Windows 自带的 `d3d11.dll` 和 `dcomp.dll`，无需额外图形库。升级或恢复前从托盘退出，再替换 EXE；保留设置文件即可保留偏好。

## 构建

开发环境：Lazarus 4.8 / Free Pascal 3.2.2 / x86_64-win64。在 Windows PowerShell 中运行：

```powershell
.\build.ps1 -LazarusDir 'D:\lazarus' -Test
.\package-release.ps1 -Version '1.0.0' -LazarusDir 'D:\lazarus'
```

脚本生成资源和 `bin\OffWorkCountdown.exe`，指定 `-Test` 时执行时间 / 配置及 DirectComposition 检查。首次先运行脚本生成 `app.res`，之后可在 Lazarus 中打开 `OffWorkCountdown.lpi`。界面由代码创建，无需 `.lfm`。

`src/mainform.pas` 负责卡片与交互，`workclock.pas` 负责时间计算，`appconfig.pas` 负责配置，`desktophost.pas` 负责桌面挂接，`compositionrenderer.pas` 负责位图合成。`tests/` 提供逻辑、配置、合成及桌面诊断检查。

## 发布

见 [发布说明](RELEASE_NOTES.md)。源码仓库不包含个人设置、本机运行记录或编译产物。便携包包含程序、中英文说明和校验文件。
