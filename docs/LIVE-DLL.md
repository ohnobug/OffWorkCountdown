# 直播 DLL 与原生服务器

`native/DesktopLive.lpr` 编译为 `bin/DesktopLive.dll`。主程序只通过 C ABI 调用直播控制，不嵌入 Python HTTP 服务器。

| 导出 | 调用约定与用途 |
| --- | --- |
| `int32 Live_Start(const wchar_t* configJson)` | stdcall；UTF-16 JSON 配置，成功返回 1 |
| `void Live_Stop()` | 停止并清理本次会话的后台组件 |
| `int32 Live_Poll()` | 0 已停止，1 启动中，2 直播中，-1 错误 |
| `uint32 Live_GetInfo(wchar_t* buffer, uint32 capacity)` | 返回需要的 UTF-16 字符容量（含结尾空字符）；可先传空指针查询长度 |

配置包含 root、session、left、top、width、height、fps、quality、port 和 maxViewers。状态 JSON 包含实际观看地址列表、观看人数、人数上限、实际端口和错误信息。字符串内存始终由调用方持有，DLL 不把需要外部释放的对象传给主程序。

DLL 在同一个 Windows Job Object 内启动 lighttpd 和 SRS。画面由 DLL 内的 Windows Media Foundation H.264 线程编码，再通过项目原生 RTMP 客户端发布给仅监听回环地址的 SRS。没有 FFmpeg 发布进程，也不需要 Python、WSL 或 Docker。停止时清理编码线程、会话 HTTP 桥和子进程，观看地址随之失效。

浏览器通过 lighttpd 的观看页与 WHEP 代理接收 WebRTC 视频。发布密钥和随机观看路径分开生成。原生回环 HTTP 桥验证 SRS hooks、按会话计数观众，并代理 WHEP 协商与释放；SRS 控制 API 不直接暴露给局域网。具体规则与验收以 `tests/native_webrtc_smoke.py` 为准。

lighttpd 只允许本会话的观看页、reader.js 和 WHEP 路径；其他静态文件路径默认拒绝。测试包含反斜杠遍历、编码遍历及 NTFS 数据流路径。HTTP 端口被占用时自动选择空闲端口。未自动修改防火墙规则。

## 构建

`build.ps1` 使用 D:\lazarus 的 FPC 编译控制 DLL 与主程序。直播组件可从已发布的校验包安装；自行编译原生 lighttpd 可运行 `tools/build-lighttpd.ps1`，需要 CMake 和 VS 2022 C++ Build Tools。

lighttpd 固定源提交 `2ddc51389a139d2b08daf310596c951c1d53dc8d`，原生 Win64、静态 CRT，只注册所需的四个模块。构建脚本为上游 CMake 静态构建补生成 plugin-static.h，并预先构建 Lemon 解析器生成器。SRS 使用官方 Windows 原生 `v8.0-d3` / 8.0.74（开发版），其 ZIP、EXE 和许可证校验值记录于 `tools/live-runtime.json`。浏览器接收端为项目自有的无依赖 WHEP 代码。

## 验证命令

原有测试：`build.ps1 -Test`。

附加测试：`tests/nativertmp_tests.lpr` 检查真实 RTMP 字节流与中断；`tests/srs_host_security.py` 检查真实 SRS 生命周期与访问边界；`tests/native_webrtc_smoke.py` 默认使用真实 Chrome 和 Playwright，验证两个并发浏览器实际解码动态 H.264、第三人限额、关闭后重新加入、路径白名单和后台进程退出。测试日志中的 `aiortc` 模式是可选协议互通诊断，不能代替浏览器画面验收。

定义 `OWC_SYNTHETIC_CAPTURE` 可编译独立测试 DLL，使用动态 NV12 图案替代桌面捕获；正式 DLL 不定义该宏。测试入口会先检查 `captureSource`，拒绝启动正式桌面捕获 DLL。测试 DLL、Python/Node 测试工具、Playwright 与原始测试产物不进入便携包。

```powershell
# 在已装好测试依赖的源码工作区运行，不操作用户桌面：
$env:OWC_TEST_DLL = (Resolve-Path 'lib/srs-migration/synthetic/DesktopLive.dll').Path
.\runtime\python\python.exe tests/srs_host_security.py
.\runtime\python\python.exe tests/native_webrtc_smoke.py
node tests/whep_reader_tests.cjs
```
