# 统一配置为单个 JSON

用户要求所有软件设置集中到一个文件，选择 `config.json`，沿用 Free Pascal 原生 JSON 解析。

开发前已提交界面改造检查点 `a2eb1438d0c811deed81523b5b6800cb455b6938`，并推送标签 `checkpoint-2026-12-03-before-single-json-config`，未创建 Release。

## 范围与分工

- `ConfigStore`：统一路径、版本化根对象、分区读改写、原子替换、恢复副本、迁移与并发保护。
- `AppConfig`／`ToolsConfig`：改用分区 JSON 读写，保留现有默认值、校验、空文字、路径和快捷键语义。
- `V16Storage`：时钟、光标、共享、录像框及恢复日志都存入统一根对象。
- `RecordingLibrary`：生产媒体索引放入 `mediaLibrary` 数组分区；显式独立索引测试继续支持。
- 根任务：文档、便携包、完整回归与真实旧配置迁移验证。

## 保存与迁移要求

便携模式路径为 EXE 旁 `data/config.json`，普通模式为 `%LOCALAPPDATA%/OffWorkCountdown/config.json`。`portable.ini` 只作为原有便携模式标记，不承载设置值。

首次读取时合并旧 INI／JSON，保留空文字、中文路径、相对路径、快捷键、独立时钟 ID、媒体索引及未知分区。新文件成功写入且验证后，旧文件归档为恢复备份；之后只以统一文件为准。备份和临时写入不作为另一套活跃配置。

验证旧数据迁移、只迁移一次、故障回退、损坏恢复、未知分区保留、并发分区保存，以及便携目录整体搬迁。完成后再重建本地测试包。
