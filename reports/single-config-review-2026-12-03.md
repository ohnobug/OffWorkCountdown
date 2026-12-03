# 单文件配置与本地交付验证

基线 `a2eb1438`，开发前推送标签 `checkpoint-2026-12-03-before-single-json-config`。此轮本地完成点为 `checkpoint-2026-12-03-after-single-json-local`，未发布 Release。

## 实现与验证

所有用户设置、状态及媒体索引统一进 `config.json`，按分区合并写入；保留旧 INI／JSON 的一次迁移、原字节归档、有效恢复副本和未知字段。便携路径为 EXE 旁 `data/config.json`，普通路径为 `%LOCALAPPDATA%/OffWorkCountdown/config.json`。

核心 65 项、适配迁移 12 项、媒体索引 17 项、共享状态 29 项通过。覆盖失败写入不改变原件、损坏恢复、4 线程／3 进程字段合并及中文／emoji 路径。修正 Windows ACP 路径拼接及 EXE 目录获取；中文带空格的便携目录搬迁和重启验证通过。

最终 `build.ps1 -Test -SkipLiveDll` 通过，日志 `lib/single-config-final-tests.log`。Windows 真实全局热键注册 28 项另行通过：自定义组合键切换释放旧注册、空值停用且不退回默认键。测试未发送真实键盘输入或启动截图、录像。

交付包 `dist/v2.2.0-single-json-local/OffWorkCountdown-v2.2.0-single-json-local-windows-x64.zip` 为 139.49 MiB。顶层只有一个主 EXE；测试输出改入 `lib/test-bin`，旧 82 个开发 EXE 已移入该目录归档。校验 ZIP 内主 EXE／DLL 与测试构建一致，导航素材齐全，图文说明的本地图片存在。

将完整包解压至中文带空格目录，种入旧设置，由真实主程序启动迁移，确认真实工作区 HWND、目录值和单一配置；停止隔离进程、整体搬迁文件夹，再次真实启动通过。使用包内 Python／OCR 模型识别中文和数字通过。未开始任何录屏、直播或共享动作；未操作用户媒体文件。启动验证日志为 `lib/delivery-startup-verification.log`。

包不包含 FFmpeg／ffprobe，也排除 OpenCV 未使用的视频 FFmpeg 插件；录屏使用 Windows 媒体组件。OCR／直播运行组件放在子目录，由主程序调用。

## 明确保留的验收限制

十页在 96／144／192 PPI 自动渲染、控件事件与配置回归已通过。完整人工鼠标点验及物理混合 DPI 多显示器仍未完成；桌面操作工具通道不可用。浏览器与原生滚动条宽度、文字抗锯齿及霓虹模糊仍有细微差异，不宣称像素零差。

代码回退命令见 `docs/V16-ROLLBACK.md`；不自动回滚用户配置或媒体数据。
