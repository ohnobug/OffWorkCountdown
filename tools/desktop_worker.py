"""On-demand, local PP-OCR text extraction. Network streaming lives in DesktopLive.dll."""
from __future__ import annotations
import argparse
import json
import os
from pathlib import Path


def write_json(path, value):
    target = Path(path)
    temporary = target.with_suffix(target.suffix + '.tmp')
    temporary.write_text(json.dumps(value, ensure_ascii=False), encoding='utf-8')
    os.replace(temporary, target)


def recognize(args):
    from rapidocr_onnxruntime import RapidOCR
    result, elapsed = RapidOCR()(str(Path(args.image)))
    lines = [] if not result else [str(item[1]) for item in result]
    write_json(args.result, {'ok': True, 'engine': 'PP-OCRv4 / ONNX Runtime',
                            'text': '\n'.join(lines), 'lines': lines})


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('mode', choices=['ocr'])
    parser.add_argument('--image', required=True)
    parser.add_argument('--result', required=True)
    args = parser.parse_args()
    try:
        recognize(args)
    except Exception as exc:
        write_json(args.result, {'ok': False, 'error': str(exc)})
        raise SystemExit(1)


if __name__ == '__main__':
    main()