"""Decode the compile-time synthetic moving-origin MF recording; no screen capture."""
import json
import os
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "lib" / "webrtc-testdeps"))
import av

binary = Path(os.environ.get("RECORDING_ORIGIN_TEST_EXE", ROOT / "lib" / "recording-origin-fix" / "bin" / "recording_origin_tests.exe"))
result = subprocess.run([str(binary)], cwd=ROOT, capture_output=True, text=True, encoding="utf-8", timeout=30)
print(result.stdout, end="")
assert result.returncode == 0, result.stderr
manifest = json.loads(Path(next(line.removeprefix("MANIFEST ") for line in result.stdout.splitlines() if line.startswith("MANIFEST "))).read_text(encoding="utf-8"))
palette = [(120, 24, 96), (164, 144, 52), (80, 88, 8), (200, 20, 220), (20, 200, 220)]
observed = []
timestamps = []
with av.open(manifest["file"]) as container:
    stream = container.streams.video[0]
    assert (stream.width, stream.height) == (322, 182)
    for frame in container.decode(stream):
        rgb = frame.to_ndarray(format="rgb24")[30:100, 30:150].mean(axis=(0, 1))
        matches = [max(abs(float(rgb[i]) - color[i]) for i in range(3)) for color in palette]
        index = min(range(len(matches)), key=matches.__getitem__)
        assert matches[index] < 12, ("torn or unexpected capture coordinates", rgb.tolist())
        observed.append(index)
        timestamps.append(float(frame.pts * frame.time_base))
assert len(timestamps) >= 40
assert all(a < b for a, b in zip(timestamps, timestamps[1:])), timestamps
assert all(index in observed for index in (0, 1, 2)), observed
assert set(observed).intersection({3, 4}), observed
assert observed.index(0) < observed.index(1) < observed.index(2)
assert abs(manifest["duration"] - manifest["elapsed"]) < 200, manifest
print("PASS decoded H264 colors follow signed origin changes, pause/resume and coherent XY snapshots")
print("PASS one fixed-resolution MP4 has a strictly advancing timeline without pause-time accumulation")
