# v2.1.0 发布与恢复记录

日期：2026-12-02，Asia/Shanghai。

- 发布前线上 Windows 版本：`v2.0.1`，保留其已有 Release 和附件。
- macOS 适配前检查点：`checkpoint-2026-12-02-before-macos`，提交 `8cd679462de2cb7ae6b36649905f3ad27e67a0c4`，已推送远端。
- macOS 已验证源码：`20c7675fbb5f3bf926d48e4ec63aeb07211c65e1`；[原生双架构构建与测试](https://github.com/ohnobug/OffWorkCountdown/actions/runs/46864299879) 两个作业成功。
- 便携包使用该原生构建的 `.app`，仅更新 `.app` 外的说明文件；打包验证保留应用内容、执行权限和签名数据。
- Windows 从发布标签的干净源码归档构建，不包含共享目录中的未提交内容。
- 最终标签：`v2.1.0`。各附件的 SHA-256 随 Release 发布。

## 优先使用已验证版本恢复

从托盘退出，下载 `v2.0.1` Release 的 EXE 替换。保留 `%LOCALAPPDATA%\OffWorkCountdown\settings.ini`；Mac 偏好设置也无需删除。不回滚用户配置或其他项目。

## 仅撤销本次 macOS 与公开文档改动

先保存后续未提交改动并检查冲突，再执行下列独立提交的反向撤销；Windows 2.0.1 的收入、布局和浮动面板提交保留：

```powershell
git revert --no-edit a5a9f8d78944e0a8d73fac79056fe516100d87e2 ef7b2bb 20c7675fbb5f3bf926d48e4ec63aeb07211c65e1 a69f4b037f58bd91fad4fcd90fe5018008f72269 d9039ca3d852c9e43c8bcb1926d490dbfec8d0cd 6c85fd7c27dff99dae5e3c99fc1fdc6933ac656d
```

后续已发布内容不应通过重置整个仓库恢复；如产生冲突，按上述文件范围逐项处理。不要使用 `reset --hard` 清理共享工作区。
