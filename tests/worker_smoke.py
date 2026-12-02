"""Real offline OCR smoke checks; no production config changes."""
import http.client
import json
from pathlib import Path
import secrets
import socket
import subprocess
import sys
import time
import urllib.error
import urllib.request
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
WORK = ROOT / 'lib' / 'tests' / 'worker-smoke'
WORK.mkdir(parents=True, exist_ok=True)
WORKER = ROOT / 'tools' / 'desktop_worker.py'
image = Image.new('RGB', (720, 190), 'white')
draw = ImageDraw.Draw(image)
font = ImageFont.truetype('C:/Windows/Fonts/msyh.ttc', 38)
draw.text((25, 20), '截图提取文本', font=font, fill='black')
draw.text((25, 92), 'Hello 2026 12345', font=font, fill='black')
image.save(WORK / 'ocr-sample.png')
result = WORK / 'ocr-result.json'
subprocess.run([sys.executable, '-I', '-s', str(WORKER), 'ocr', '--image',
                str(WORK / 'ocr-sample.png'), '--result', str(result)], check=True, timeout=90)
data = json.loads(result.read_text(encoding='utf-8'))
assert data['ok'] and '截图' in data['text'] and '2026' in data['text'], data
print('PASS: PP-OCR recognized Chinese text and numbers offline', flush=True)

