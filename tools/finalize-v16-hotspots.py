"""Align native hit points with the final roleSVG artwork (40px base scale).

The package's draft role hotspots belonged to different placeholder artwork.
For arrow-with-badge roles the actual arrow is now at the bottom right; resize
and precision roles use the center of the large symbol, and pen/link roles use
the nib/fingertip. Users can still override each role independently.
"""
from pathlib import Path
import json
import struct

root = Path(__file__).resolve().parents[1]
manifest = root / 'assets/cursors/manifest.json'
themes = json.loads(manifest.read_text(encoding='utf-8'))
hotspots = [(2, 2), (19, 19), (19, 19), (14, 14), (14, 14), (14, 14),
            (20, 20), (14, 14), (14, 14), (14, 14), (14, 14), (14, 14),
            (14, 14), (14, 6), (13, 5), (19, 19), (19, 19)]
for theme in themes:
    for role, hotspot in enumerate(hotspots):
        theme['roles'][role]['hotspot'] = list(hotspot)
        path = root / f'assets/cursors/{theme["id"]}/{role:02}.cur'
        data = bytearray(path.read_bytes())
        struct.pack_into('<HH', data, 10, *(round(v * 64 / 40) for v in hotspot))
        path.write_bytes(data)
manifest.write_text(json.dumps(themes, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
print('Aligned hotspots for all 25 themes × 17 final cursor states.')
