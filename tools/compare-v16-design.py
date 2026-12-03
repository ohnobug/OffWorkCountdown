"""Build a local visual review artifact; this is not a pixel-parity pass/fail test."""
from pathlib import Path
from PIL import Image, ImageChops, ImageEnhance
import json
import shutil

root = Path(__file__).resolve().parents[1]
reference = root / 'lib/design-parity/reference'
native = root / 'lib/tests/v16'
output = root / 'lib/design-parity/comparison'
output.mkdir(parents=True, exist_ok=True)
names = ['录像列表', '截屏列表', '截屏设置', '录屏设置', '桌面直播', '文件共享',
         '鼠标样式', '桌面时钟', '快捷键', '帮助与关于']
metrics = []
for page, name in enumerate(names):
    ref = Image.open(reference / f'page-{page}-720.png').convert('RGB')
    actual = Image.open(native / f'page-{page}-96.png').convert('RGB')
    if actual.size != ref.size:
        raise ValueError(f'{name}: unequal screenshot sizes {actual.size}, {ref.size}')
    shutil.copyfile(reference / f'page-{page}-720.png', output / f'ref-{page}.png')
    shutil.copyfile(native / f'page-{page}-96.png', output / f'native-{page}.png')
    difference = ImageChops.difference(ref, actual)
    ImageEnhance.Contrast(difference).enhance(3).save(output / f'diff-{page}.png')
    pixels = list(difference.getdata())
    metrics.append({'page': name, 'exactDifferentPixels': sum(max(p) > 0 for p in pixels),
                    'differenceOver16': sum(max(p) > 16 for p in pixels),
                    'totalPixels': ref.width * ref.height})
(output / 'raw-difference.json').write_text(json.dumps(metrics, ensure_ascii=False, indent=2), encoding='utf-8')
options = ''.join(f'<option value="{i}">{name}</option>' for i, name in enumerate(names))
(output / 'index.html').write_text('''<!doctype html><html lang="zh-CN"><meta charset="utf-8">
<title>V16 原稿与原生实现对照</title><style>
body{margin:24px;background:#edf1f7;color:#202b3b;font:14px "Segoe UI","Microsoft YaHei",sans-serif}
header{display:flex;gap:18px;align-items:center;margin-bottom:18px}h1{font-size:20px;margin:0}
select{padding:6px}main{display:flex;gap:16px;flex-wrap:wrap}.pane{width:720px}
.image{position:relative;width:720px;height:540px;background:white;box-shadow:0 4px 20px #26374b22}
img{width:720px;height:540px;position:absolute;inset:0}.label{margin:0 0 6px;font-weight:600}
p{max-width:1200px;line-height:1.7}input{vertical-align:middle;width:240px}
</style><header><h1>V16 设计还原对照</h1><select id="page">''' + options + '''</select>
<label>叠加原生 <input id="opacity" type="range" min="0" max="100" value="50"></label></header>
<main><section class="pane"><p class="label">原稿（Windows Edge 实际渲染）</p><div class="image"><img id="ref"></div></section>
<section class="pane"><p class="label">原生（实际 LCL 控件绘制）</p><div class="image"><img id="native"></div></section>
<section class="pane"><p class="label">原稿与原生叠加：拖动顶部滑块</p><div class="image"><img id="under"><img id="over"></div></section>
<section class="pane"><p class="label">原始像素差异（对比度 ×3）</p><div class="image"><img id="diff"></div></section></main>
<p>此报告用于发现偏差，不能独立证明验收通过。原稿中的示例文件、模拟服务状态与原生真实数据可能不同；时钟时间、系统字体抗锯齿、焦点等也会产生差异。每页几何位置另有原稿与原生 JSON 清单，操作体验需单独验证。</p>
<script>const page=document.querySelector('#page'),slider=document.querySelector('#opacity');
function update(){const i=page.value;ref.src=under.src='ref-'+i+'.png';native.src=over.src='native-'+i+'.png';diff.src='diff-'+i+'.png';over.style.opacity=slider.value/100}
page.onchange=slider.oninput=update;update();</script></html>''', encoding='utf-8')
print(f'Wrote comparison report: {output / "index.html"}')
