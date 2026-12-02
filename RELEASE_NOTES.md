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
