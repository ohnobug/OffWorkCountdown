# 2026-12-02 本地测试版回退记录

用户要求先测试、不发布。没有创建 v2.2.0 Release 或版本标签。

- 修改前基线：`355d86562fce8c88c3465509c5d3f21d63b8b1b4`。
- 已推送基线标签：`checkpoint-2026-12-02-before-region-frame-library`。
- 本轮功能提交：`7a280c52e2b5a2939c6bc9ed63a52e40362dc5df`，仅包含本项目的区域框、截图亮度/复制、素材列表、设置、工具图标及对应文档和检查。

只撤销这一轮功能代码：

```powershell
git revert --no-edit 7a280c52e2b5a2939c6bc9ed63a52e40362dc5df
```

该命令不撤销之前的桌面倒计时、MIT/macOS 工作，不删除用户图片、录像，也不回滚 `%LOCALAPPDATA%\OffWorkCountdown` 的设置或素材索引。新版索引保存在 `config.json` 的 `mediaLibrary` 分区（旧版为 `media-library.json`），原文件仍在用户配置的图片和视频目录。

当前 GitHub 已发布版本仍为 [v2.1.1](https://github.com/ohnobug/OffWorkCountdown/releases/tag/v2.1.1)，此前记录的 Windows ZIP SHA-256 为 `8d0022aa02cd253ac93b04c3d1db3fab7da86abf1d069d898cca7c0c61a23f5c`。需要恢复运行版本时，退出测试程序后使用该已发布 ZIP，保留用户设置与媒体文件。

本轮检查覆盖原有时钟、收入、浮窗边缘、热键配置、DirectComposition、截图源亮度与导出、标注、双击复制、中空区域与八向调整、素材记录持久化、集中快捷键双向同步、设置分类与原生窗口尺寸。REA 成功取得 Bandicam 保护层入口伪代码，未恢复核心业务源码。

当前旧测试进程可能仍在运行；新程序输出为 `bin/OffWorkCountdown-test.exe`。测试新界面前先从托盘退出旧程序，再运行这个文件。完整本地 ZIP 中的主程序名称仍为 `OffWorkCountdown.exe`。
