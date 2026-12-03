# OffWorkCountdown Lazarus 交付包
作者：ohnobug · https://github.com/ohnobug/OffWorkCountdown

这是 V16 的迁移起点，不是完整可发布版本。原始 HTML 是完整视觉及交互规范。源码是独立 LCL 骨架，不覆盖现有仓库。Windows 下安装 Lazarus/FPC，打开 src/desktoptools.lpr 创建项目（或使用附带 lpi），编译输出到 src。文件共享演示依赖 Python 3.9+ 在 PATH 中。未在 Lazarus 编译验证。

## 实现清单
- 原生骨架：720×540，10 个导航页、截图/录屏路径及快捷键 INI 保存、普通数字时钟、关于链接、共享目录/端口/接收开关、启动停止子进程。
- 文件共享：Python HTTP 演示，浏览/下载/上传（仅根目录，100MB，禁止覆盖）；未提供认证/TLS，仅可信局域网。正式版替换为 FPC fphttpserver，绑定指定网卡，校验真实路径及重解析点、上传临时文件原子提交、限制并发和容量、访问令牌、CSRF 防护。当前演示可能留下中断上传的部分文件，不能公开部署。
- 截图：Windows RegisterHotKey + BitBlt/桌面捕获，区域覆盖窗，PNG 保存，OCR 使用现有组件；编辑支持撤销、取色、复制、保存。录屏：复用现有 FFmpeg/捕获模块，F2 开始暂停继续，帧率、鼠标、保存路径；文件列表读取真实文件，ffprobe 元数据，ShellExecute 播放和定位。直播：F3 区域选择，复用捕获编码，HTTP MJPEG 或现有协议，端口/帧率/画质/人数限制。以上尚未接入骨架。
- 鼠标：25主题，爱坤第一，17角色共425个 PNG 和 CUR，透明素材来自 V16；非普通状态是程序化符号草稿，部分角色（手写、链接、人员等）仅占位符，热点须实测，等待动画 ANI 未实现。Windows 应用使用 LoadCursorFromFile + SetSystemCursor 或用户光标方案，备份并恢复原方案，不能把共享句柄直接交给 SetSystemCursor。人物素材公开发布前核查授权。
- 时钟：assets/clocks.json 是36模板清单，V16 包含完整 SVG/HTML 绘制与配置逻辑。原生仅数字时钟示例；迁移为 TCustomControl.Canvas 绘制，圆盘按 sin/cos 计算刻度及指针，使用单一 TTimer 刷新，秒表使用单调计时，工作时间扣除午休并按工作日计算，世界时钟使用 Windows 动态时区及夏令时。每实例独立 ID、位置、透明度、缩放、字体、颜色、时区、显示器、锁定、鼠标穿透；使用无边框工具窗，WS_EX_LAYERED/WS_EX_TRANSPARENT，桌面层级需验证 Explorer 重启及多显示器 DPI。支持勾选、多实例、独立配置、拖动预览。分类栏独立一行。
- UI：以 reference/desktop-tools-v16.html 为准，不应把当前原生骨架视为像素级还原。保持无副标题、紧凑边距、列表填充、右侧配置、完整 GitHub URL。正式版采用 LCL 自绘控件或原生控件统一主题。

## 验收
逐页对照 HTML；检查 F1/F2/F3 冲突、录制文件有效、OCR、直播人数限制、共享上传关闭时拒绝、路径穿越与覆盖拒绝、鼠标恢复及热点、36模板和多实例持久化、DPI 100/150/200%、Explorer 重启。先在测试机验证再发布。
