# OffWorkCountdown · 原生桌面工具

所有设置和媒体索引统一保存在一个 `config.json`；旧配置首次启动自动迁移并保留备份。F1/F2/F3 只是默认值，可在设置中自由修改。

作者 **ohnobug** · [https://github.com/ohnobug/OffWorkCountdown](https://github.com/ohnobug/OffWorkCountdown)

Windows 10/11 x64 的便携小工具：截屏、录屏、本地文字识别、桌面直播、文件共享、鼠标主题和桌面时钟。使用 Lazarus / Free Pascal、LCL 与 Canvas，主窗口 **720 × 540 逻辑像素**，不依赖 WebView2、Electron 或浏览器。

**V16 当前是本地测试版，尚未发布 Release。** 原发布版本与 Mac 基础版功能不同。设计依据保留在 [desktop-tools-v16.html](reference/desktop-tools-v16.html) 与 [recording-frame-v5.html](reference/recording-frame-v5.html)。

当前开发与测试更新统一在 `dev` 分支进行。

第一次使用请看 **[V16 图文说明](docs/V16使用说明.md)**；ZIP 内打开 `Start-Here.html` 或 `docs/V16使用说明.html` 即可离线阅读。

## 使用

完整解压 ZIP，运行 `OffWorkCountdown.exe`。单击右下角托盘图标打开主窗口，左侧选择页面，右侧显示文件或配置。关闭主窗口后仍驻留托盘，从右键菜单选择“退出”结束程序。

截图临时编辑会保留外围遮罩和颜色画板，明确贴到屏幕后才撤掉遮罩、收起工具栏。录屏和暂停期间可拖动工具条移动捕获位置，画面尺寸保持不变。文件共享运行中可直接开关上传权限，无需换地址。

设置窗口首次显示前准备各页原生控件、布局和首帧绘制，后续切换复用；鼠标预览图片也会缓存。时钟与服务状态继续更新，文件列表按需刷新，不把界面冻结成图片。

| 默认快捷键 | 操作 |
| --- | --- |
| F1 | 框选后原位编辑；双击复制并关闭，点击“贴到屏幕”才固定贴图；点击“提取文本”才调用 PP-OCR |
| F2 | 显示录屏区域，点击 REC 开始；录制中再按 F2 停止，Ctrl+F2 暂停／继续 |
| F3 | 恢复上次直播区域，点击开始推流；直播中再按 F3 停止 |

| 页面 | 功能 |
| --- | --- |
| 录像列表 / 截屏列表 | 真实文件、搜索、系统读取元数据、打开和定位 |
| 截屏设置 / 录屏设置 / 桌面直播 | 各功能配置与独立快捷键入口 |
| 文件共享 | 原生 Free Pascal HTTP，浏览下载，可选网页拖放上传 |
| 鼠标样式 | 25 套主题，爱坤首位，17 种角色，大小、热点、原生 ANI 等待动画，退出恢复 |
| 桌面时钟 | 36 种样式，多选、同款多实例、独立配置，锁定、穿透、多显示器与时区 |
| 快捷键 / 帮助与关于 | 集中热键、编辑快捷键下拉选择、使用帮助和完整项目地址 |

![原生主窗口：录像列表](docs/screenshots/v16-recordings.png)

## 录屏与直播

**不再依赖 FFmpeg 或 ffprobe。** 画面使用 Windows GDI / CAPTUREBLT 捕获，系统 Media Foundation 编码 H.264。录屏直接写 MP4，暂停时间不会计入录像；停止异步完成保存。视频元数据使用系统 SourceReader，图片使用 Free Pascal 读取。

![原生录像框 V5](docs/screenshots/recording-frame-v5.png)

工具条与区域框独立显示，支持尺寸、全屏、倒数、不透明度、置顶和绘图。准备时可拖拽调整；录制后区域固定，红框表示录制、黄框表示暂停。标注实际进入录像。

直播使用系统 H.264 编码、原生 RTMP 发布与 lighttpd / SRS 浏览器 WebRTC，DLL 统一启停，支持多人观看与人数上限。录屏和直播当前只采集画面，不采集声音。Windows 原生 SRS 当前固定为 `v8.0-d3`（8.0.74，开发版），无需 WSL、Docker 或系统 Python。

普通 Windows 10/11 带有媒体组件；Windows N 版缺少时需在“可选功能”中安装 Media Feature Pack。系统组件动态加载，缺失不会阻止截屏、时钟等功能启动。

## 文件共享

选择文件夹和端口后启动，监听地址默认 `0.0.0.0`（所有网卡），也可指定本机 IPv4。点击访问地址旁的“复制”，其他设备打开完整地址，即可浏览、下载；勾选允许上传后，对方可把文件拖进网页。每个文件最多 100 MB，同名不覆盖。使用访问令牌、上传校验、路径与重解析点检查、临时文件原子提交及并发限制。`127.0.0.1` 仅本机访问。

![原生文件共享设置](docs/screenshots/v16-share.png)

## 时钟与光标

勾选样式显示桌面时钟；选择卡片修改配置，或增加同款实例。工作与收入样式可填写开始、结束、午休开始、午休分钟、工作日及每日工资，午休收入暂停，累计精确到分。标签和金额前缀都可以修改或清空。世界时钟使用 Windows 动态时区与夏令时规则，秒表使用单调时钟。

样式列表上方的“调整桌面位置”打开壁纸全屏编辑。点击时钟后可拖动四边、四角等比例缩放（60%—200%），右键配置、锁定、穿透或删除，也可用 Delete 删除。保存后才应用到桌面，取消保留原布局和实例。纯倒计时仅展示上下班时间相关配置。

![36 种桌面时钟与独立配置](docs/screenshots/v16-clock.png)

![25 套光标与 17 种状态](docs/screenshots/v16-cursor.png)

## 便携配置与组件

带 `portable.ini` 的包把配置放在程序旁的 `data`，默认媒体文件放在 `screenshots`、`recordings`。移动软件时保留这些目录。没有标记的已有安装继续沿用 `%LOCALAPPDATA%\OffWorkCountdown`。配置采用原子替换，JSON 保留有效备份，损坏原件另存备份。

| 功能 | 附加运行组件 |
| --- | --- |
| 截屏、贴图、录屏、文件共享、光标、时钟 | Windows 系统组件，无需额外编码器 |
| 提取文本 | 可选便携 Python、PP-OCR 模型与推理库，全部本地运行 |
| 桌面直播 | 可选 lighttpd、SRS；系统负责 H.264 编码 |

详见 [便携说明](docs/PORTABLE.md)。当前本地测试不发布；直播组件支持从 `components/live-runtime-windows-x64.zip` 离线安装。

## 构建与测试

Lazarus 4.8 / Free Pascal 3.2.2，Windows x64：

```powershell
.\build.ps1 -LazarusDir 'D:\lazarus' -Test
.\package-release.ps1 -Version '2.2.0-v16-local'
# 含 OCR / 直播组件的离线包：
.\package-release.ps1 -Version '2.2.0-v16-local' -FullRuntime
# 含 SRS 直播组件，不含 OCR 运行时：
.\package-release.ps1 -Version '2.3.0-srs-dev' -NoOCR
```

打开 `OffWorkCountdown.lpi` 也可开发。所有界面由代码创建，无 `.lfm` 或 WebView。测试涵盖截图编辑、区域框、原生媒体、文件共享、时钟、光标、持久化及 100/150/200% 布局；物理多显示器和不同驱动仍需各环境验收。详细记录见 [V16 迁移验收](docs/V16-MIGRATION.md)。

默认 `-Test` 使用合成图片和隔离的离屏窗口，不替换系统指针、不向 Explorer 嵌入测试时钟。旧的真实桌面录制、系统光标替换和 Explorer 嵌入检查需明确添加 `-InteractiveEffects`，只在空闲测试桌面执行。正式构建与合成录屏测试使用独立的编译单元目录。

Mac 基础版源码仍在 `macos/`，见 [Mac 说明](docs/macOS使用说明.md)；本轮 V16 新功能先完成 Windows。

## 协议

项目自有源码采用 [MIT](LICENSE)。第三方运行库与交付素材保留各自许可，见 [THIRD_PARTY_NOTICES](THIRD_PARTY_NOTICES.md)。交付包中的人物光标公开分发前需核对授权，本轮仅本地测试。
