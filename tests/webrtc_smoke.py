"""Compatibility entry point for the synthetic native SRS/WHEP smoke test."""
import runpy
from pathlib import Path

if __name__ == "__main__":
    runpy.run_path(str(Path(__file__).with_name("native_webrtc_smoke.py")), run_name="__main__")
