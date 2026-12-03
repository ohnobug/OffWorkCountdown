# V16 时钟渲染核对记录

本轮以用户交付 `reference/desktop-tools-v16.html` 最后生效的 CSS、`visual()`、`dial()`、`roundFace()` 为准，替换之前统一卡片式近似绘制。未迁移浏览器代码到正式运行时。

## 实现内容

- 36 款均有对应的原生布局。LED 是 Consolas 文本；工作日历为日期、倒计时、工作日数；双城/三城横排、四城 2×2；12 圆盘分别采用原稿调色、刻度、数字、指针长度与宽度。
- 普通款 library 面高 70px，配置预览 92px；圆盘 112/158px，盘面 SVG 对应直径 106/150px。普通数字 19/24px，世界钟 14/16px；翻页块、细字体、毫秒款各按 CSS 例外处理。
- 默认桌面尺寸 125×70 或 125×112。整个桌面 clockface 背景透明；翻页块、环内圆、实体圆盘保留原稿自己的不透明填充。透明线框款真实零 alpha。
- `wcLibrary` / `wcConfiguration` / `wcDesktop` 明确控制上下文；保留每实例缩放、位置、配置、主题、时区及全局透明度。
- 原生 Canvas 以 4 倍采样绘制并缩回，颜色/覆盖两通道生成预乘 BGRA，沿用共享 DirectComposition/Direct2D 提交。
- 原稿 Windows 彩色沙漏字形已内嵌为 7,202 字节 PNG；运行不依赖浏览器、外部图片或字体下载。
- `ClockZoneTime` 缓存 Windows 时区规则记录，每帧调用系统转换，未缓存 UTC 偏移；保留夏令时和毫秒。霓虹阴影缓存灰度结果，颜色/覆盖共用。

## 核验依据

固定时间为北京时间 2026-12-03 16:30:15；日程 09:30–19:00、12:30 开始休息 90 分钟、日薪 100、周一至周五，计时工具累计 83 秒。

`tools/render-clock-reference.ps1 -Context library` 和 `-Context configuration` 使用原稿自身函数在 Windows Edge 生成对照；测试只冻结日期、选择样式并排列，不替换原稿绘图。正式程序不调用 Edge。

实际检查了以下两组 36 款图：

- [原稿样式库](../lib/clock-design-parity/reference-library-36.png) / [原生样式库](../lib/clock-design-parity/native-library-36.png)
- [原稿配置预览](../lib/clock-design-parity/reference-configuration-36.png) / [原生配置预览](../lib/clock-design-parity/native-configuration-36.png)

`tests/clock_design_tests.lpr` 147 项通过：36 款默认尺寸、全部真实透明外部/可见内容/预乘约束，12 款背景填充色，11 时区冬夏与毫秒，城市数量，彩色沙漏及 100/150/200% 预览。

受影响现有回归通过：Composition 3、Widget 20、Alpha 9。Alpha 测试仍验证真实桌面父窗口、透明 DComp 表面、多次提交、黑色指针及全局透明度；旧“内圈”采样点在新版恰为十二点刻度，改到真正空白内圈。

本机 125px 离屏双通道绘制观察：普通款多为 3–6ms；世界钟从重复扫描时区的 75–297ms 降至热路径约 3–6ms；霓虹首次含阴影生成，缓存后回到同等级。调度防饥饿由主任务在 manager 修正。

## 明确差异与限制

这份记录不宣称浏览器与 GDI 像素完全相同。文字使用系统原生 GDI 抗锯齿，Edge 使用 DirectWrite/ClearType；细字边缘、字形底边与少量行位置仍有约 1px 差异。霓虹使用三次 box blur 近似 CSS Gaussian 阴影。圆盘低于一像素的刻度由 4 倍采样近似，边缘覆盖与 SVG 栅格器也有细微差异。

保留用户此前明确功能：可编辑文案与货币前缀、真实工作制和工资累计、原生计时器真实状态。倒计时的配置/桌面保留毫秒，样式库不加毫秒；原稿倒计时没有该后缀。默认收入文案映射“今日收入”，自定义文案原样显示，清空保持空白。工作日程跟随实例时区，原型的部分工作计算仍使用本机时区。

没有提交、推送或发布。对照图和日志放在忽略的 `lib/clock-design-parity`；以上脚本和测试可重新生成。
