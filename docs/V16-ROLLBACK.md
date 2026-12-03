# V16 本地版本检查点与回退

开发前基线：`cc8df2a`。标签 `checkpoint-2026-12-03-before-v16-native` 已推送，创建后才开始本轮大改。

本轮源码、素材、测试与说明为独立功能提交；完成后用本地标签 `checkpoint-2026-12-03-after-v16-native-local` 精确标记。该检查点不代表发布，未创建 GitHub Release。

只撤销本轮 V16 代码和附带素材：

```powershell
git revert --no-edit checkpoint-2026-12-03-after-v16-native-local
```

此命令不会回退其他任务的提交，不删除用户截图、录像、共享接收文件、便携 `data` 或 AppData 配置。更换运行程序前先从托盘退出，再使用已验证的旧版或从基线重新构建；保留用户数据目录。

本轮没有线上发布变更，原有发布版本未被替换。便携测试包、校验值和测试日志位于本项目忽略目录 `dist/v2.2.0-v16-local/`、`lib/`。
