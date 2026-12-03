# OffWorkCountdown · 下班倒计时

[English](README.en.md) | **简体中文**

Windows / macOS 桌面倒计时小组件。Windows 版包含午休、工作日和收入估算，提供极简横条、信息卡片和圆钟三种布局；Mac 原生版提供基础日班 / 夜班倒计时、菜单栏设置和桌面位置调整。当前界面为中文。

第一次使用请看 **[Windows 图文说明](docs/使用说明.md)**、**[Mac 图文说明](docs/macOS使用说明.md)** 或 **[English guide](docs/GUIDE.en.md)**。下载 ZIP 后也可以直接打开包内 HTML 说明。

Windows 2.2 目前为本地测试版，尚未发布。新增截图、PP-OCR 提取文本、录屏和区域直播，见 **[新工具使用说明](docs/截图录屏直播使用说明.md)**。

| 默认快捷键 | 操作 |
| --- | --- |
| F1 | 截图原位保留，可拖动；点击“提取文本”才调用 PP-OCR |
| F2 | 先框选录屏，红框持续显示；再次按键暂停 / 继续 |
| F3 | 框选后点击内部“开始推流”，复制观看地址给其他机器用浏览器打开 |

F2/F3 松开框选后显示独立的中空区域框，桌面保持实时、可操作；拖动工具条移动，拖动四边或四角缩放，点击开始后固定范围。停止录屏会打开录像列表。双击托盘打开“截图与录像”，右键进入设置。快捷键有集中页面，也保留各功能页入口。

截屏、录屏、直播和倒计时分开设置。直播采用 lighttpd + H.264 / WebRTC，由 DLL 统一启停，默认 10 人上限可调，已验证两个接收端并发播放。录屏与直播当前采集画面，不采集声音；直播用于同一局域网。

截图支持柔和阴影、右键菜单、矩形/椭圆/箭头/画笔/荧光笔/马赛克/文字/橡皮擦、撤销重做和贴图。框选时按住 **Alt** 查看像素放大镜，**Shift** 切换 RGB/HEX，**C** 复制颜色。缩放与透明度只影响显示，保存保留源像素尺寸。

轻量便携版不需要 WebView2；基础截屏和时钟直接使用，大组件按功能安装。详见 [便携版说明](docs/PORTABLE.md)。托盘双击默认进入录像列表，左侧选择菜单，右侧显示列表或配置。

## 下载与运行

从 [Releases](https://github.com/ohnobug/OffWorkCountdown/releases) 下载并完整解压 Windows 的 `windows-x64.zip`。新工具需要 ZIP 中的辅助文件；首次录屏或直播请在设置中点击“安装 / 修复组件”，准备独立编码器。Mac 选择 Apple 芯片的 `macos-arm64.zip` 或 Intel 的 `macos-x64.zip`，需要 macOS 13 或更新版本。发布页附 SHA-256 校验文件。

## 界面截图

### Windows 三种布局

以下为程序直接导出的实际布局，使用示例日薪 300 元。数字倒计时、圆形时钟、收入、进度和文字可在设置中分别调整显示。

| 极简横条 | 信息卡片 | 圆钟布局 |
| :---: | :---: | :---: |
| ![极简横条：时钟、毫秒倒计时和实时收入](docs/screenshots/layout-strip.png) | ![信息卡片：毫秒倒计时和实时收入](docs/screenshots/layout-card.png) | ![圆钟布局：模拟时钟、倒计时和实时收入](docs/screenshots/layout-clock.png) |

想了解时间、午休、工资及文字选项的填写方式，请看 [Windows 图文说明](docs/使用说明.md)。

### macOS 设置

![Mac 设置](docs/images/macos-settings.png)

## 使用

1. 首次运行设置上班、下班时间，默认 09:00–18:00。
2. Windows 右键托盘时钟 →“调整位置”，拖动卡片后右键打开浮动调整面板；Mac 直接在调整卡片中拖动位置和不透明度。
3. Windows 点击调整面板的“保存”，Mac 点击“保存并嵌入桌面”。保存后普通窗口可以覆盖卡片，鼠标穿透卡片操作桌面。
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
- Windows 可设置午休、日薪和工作日，收入按有效工作时长估算，午休暂停增长；Mac 基础版每天重复，包括周末，尚不包含收入、工作日或三布局功能。
- 不更改原壁纸或桌面图标，不自动添加开机启动。

## 设置和兼容性

设置位于 `%LOCALAPPDATA%\OffWorkCountdown\settings.ini`。时间设置独立保存；位置调整在点击“保存并嵌入桌面”后写入。配置采用临时文件替换。

Windows 适用于 10 / 11 x64。桌面嵌入依赖 Explorer 未公开的 WorkerW 协议，系统版本和第三方动态壁纸软件可能影响兼容性。Mac 使用原生桌面窗口和菜单栏设置，尚不包含 Windows 的收入及布局扩展。两者均未对所有桌面 / 显示器组合进行实机视觉验证，详细限制见各平台操作指南。

运行时使用 Windows 自带的 `d3d11.dll` 和 `dcomp.dll`，无需额外图形库。升级或恢复前从托盘退出，再替换 EXE；保留设置文件即可保留偏好。

## 构建

开发环境：Lazarus 4.8 / Free Pascal 3.2.2 / x86_64-win64。在 Windows PowerShell 中运行：

```powershell
.\build.ps1 -LazarusDir 'D:\lazarus' -Test
.\tools\setup-runtime.ps1
.\package-release.ps1 -Version '2.2.0' -LazarusDir 'D:\lazarus'
```

脚本生成资源和 `bin\OffWorkCountdown.exe`，指定 `-Test` 时执行时间 / 配置及 DirectComposition 检查。首次先运行脚本生成 `app.res`，之后可在 Lazarus 中打开 `OffWorkCountdown.lpi`。界面由代码创建，无需 `.lfm`。

`src/mainform.pas` 负责卡片与交互，`workclock.pas` 负责时间计算，`appconfig.pas` 负责配置，`desktophost.pas` 负责桌面挂接，`compositionrenderer.pas` 负责位图合成。`tests/` 提供逻辑、配置、合成及桌面诊断检查。

Mac 源码位于 `macos/`，在 Mac 运行 `bash macos/build.sh 2.1.1` 可测试并构建 `.app` 和 ZIP。Mac 包尚未使用 Apple Developer ID 签名或进行 Apple 公证，首次打开可能需要核验来源，参见 Mac 操作指南。

## 发布

见 [发布说明](RELEASE_NOTES.md)。源码仓库不包含个人设置、本机运行记录或编译产物。便携包包含程序、中英文说明和校验文件。

## 开源协议

本项目采用 [MIT 协议](LICENSE)，允许使用、修改和再分发。
