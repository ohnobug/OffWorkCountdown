# Windows 2.0.1 本地发布与回退记录

日期：2026-12-02（Asia/Shanghai）。

- 调整前版本：`d670b6c`，标签 `checkpoint-2026-12-02-before-adjust-popup`。
- 本次提交：`d06d005b83c4cceae2903c5275fc15ee1e48bafa`。
- 范围：Windows 调整模式的独立浮动面板、标题和空白处拖拽、屏幕边缘避让，以及对应测试、说明和打包版本。
- 沿用用户已授权的本地检查点方式，未配置远端，未推送。

## 精确回退

保留当前未提交内容后执行：

```powershell
git -C D:\ltools\OffWorkCountdown revert d06d005b83c4cceae2903c5275fc15ee1e48bafa
```

退出运行中的 EXE 后，执行 `build.ps1` 重建。此操作只撤销本次面板改动，保留其他任务提交和 `%LOCALAPPDATA%\OffWorkCountdown\settings.ini`，不执行数据回滚。

## 本地发布物与验证

- 版本：2.0.1，Windows x64。
- ZIP：`dist\v2.0.1\OffWorkCountdown-2.0.1-windows-x64.zip`。
- 旧版 2.0.0 发布包仍保留；没有上传、修改线上服务或线上版本。
- 编译、39 项时间/配置检查、22 项工作与收入检查、66 项弹出面板边界检查、3 次合成生命周期检查、17 项运行中桌面检查通过。
- 用户按 Esc 停止了界面自动化；新增面板拖拽未再做实际鼠标操作验证。
- EXE SHA-256：`0cc9ac4a15952f72e05324bceda874d99bc7f4cb699820d0d1253313a158c2af`。
- ZIP SHA-256：`26a03dedb7a840c2d12957b25fa086b620661c08002c33958b63bc2ec271fd30`。

## GitHub 发布补记

2026-12-02，用户要求推送后，已同步 `origin/main`，推送调整面板检查点和 `v2.0.1` 标签，并公开发布 [Windows 2.0.1](https://github.com/ohnobug/OffWorkCountdown/releases/tag/v2.0.1)。以上“未推送、未上传”的描述记录的是本地打包时的状态。

- 发布前 GitHub Releases 列表为空，没有覆盖已有发布或附件；旧本地 2.0.0 包仍保留。
- 发布标签提交：`d9039ca3d852c9e43c8bcb1926d490dbfec8d0cd`；相对已验证 Windows 源码提交 `1850910c448b7c1c5b0de74b8fcab86c137cecc7`，只多出 macOS 文件修复，Windows 源码相同。
- 附件：Windows ZIP、EXE、带配图的离线 HTML 说明和 `SHA256SUMS.txt`。
- 已通过匿名公开地址回下载 ZIP，SHA-256 与本地包一致；GitHub 返回的四个附件摘要也与本地文件一致。
- 发布前版本记录、完整发布响应保存在本地 `dist\v2.0.1\pre-publish-record.json` 和 `published-record.json`，不包含登录凭据。
- 需要恢复程序时，可复用保留的已验证 2.0.0 本地包；代码回退继续使用上面的单提交 `git revert` 命令。用户配置与收入设置仍保留。
