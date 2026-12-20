"""Exercise actual offscreen capture and raw frame boundaries, without an encoder."""
from pathlib import Path
import subprocess

renderer = Path(".raven/viko")
width, height = 1280, 720
size = width * height * 4
for prompt in ("正弦を説明して", "Explain derivative", "積分を可視化して", "history"):
    raw = subprocess.check_output([renderer, prompt, "5"])
    if len(raw) != 5 * size:
        raise SystemExit(f"Wrong byte count for {prompt}")
    first, last = raw[:size], raw[-size:]
    if first == last or first[3::4] != b"\xff" * (size // 4):
        raise SystemExit(f"Static or transparent frame for {prompt}")
    # The first frame has only the unfilled rail. All final frames reach its midpoint.
    pixel = 4 * (682 * width + 640)
    if first[pixel + 1] >= 120 or last[pixel + 1] <= 180:
        raise SystemExit(f"Bad progress coverage for {prompt}")
bad = subprocess.run([renderer, "unknown subject", "2"], capture_output=True)
if not bad.returncode or bad.stdout:
    raise SystemExit("Unknown prompt produced an animation")
print("Verified 20 captured frames and rejected an unknown prompt")
