# 直播 DLL 与原生服务器

`native/DesktopLive.lpr` 编译为 `bin/DesktopLive.dll`。主程序只通过 C ABI 调用直播控制，不嵌入 Python HTTP 服务器。

| 导出 | 调用约定与用途 |
| --- | --- |
| `int32 Live_Start(const wchar_t* configJson)` | stdcall；UTF-16 JSON 配置，成功返回 1 |
| `void Live_Stop()` | 停止并清理本次会话的后台组件 |
| `int32 Live_Poll()` | 0 已停止，1 启动中，2 直播中，-1 错误 |
| `uint32 Live_GetInfo(wchar_t* buffer, uint32 capacity)` | 返回需要的 UTF-16 字符容量（含结尾空字符）；可先传空指针查询长度 |

配置包含 root、session、left、top、width、height、fps、quality、port 和 maxViewers。状态 JSON 包含实际观看地址列表、观看人数、人数上限、实际端口和错误信息。字符串内存始终由调用方持有，DLL 不把需要外部释放的对象传给主程序。

DLL 在同一个 Windows Job Object 内启动 lighttpd、MediaMTX 和一个 FFmpeg 发布进程；进程退出时关闭 Job 会清理会话组件。停止后观看地址失效。FFmpeg 向仅监听回环地址的 RTSP 服务发布，浏览器通过 lighttpd 的观看页与 WHEP 代理接收 WebRTC 视频。发布密码和随机观看路径分开生成。

lighttpd 只允许本会话的观看页、reader.js 和 WHEP 路径；其他静态文件路径默认拒绝。测试包含反斜杠遍历、编码遍历及 NTFS 数据流路径。HTTP 端口被占用时自动选择空闲端口。未自动修改防火墙规则。

## 构建

`build.ps1` 使用 D:\lazarus 的 FPC 编译控制 DLL 与主程序。直播组件可从已发布的校验包安装；自行编译原生 lighttpd 可运行 `tools/build-lighttpd.ps1`，需要 CMake 和 VS 2022 C++ Build Tools。

lighttpd 固定源提交 `2ddc51389a139d2b08daf310596c951c1d53dc8d`，原生 Win64、静态 CRT，只注册所需的四个模块。构建脚本为上游 CMake 静态构建补生成 plugin-static.h，并预先构建 Lemon 解析器生成器。MediaMTX 使用 v1.22.0，其 MIT 许可保留在运行时和浏览器接收代码中。

## 验证命令

原有测试：`build.ps1 -Test`。

附加测试：编译运行 `tests/selector_tests.lpr`、`capture_smoke.lpr`、`live_client_smoke.lpr`。`tests/worker_smoke.py` 验证离线中英文识字。`tests/webrtc_smoke.py` 使用安装到 lib/webrtc-testdeps 的 aiortc，验证两个并发接收端实际解码 H264、人数限制、路径白名单和后台进程退出。测试依赖及原始测试产物不进入发布包。
