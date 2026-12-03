# V16 本地版本检查点与回退

## 单文件配置改造

基线为 `a2eb1438`，已推送标签 `checkpoint-2026-12-03-before-single-json-config`。本地完成点由 `checkpoint-2026-12-03-after-single-json-local` 标记：

```powershell
git revert --no-edit checkpoint-2026-12-03-after-single-json-local
```

该命令只回退本次代码和说明，不删除 `config.json`、图片、录像或共享接收文件。旧版不读取统一格式；迁移前原件保留在配置目录的 `legacy-config-*` 备份中。需要恢复旧配置时由用户明确决定，不自动覆盖新版本保存的数据。

## 本次设计还原修正

大改前基线为 `cfcc506`，标签 `checkpoint-2026-12-03-before-v16-design-parity` 已推送。完成后的独立本地提交由 `checkpoint-2026-12-03-after-v16-parity-local` 标记，不创建 Release。

只撤销本次界面、素材及交互修正：

```powershell
git revert --no-edit checkpoint-2026-12-03-after-v16-parity-local
```

回退前退出程序。用户截图、录像、共享接收文件及配置不在回退范围内。光标素材的热点已重新校正；退回旧素材后，如点击触点不匹配，可在旧版光标页重新选择主题并保存。

## 前一次原生功能迁移

开发前基线：`cc8df2a`。标签 `checkpoint-2026-12-03-before-v16-native` 已推送，创建后才开始本轮大改。

本轮源码、素材、测试与说明为独立功能提交；完成后用本地标签 `checkpoint-2026-12-03-after-v16-native-local` 精确标记。该检查点不代表发布，未创建 GitHub Release。

只撤销本轮 V16 代码和附带素材：

```powershell
git revert --no-edit checkpoint-2026-12-03-after-v16-native-local
```

此命令不会回退其他任务的提交，不删除用户截图、录像、共享接收文件、便携 `data` 或 AppData 配置。更换运行程序前先从托盘退出，再使用已验证的旧版或从基线重新构建；保留用户数据目录。

本轮没有线上发布变更，原有发布版本未被替换。便携测试包、校验值和测试日志位于本项目忽略目录 `dist/v2.2.0-v16-local/`、`lib/`。
