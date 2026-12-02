# 本地参考程序分析记录

日期：2026-12-02。工具：GNU objdump、pefile 2024.8.26、radare2 6.2.6。

## Snipaste 2.11.3 x64

- 文件 SHA-256：`29aac14eca91aa8fe3d44207212078599800509d3381123fd0def34d0b19b33a`。
- PE32+ / AMD64 原生程序，CLR Runtime Header 为空，并非可恢复 C# 项目的托管程序集。
- 直接导入 Qt6 Widgets / Gui / Core / Network / OpenGL 等模块。
- 可确认导入 `RegisterHotKey`、`UnregisterHotKey`、`BitBlt`、`GetDIBits` 和 `D3D11CreateDevice`。
- 对导入表交叉引用分析找到 `RegisterHotKey` 调用点 `0x1400463e7`，已生成该位置的局部伪代码；也导出了入口函数的伪代码。
- 上述信息证实存在系统热键与多条图像处理/采集相关依赖；不能仅凭导入表判断某次截图具体使用了哪条路径。

## Bandicam 8.2.0.2524

- 主程序 SHA-256：`c78d3ef576864151f2876b1c72a725eb6316e58f854a9668007a609bf4b183ff`。
- 主程序和采集 DLL 为原生 Windows 二进制；目录中有独立 32/64 位采集、图形注入和 Vulkan Layer 模块。
- 主程序包含 `.themida`、`.boot` 及约 7.96–7.98 位/字节的高熵区段，入口伪代码呈装载/解码循环特征。这是存在保护/打包层的证据，无法把入口伪代码称为核心业务源码。
- 对 `bdcap64.dll` 导入表可确认 GDI、WinMM、Direct3D 9、DXVA2 等依赖。
- 已导出主程序入口伪代码及相关 PE 报告；没有完成保护层后的核心业务反编译。

## 已保存的本地材料

原始输出位于项目 `lib/reference-analysis/`：两款主程序的 PE 与导入表、入口伪代码、Snipaste 热键交叉引用和局部伪代码、采集 DLL 的 PE 报告、哈希与区段熵摘要。该目录被 Git 忽略，不进入公开源码与发布包。

## 本项目采用的设计

独立编写 Lazarus 截图选区、拖拽截图窗口、明确点击后才识字的按钮、全局快捷键、持续红色录屏边框、暂停后分段合并，以及带随机观看令牌的区域直播。沿用项目配置与托盘入口，不引入 Qt，也不复用第三方反编译代码或图形资源。

PP-OCR 使用公开的 RapidOCR / PaddleOCR 模型；录屏调用独立 FFmpeg 进程；直播由 DLL 统一控制原生 lighttpd、FFmpeg 与 MediaMTX，通过 WebRTC 多端观看。详见 [实现计划](CAPTURE-PLAN.md) 和 [第三方组件说明](../THIRD_PARTY_NOTICES.md)。
