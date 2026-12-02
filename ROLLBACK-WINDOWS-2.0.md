# Windows 2.0 本地发布与回退记录

日期：2026-12-02（Asia/Shanghai）。

## 检查点与改动范围

- 改版前检查点：`1eba409`。
- 标签：`checkpoint-2026-12-02-before-layouts`。
- 用户明确同意本次仅使用本地检查点；未配置远端，未推送。
- Windows 改版提交：`6c2b798b087df821b6920c5cebb7f577023a5973`。
- 此提交只包含 Windows 功能、产品规则、对应测试、使用手册和 Windows 打包脚本，不包含其他任务的 macOS 工程、README 或旧版打包工作。

## 精确回退

在确认当前未提交改动已妥善保留后执行：

```powershell
git -C D:\ltools\OffWorkCountdown revert 6c2b798b087df821b6920c5cebb7f577023a5973
```

该命令只撤销本次 Windows 改版，不回退其他任务的提交。退出正在运行的 EXE 后，可运行项目的 `build.ps1` 重新生成回退后的程序。

用户设置保存在 `%LOCALAPPDATA%\OffWorkCountdown\settings.ini`，不属于 Git 仓库；上述代码回退不会删除配置和收入设置，不执行数据回滚。

## 本地发布物

- 版本：2.0.0，Windows x64。
- ZIP：`dist\v2.0.0\OffWorkCountdown-2.0.0-windows-x64.zip`。
- 包含 EXE、带三种布局配图的离线 HTML 使用说明、快速开始及 SHA256SUMS。
- 本任务仅生成本地发布包，没有上传或发布线上版本，也没有修改线上服务。
- 验证：39 项时间/配置检查、22 项工作与收入检查、3 次真实合成生命周期检查、17 项运行中桌面检查通过。
- 交互截图自动化被用户按 Esc 停止；手册使用程序自身导出的三种实际布局图，不包含伪造的设置窗口截图。

EXE SHA-256: `021f06a2975e146ffc4293c767940f978bea77dd35689297357c07b0f23723f5`

ZIP SHA-256: `324d066da72caf250003ab93ae91b8cd7e552419b2ad88fe7126bb611e687a6a`
