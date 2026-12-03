# V16 / V5 原生设计还原修正

设计源：`reference/desktop-tools-v16.html` 的最终层叠 CSS、运行后的 DOM 与交互；录像/直播框以 `reference/recording-frame-v5.html` 为准。主窗逻辑尺寸 720 × 540，不采用 WebView。

## 已确认的问题

- 主界面使用系统默认按钮、组合框和表格，未还原网页的卡片、图标、间距、选中及悬停状态。
- 光标与时钟页将分类按钮改成组合框；时钟预览的长宽比和配置区结构有偏差。
- 36 种时钟虽然有功能分支，但部分图形、字体、动画只是近似实现。
- 录制框工具条图标、菜单和绘制工具栏缺少逐状态核对。
- 原有功能测试不能作为设计还原验收。

## 文件分工与复用

- 主工作区：`settingsdialog.pas`、`v16pages.pas`、`recordinglistform.pas`，复用现有服务回调和数据保存。
- 时钟：`widgetrenderer.pas`、`alphawidgetraster.pas`，保留多实例、DComp、时区、计时及收入计算。
- 录制框：`regionpicker.pas`、`regionmenu.inc`、`recordoverlay.pas`、`captureicons.pas`，保留实际录屏、直播及绘制行为。
- 根任务：光标素材与动画核对、统一集成、截图对照和回归验证。

## 实施与验收

1. 浏览器实际打开原稿，逐页记录默认、选中、悬停、展开和弹出状态；原稿占位反馈改为原生实际功能。
2. 从原稿读取尺寸、字体、SVG 与颜色，以 LCL 输入控件及 Canvas 自绘实现；避免无依据改版。
3. 使用独立测试 EXE，保留用户当前程序与配置。检查 96 / 144 / 192 PPI；尺寸统一从 96 PPI 缩放。
4. 对照原稿与原生截图，核对 10 页和关键交互，功能测试另行运行。任何未完全一致的状态明确记录，不以测试数量代替视觉验收。

可恢复基线：`cfcc506`，标签 `checkpoint-2026-12-03-before-v16-design-parity` 已推送到 origin。此轮不创建 Release。
