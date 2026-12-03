# 本地参考程序分析记录

日期：2026-12-02。工具：GNU objdump、pefile 2024.8.26、radare2 6.2.6，以及 [REA](https://github.com/morluto/rea) 7.0.0 / Ghidra 12.2 / JDK 25.0.5.1。

## Snipaste 2.11.3 x64

- 文件 SHA-256：`29aac14eca91aa8fe3d44207212078599800509d3381123fd0def34d0b19b33a`。
- PE32+ / AMD64 原生程序，CLR Runtime Header 为空，并非可恢复 C# 项目的托管程序集。
- 直接导入 Qt6 Widgets / Gui / Core / Network / OpenGL 等模块。
- 可确认导入 `RegisterHotKey`、`UnregisterHotKey`、`BitBlt`、`GetDIBits` 和 `D3D11CreateDevice`。
- 对导入表交叉引用分析找到 `RegisterHotKey` 调用点 `0x1400463e7`，已生成该位置的局部伪代码；也导出了入口函数的伪代码。
- 上述信息证实存在系统热键与多条图像处理/采集相关依赖；不能仅凭导入表判断某次截图具体使用了哪条路径。

### REA / Ghidra 实际结果

- 以项目内便携 Node 24.23.0 启动 REA 本地 CLI；Ghidra 环境检查通过，完成目标的默认静态分析。没有修改全局 PATH 或 Codex 的 MCP 配置。
- 对 `ram:0x1400463e7` 请求反编译，Ghidra 定位到包含它的函数 `FUN_1400462b0`，已返回可读的 C 风格伪代码。可见 `GlobalAddAtomW` 创建热键标识、条件增加 `0x4000` 修饰标志，再调用 `RegisterHotKey`。`0x4000` 对应 `MOD_NOREPEAT`；条件分支的完整业务语义尚未验证。
- 原始字节中的 Qt 元数据包含 `MagnifyPaintItem`、`ColorPicker`、`MosaicPaintItem`、`EraserPaintItem`、`shadowToggled`、`setShadowWidth`、`setShadowColor`、`undoClicked` 和 `redoClicked` 等名称。这是相关对象或信号存在的证据，不能据此推断完整绘图算法、事件顺序或产品所有功能。
- REA 输出注明：没有加载匹配的 PDB，部分原名和类型缺失；Ghidra 12.2 在某些 x86-64 优化 switch 形态上存在恢复限制；Windows 后端仍属实验支持。伪代码不能视作原始工程。
- 结果保存在本地 `lib/reference-analysis/rea-snipaste-analysis.json`、`rea-hotkey-decompile.json`，保留目标哈希和证据标识。未把参考程序、伪代码或其图形素材放入公开仓库与软件包。

## Bandicam 8.2.0.2524

- 主程序 SHA-256：`c78d3ef576864151f2876b1c72a725eb6316e58f854a9668007a609bf4b183ff`。
- 主程序和采集 DLL 为原生 Windows 二进制；目录中有独立 32/64 位采集、图形注入和 Vulkan Layer 模块。
- 主程序包含 `.themida`、`.boot` 及约 7.96–7.98 位/字节的高熵区段，入口伪代码呈装载/解码循环特征。这是存在保护/打包层的证据，无法把入口伪代码称为核心业务源码。
- 对 `bdcap64.dll` 导入表可确认 GDI、WinMM、Direct3D 9、DXVA2 等依赖。
- 已导出主程序入口伪代码及相关 PE 报告；没有完成保护层后的核心业务反编译。

### REA 复核

- 按用户要求，通过 REA 7.0.0 / Ghidra 12.2 对 `bdcam.exe` 进行分析。默认分析和入口反编译各在 300 秒导入分析期限内超时；这两次不算分析成功，错误记录保存在本地。
- 改用 900 秒期限，并明确关闭 `Decompiler Switch Analysis`、`Decompiler Parameter ID` 和 `Function ID` 三项自动分析后，对 `ram:0x140e63058` 成功取得 `entry` 的 6,887 字符 C 风格伪代码，证据 ID 为 `ev_26f342f4822e71d96996e31e8241198fca1cd9d6d279fcd21e4a70f4503f88dd`。
- 结果包含按字节移动、进位/位操作和反复解码的入口逻辑，符合已有保护层证据；它不能证明区域框、录像列表或编码器核心的具体实现。关闭分析项也会降低分析覆盖度，未声称恢复 Bandicam 完整源码。
- 成功结果保存在 `lib/reference-analysis/rea-bandicam-entry-bounded.json`，不进入公开仓库或软件包。本项目依据用户要求，独立实现中空可拖拽/缩放区域框、录屏/直播准备阶段，以及截图/录像列表。

## 已保存的本地材料

原始输出位于项目 `lib/reference-analysis/`：两款主程序的 PE 与导入表、入口伪代码、Snipaste 热键交叉引用和局部伪代码、采集 DLL 的 PE 报告、哈希与区段熵摘要。该目录被 Git 忽略，不进入公开源码与发布包。

## 本项目采用的设计

独立编写 Lazarus 截图选区、拖拽截图窗口、明确点击后才识字的按钮、全局快捷键、持续红色录屏边框、暂停后分段合并，以及带随机观看令牌的区域直播。沿用项目配置与托盘入口，不引入 Qt，也不复用第三方反编译代码或图形资源。

截图编辑使用项目原生 `ImageEditor` 位图操作与撤销记录；`ImageShadow` 通过独立、可穿透的分层窗口绘制渐变边缘，源图位置与像素不增加留白。右键菜单管理显示与编辑命令，Alt 放大镜从框选前冻结的桌面像素中采样，颜色文字可用 C 复制、Shift 切换格式。这些实现依照用户提供的行为要求编写。

PP-OCR 使用公开的 RapidOCR / PaddleOCR 模型；录屏使用 Windows Media Foundation 编码；直播由 DLL 统一控制原生 lighttpd 与 SRS，使用原生 RTMP 发布和 WebRTC 多端观看。详见 [实现计划](CAPTURE-PLAN.md) 和 [第三方组件说明](../THIRD_PARTY_NOTICES.md)。
