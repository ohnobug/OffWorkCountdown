"""Build the small offline capture guides without extra build dependencies."""
import html
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]

def inline(text):
    text = html.escape(text)
    text = re.sub(r'!\[([^\]]*)\]\(([^)]+)\)', r'<img src="\2" alt="\1" loading="lazy">', text)
    text = re.sub(r'`([^`]+)`', r'<code>\1</code>', text)
    text = re.sub(r'\*\*([^*]+)\*\*', r'<strong>\1</strong>', text)
    return re.sub(r'\[([^\]]+)\]\(([^)]+)\)', r'<a href="\2">\1</a>', text)

def render(source):
    output, in_table = [], False
    for line in source.splitlines():
        if line.startswith('|'):
            if re.fullmatch(r'[| :\-]+', line):
                continue
            if not in_table:
                output.append('<table>')
                in_table = True
            output.append('<tr>' + ''.join('<td>' + inline(cell.strip()) + '</td>'
                                          for cell in line.strip('|').split('|')) + '</tr>')
            continue
        if in_table:
            output.append('</table>')
            in_table = False
        if not line.strip():
            continue
        match = re.match(r'^(#{1,4}) (.+)$', line)
        if match:
            level = len(match[1])
            output.append(f'<h{level}>{inline(match[2])}</h{level}>')
        else:
            output.append('<p>' + inline(line) + '</p>')
    if in_table:
        output.append('</table>')
    return '\n'.join(output)

style = '''body{max-width:900px;margin:36px auto;padding:0 24px;color:#172d35;background:#f8faf9;font:16px/1.8 system-ui,"Microsoft YaHei UI"}h1,h2{line-height:1.4}h2{margin-top:34px;border-bottom:1px solid #cddbd5;padding-bottom:8px}table{border-collapse:collapse;width:100%;background:white}td{border:1px solid #d5e0db;padding:10px}code{background:#e9efec;padding:2px 5px;border-radius:4px}a{color:#146857}'''
style += 'img{display:block;max-width:100%;height:auto;border:1px solid #d5e0db;border-radius:8px;margin:16px 0}'
for filename in ('截图录屏直播使用说明.md', 'CAPTURE.en.md'):
    path = ROOT / 'docs' / filename
    title = path.read_text(encoding='utf-8').splitlines()[0].lstrip('# ')
    document = '<!doctype html><html><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">'
    document += '<title>' + html.escape(title) + '</title><style>' + style + '</style><body>'
    document += render(path.read_text(encoding='utf-8')) + '</body></html>'
    path.with_suffix('.html').write_text(document, encoding='utf-8')

clock_path = ROOT / 'docs' / '使用说明.md'
clock_text = re.sub(r'设置 → (?:(?:下班倒计时设置|时钟) → )*工作与收入', '设置 → 时钟 → 工作与收入', clock_path.read_text(encoding='utf-8'))
clock_text = clock_text.replace('选择“调整位置”', '选择“调整下班倒计时位置”').replace('打开设置，点“调整位置”', '打开“设置 → 时钟 → 外观”，点“调整位置”')
if '## 9. 截图、录屏和浏览器直播' not in clock_text:
    clock_text += '\n\n## 9. 截图、录屏和浏览器直播\n\n请阅读 [截图、录屏和直播使用说明](截图录屏直播使用说明.md)。F1 截图后可拖动，点击“提取文本”才调用 PP-OCR；F2 框选录屏并保留红框；F3 框选后点击内部“开始推流”，再复制观看地址。\n'
clock_path.write_text(clock_text, encoding='utf-8')
clock_html_path = clock_path.with_suffix('.html')
clock_html = re.sub(r'设置 → (?:(?:下班倒计时设置|时钟) → )*工作与收入', '设置 → 时钟 → 工作与收入', clock_html_path.read_text(encoding='utf-8').replace('Windows 版使用说明 · 2.0.1', 'Windows 版使用说明 · 2.2.0'))
clock_html = clock_html.replace('选择“调整位置”', '选择“调整下班倒计时位置”').replace('打开设置，点“调整位置”', '打开“设置 → 时钟 → 外观”，点“调整位置”')
if '截图、提取文本、录屏和直播</h2>' not in clock_html:
    addition = '<h2>截图、提取文本、录屏和直播</h2><p>F1 框选后显示可拖动截图，点击“提取文本”才调用本机 PP-OCR。F2 框选录屏并保留红框，再按 F2 暂停或继续，点“停止并保存”生成 MP4。</p><p>F3 框选后点击选框内部“开始推流”，再复制观看地址，发给同一局域网设备，用浏览器打开。默认 10 人上限可调，已验证两个接收端同时播放。录屏和直播当前不采集声音。</p><p>详见 <a href="截图录屏直播使用说明.html">新工具完整操作说明</a>。</p>'
    clock_html = clock_html.replace('</body>', addition + '</body>')
clock_html_path.write_text(clock_html, encoding='utf-8')

reader = ROOT / 'web' / 'reader.js'
text = reader.read_text(encoding='utf-8')
if not text.startswith('/* MediaMTX'):
    license_text = (ROOT / 'web' / 'MediaMTX-LICENSE').read_text(encoding='utf-8')
    reader.write_text('/* MediaMTX reader.js, v1.22.0\n' + license_text + '\n*/\n' + text, encoding='utf-8')
print('Offline guides and browser receiver license prepared.')
