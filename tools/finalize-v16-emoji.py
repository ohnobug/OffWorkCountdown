"""Development-only COLR emoji pass after generate-v16-cursors.cjs.

resvg's outline fallback for U+1F3C0 is the older basketball/hoop symbol.
The Windows browser uses Segoe UI Emoji's color basketball, so preserve that
same system font's COLR layers in the generated PNG and native ANI layer.
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import json
import struct

root = Path(__file__).resolve().parents[1]
directory = root / 'assets/cursors/24'
scale = 4
symbol = Image.new('RGBA', (64 * scale, 64 * scale))
font = ImageFont.truetype('C:/Windows/Fonts/seguiemj.ttf', 34 * scale)
ImageDraw.Draw(symbol).text((22 * scale, 34 * scale), '\U0001f3c0', font=font,
                           anchor='ms', embedded_color=True)
symbol = symbol.resize((64, 64), Image.Resampling.LANCZOS)
symbol.save(directory / '03-symbol.png')
base = Image.open(directory / 'role-base.png').convert('RGBA')
base.alpha_composite(symbol)
base.save(directory / '03.png')
theme = next(t for t in json.loads((root / 'assets/cursors/manifest.json').read_text(encoding='utf-8')) if t['id'] == 24)
hotspot = [round(v * 64 / 40) for v in theme['roles'][3]['hotspot']]
data = (directory / '03.png').read_bytes()
(directory / '03.cur').write_bytes(struct.pack('<HHHBBBBHHII', 0, 2, 1, 64, 64, 0, 0,
                                               *hotspot, len(data), 22) + data)
print('Preserved the Windows color basketball glyph for Aikun waiting state.')
