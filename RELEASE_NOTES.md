# Windows dev 首开修复 · 2026-12-04

- 修正首次直接打开录像列表时列宽挤在左侧的问题：按 Win32 最终可用宽度排版，保持截图四列、录像五列。
- 当前页先显示，其余页空闲时分批准备；复用页面、控件和图片缓存，移除生产路径中绘完即丢弃的全页预绘制，减轻首次打开阻塞。

本轮仅更新 `dev` 和本地测试包，未发布 Release。

# Windows dev 交互修复 · 2026-12-04

- 截图临时编辑保留外围遮罩和颜色画板，明确贴图后收起；动作按钮统一深色、小字号，画笔与文字使用对应指针。大图移动复用原生阴影，仅补画变化的遮罩区域。
- 时钟调整统一到上方入口，支持单击复选框同步选中、八方向缩放、原生右键配置与删除、Delete 草稿删除；纯倒计时不显示午休和工资字段。
- 共享中可立即修改上传权限，访问地址和下载保持连续。
- 录制和暂停期间可移动录屏描框，尺寸和录像文件不变；截屏列表去掉时长列。
- 修复设置创建重入、页面重复加载和刷新空白，收紧鼠标样式页右边距；界面自测隔离应用代理窗和桌面宿主。
- 托盘菜单移除位置调整和媒体列表重复入口；截屏、录屏、桌面直播显示当前保存的热键，停用时不显示按键。
- 设置页首次显示前预热原生控件、布局和首帧绘制，同 DPI 下复用；缓存鼠标预览图片，动态内容保持更新。

本轮仅更新 `dev` 和本地测试包，未发布 Release。

# Windows dev 测试更新 · 2026-12-03

本轮仅更新 `dev` 和本地测试包，未发布 Release。

- 桌面直播改用原生 Windows SRS `v8.0-d3`（8.0.74 开发版），保留 Windows H.264 编码，通过原生 RTMP 发布和浏览器 WHEP 播放，不需要 FFmpeg 进程、WSL、Docker 或 Python。
- 直播框和直播设置页提供复制观看地址、停止操作，删除额外弹出的控制窗口。
- 标题栏统一绘制最小化、关闭图标，移除最大化；最小化收起到托盘。
- 时钟增加壁纸全屏布局编辑、显示器选择和四角等比例缩放，保存后才应用到桌面。
- 默认 F1 截屏、F2 开始／停止录屏、Ctrl+F2 暂停／继续、F3 开始／停止直播；六项全局热键和编辑快捷键可分别设置。Esc 取消截图不会停止直播。

# Windows 2.2.0 历史记录

本地测试改进（尚未发布）：F2/F3 独立中空区域框；停止后录像列表；托盘双击进入截图/录像列表；修复选区遮罩污染原图亮度；双击图片复制；统一线条工具图标；简洁侧栏设置、集中快捷键和各功能页双向同步；调整位置移至时钟外观页。

- F1 框选后截图在原位保留，工具条单独摆放；拖动才移动，仅点击“提取文本”时调用本机 PP-OCRv4，结果可编辑和复制。
- 截图增加柔和边缘阴影、右键菜单、标注工具栏、撤销/重做和贴图；支持缩放、透明度、旋转/翻转/灰度和锁定位置。显示效果与源图片分离，导出不附加阴影。
- F1 框选时按住 Alt 显示像素放大镜、全屏辅助线、桌面坐标与 RGB/HEX，Shift 切换格式，C 复制颜色。
- F2 首次先框选，松开开始录屏，区域红框始终保留；再次按键暂停或继续，“停止并保存”输出 MP4。
- F3 先框选，再点击选框内部“开始推流”；lighttpd + H264 / WebRTC 提供局域网浏览器观看，由独立 DLL 统一启停。
- 默认观看人数上限 10 人，可调整，已实测两个并发接收端。端口占用时自动避让，停止后清理后台组件。
- 设置按截图、录屏、直播、倒计时分开，保留原有桌面倒计时、午休和收入规则。
- 完整 ZIP 包含离线 PP-OCR、直播组件和操作说明；首次录屏或直播点击“安装 / 修复组件”准备独立编码器。
- 当前录屏和直播提供画面，不采集声音。跨设备观看需要在同一局域网并允许所需网络连接。
- 两款参考程序的 PE 结构与局部伪代码分析记录见 docs/REFERENCE-ANALYSIS.md；Bandicam 的保护层后核心源码未还原。

Windows 2.2 adds explicit screenshot OCR, pausable region recording, and DLL-controlled lighttpd/WebRTC LAN viewing. Video only, no audio. Default viewer cap: 10, configurable; two simultaneous receiving peers were tested. Mac functionality is unchanged.

# OffWorkCountdown v2.1.1

## 简体中文

新增 Apple 芯片及 Intel 原生 macOS 下载包，完善中英文图文操作指南和实际程序截图。Windows 延续 v2.0.1 的午休 / 工作日 / 日薪收入计算、三种布局、文字自定义和可拖动浮动调整面板。

Mac 当前为基础倒计时版本：日班 / 夜班、毫秒读数、标题和进度开关、桌面位置、不透明度及菜单栏入口。Windows 的收入、午休 / 工作日规则及三布局扩展尚未移植到 Mac；详情见平台使用说明。

下载选择：Windows 64 位 EXE / windows-x64.zip；Apple M 系列 macos-arm64.zip；Intel Mac macos-x64.zip。Mac 需要 macOS 13+，尚未使用 Apple Developer ID 签名或进行 Apple 公证。ZIP 内附中英文图文指南，发布页附 SHA-256 校验文件。

Mac 原生编译及逻辑测试在两种架构上通过，未对所有桌面空间、台前调度和壁纸软件组合进行实机视觉验证。

此前线上 Windows 版本为 v2.0.1。需要恢复时先从托盘退出，再从该 Release 下载已验证 EXE 替换；保留 settings.ini，不回滚用户设置。

## English

Adds native Apple Silicon and Intel macOS packages, illustrated Chinese/English guides, and actual app screenshots. Windows retains the v2.0.1 lunch/workday/daily-pay income rules, three layouts, custom labels and draggable adjustment panel.

The Mac edition is a basic countdown: daily/overnight shifts, milliseconds, title/progress toggles, position, opacity and menu-bar controls. Windows income, lunch/workday rules and layout extensions are not yet included on Mac. See platform guides for differences.

Choose Windows x64 EXE/ZIP, Apple Silicon macos-arm64 ZIP, or Intel macos-x64 ZIP. Mac requires macOS 13+. Mac builds are not Developer ID signed or Apple notarized. Packages include illustrated bilingual guides; SHA-256 checksums are provided.

Native Mac builds and logic tests pass for both architectures. All desktop-space, Stage Manager and wallpaper combinations have not been visually tested.

Previous published Windows version: v2.0.1. For rollback, exit via the tray and replace the EXE with its verified Release binary. Retain settings.ini to preserve preferences.

## License / 协议

MIT License · Copyright (c) 2026 ohnobug. 下载包附 LICENSE，应用二进制沿用已验证构建，本次补充许可与文档。
