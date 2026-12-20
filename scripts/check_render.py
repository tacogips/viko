"""Exercise actual offscreen capture and raw frame boundaries, without an encoder."""
from pathlib import Path
import subprocess
import math

renderer = Path(".raven/viko")
subprocess.run([renderer, "ownership-check", "2"], check=True)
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
raw = subprocess.check_output([renderer, "shear", "17"])
if len(raw) != 17 * size:
    raise SystemExit("Wrong byte count for shear")
shear_frames = [raw[i * size:(i + 1) * size] for i in range(17)]
frames = [shear_frames[i] for i in (5, 8, 11)]
plot = lambda frame: b"".join(frame[4 * (y * width + 570):4 * (y * width + 1230)] for y in range(170, 611))
motion = lambda frame: b"".join(frame[4 * (y * width + 900):4 * (y * width + 1100)] for y in range(450, 475))
if len({motion(frame) for frame in frames}) != 3:
    raise SystemExit("Shear plot did not change throughout motion")
if any(frame[3::4] != b"\xff" * (size // 4) for frame in frames):
    raise SystemExit("Transparent shear frame")
# Count colored landmarks in the plot, excluding the equation and labels.
for frame in frames:
    pixels = plot(frame)
    counts = [0, 0, 0, 0]
    for i in range(0, len(pixels), 4):
        b, g, r = pixels[i:i + 3]
        counts[0] += g > 170 and b > 130 and r < 130
        counts[1] += r > 200 and g > 120 and b < 150
        counts[2] += b > 200 and 90 < g < 200 and 70 < r < 190
        counts[3] += 20 < b < 100 and 15 < g < 80 and 10 < r < 70
    if min(counts) < 20:
        raise SystemExit(f"Missing shear plot landmark: {counts}")
# BGRA capture: test actual projected landmarks, allowing antialiasing and rounding.
def landmark(frame, x, y, color, name, radius=4, tolerance=45):
    for py in range(max(0, round(y) - radius), min(height, round(y) + radius + 1)):
        for px in range(max(0, round(x) - radius), min(width, round(x) + radius + 1)):
            offset = 4 * (py * width + px)
            if all(abs(frame[offset + i] - color[i]) <= tolerance for i in range(3)):
                return
    raise SystemExit(f"Missing {name} near ({x:.1f}, {y:.1f})")

mint, gold, blue = (196, 232, 82), (92, 186, 255), (255, 163, 125)
dim, grid = (201, 176, 156), (66, 46, 33)
def blue_wings(frame, tip_x, name):
    dx, dy = tip_x - 680, -220
    length = math.hypot(dx, dy)
    ux, uy = dx / length, dy / length
    for sign in (-1, 1):
        x = tip_x + 0.7 * (-20 * math.sqrt(2) * ux + sign * 10 * math.sqrt(2) * -uy)
        y = 280 + 0.7 * (-20 * math.sqrt(2) * uy + sign * 10 * math.sqrt(2) * ux)
        landmark(frame, x, y, blue, f"{name} wing {sign}", radius=2, tolerance=45)

for index in (0, 5, 8, 11, 16):
    frame = shear_frames[index]
    s = max(0, min(1, (index / 16 - 0.125) * 4 / 3))
    tip_x = 900 + 220 * s
    landmark(frame, 750, 500, mint, f"mint shaft frame {index}")
    landmark(frame, 900 + 110 * s, 390, gold, f"gold shaft frame {index}")
    landmark(frame, 887, 493, mint, f"mint head wing frame {index}", radius=0, tolerance=30)
    length = math.hypot(220 * s, 220)
    landmark(frame, tip_x - 9 * 220 * s / length - 4 * 220 / length, 280 + 9 * 220 / length - 4 * 220 * s / length,
             gold, f"gold head wing frame {index}", radius=0, tolerance=30)
    blue_wings(frame, tip_x, f"blue head frame {index}")
    for x, y in ((669, 514), (705, 514), (886, 487), (886, 451)):
        landmark(frame, x, y, dim, f"fixed dash frame {index}", radius=2, tolerance=30)
    for x, y in ((572, 172), (1228, 172), (572, 608), (1228, 608)):
        landmark(frame, x, y, grid, f"grid corner frame {index}", radius=5, tolerance=25)
if any(frame[3::4] != b"\xff" * (size // 4) for frame in shear_frames):
    raise SystemExit("Transparent shear frame")

# The final frame of each prerequisite precedes the next cue by one ms.
for prompt in ("Explain matrix", "行列を説明して"):
    raw = subprocess.check_output([renderer, prompt, "13"])
    if len(raw) != 13 * size:
        raise SystemExit(f"Wrong byte count for {prompt}")
    lesson_frames = [raw[i * size:(i + 1) * size] for i in range(13)]
    if any(frame[3::4] != b"\xff" * (size // 4) for frame in lesson_frames):
        raise SystemExit(f"Transparent lesson frame for {prompt}")
    coordinates, basis, matrix = (lesson_frames[i] for i in (2, 4, 12))
    for frame, name in ((coordinates, "coordinates"), (basis, "basis")):
        landmark(frame, 750, 500, mint, f"{prompt} {name} right guide")
        landmark(frame, 900, 500, gold, f"{prompt} {name} bend", radius=2)
        landmark(frame, 900, 390, gold, f"{prompt} {name} up guide")
        landmark(frame, 900, 280, blue, f"{prompt} {name} point")
    landmark(basis, 210, 570, mint, f"{prompt} basis inset first")
    landmark(basis, 180, 540, gold, f"{prompt} basis inset second")
    landmark(basis, 889, 505, mint, f"{prompt} basis bend head wing", radius=0, tolerance=30)
    landmark(basis, 905, 290, gold, f"{prompt} basis tip head wing", radius=0, tolerance=30)
    landmark(matrix, 210, 570, mint, f"{prompt} matrix inset first")
    landmark(matrix, 210, 540, gold, f"{prompt} matrix inset sheared second")
    landmark(matrix, 750, 500, mint, f"{prompt} matrix first shaft")
    landmark(matrix, 1010, 390, gold, f"{prompt} matrix second shaft")
    landmark(matrix, 1111, 284, gold, f"{prompt} matrix gold head wing", radius=0, tolerance=30)
    blue_wings(matrix, 1120, f"{prompt} matrix blue head")

all_raw = subprocess.check_output([renderer, "all", "5"])
if len(all_raw) != 3 * 5 * size:
    raise SystemExit("Wrong byte count for all scenes")
for scene, selector in enumerate(("sine", "derivative", "integral")):
    segment = all_raw[scene * 5 * size:(scene + 1) * 5 * size]
    if segment[3::4] != b"\xff" * (5 * size // 4):
        raise SystemExit(f"Transparent all scene {scene}")
    if segment != subprocess.check_output([renderer, selector, "5"]):
        raise SystemExit(f"All scene {scene} differs from its direct capture")
print("Verified direct shear and all-scene captures and rejected an unknown prompt")
