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

# Pythagoras: verify the actual construction, not merely the progress rail.
# Filled areas are translucent over BG; outlines use the opaque palette above.
center_fill = (137, 156, 57)  # 0.65 * mint + 0.35 * BG, in BGRA order
triangle_fill = (67, 121, 162)  # 0.62 * gold + 0.38 * BG
# Thirteen samples span the 12-second scene, placing frame 6 at six seconds.
raw = subprocess.check_output([renderer, "pythagoras", "13"])
if len(raw) != 13 * size:
    raise SystemExit("Wrong byte count for Pythagoras")
pythagoras_frames = [raw[i * size:(i + 1) * size] for i in range(13)]
middle, final = pythagoras_frames[6], pythagoras_frames[12]
if middle == final or any(frame[3::4] != b"\xff" * (size // 4) for frame in (middle, final)):
    raise SystemExit("Static or transparent Pythagoras frame")
landmark(middle, 1020, 270, mint, "Pythagoras intermediate inner edge")
landmark(final, 930, 390, center_fill, "Pythagoras final center")
for x, y in ((780, 240), (1080, 240), (1080, 540), (780, 540)):
    landmark(final, x, y, triangle_fill, "Pythagoras final triangle")
center = 4 * (390 * width + 930)
if all(abs(middle[center + i] - center_fill[i]) <= 45 for i in range(3)):
    raise SystemExit("Pythagoras center filled before the final proof")

# A topic request must traverse the angle foundation and render the proof.
for prompt in ("Explain Pythagorean theorem", "三平方の定理を説明して", "ピタゴラスの定理を説明して"):
    raw = subprocess.check_output([renderer, prompt, "14"])
    if len(raw) != 14 * size or raw[3::4] != b"\xff" * (14 * size // 4):
        raise SystemExit(f"Wrong size or transparency for {prompt}")
    lesson_frames = [raw[i * size:(i + 1) * size] for i in range(14)]
    landmark(lesson_frames[7], 1020, 270, mint, f"{prompt} inner edge")
    landmark(lesson_frames[-1], 930, 390, center_fill, f"{prompt} final center")
    for x, y in ((780, 240), (1080, 240), (1080, 540), (780, 540)):
        landmark(lesson_frames[-1], x, y, triangle_fill, f"{prompt} final triangle")
    if plot(lesson_frames[0]) == plot(lesson_frames[7]) or plot(lesson_frames[7]) == plot(lesson_frames[-1]):
        raise SystemExit(f"Missing foundation or proof progression for {prompt}")

# Sample halfway through the one-second angle prerequisite to inspect its arc.
raw = subprocess.check_output([renderer, "Explain Pythagorean theorem", "27"])
if len(raw) != 27 * size:
    raise SystemExit("Wrong byte count for angle prerequisite")
first_angle, half_angle = raw[:size], raw[size:2 * size]
landmark(first_angle, 1000, 366, gold, "initial angle ray", radius=3, tolerance=30)
landmark(half_angle, 846, 302, gold, "halfway angle ray", radius=4, tolerance=30)
landmark(half_angle, 1037, 239, mint, "halfway angle arc", radius=4, tolerance=30)

# Capture the public lesson in a real offset slot on a contrasting host surface.
slot_width, slot_height = 900, 500
slot_size = slot_width * slot_height * 4
raw = subprocess.check_output([renderer, "pythagoras-slot", "2"])
if len(raw) != 3 * slot_size:
    raise SystemExit("Wrong embedded slot byte count")
slot_frames = [raw[i * slot_size:(i + 1) * slot_size] for i in range(3)]
exterior = slot_frames[0][:4]
for frame in slot_frames:
    for y in range(slot_height):
        row = frame[y * slot_width * 4:(y + 1) * slot_width * 4]
        if y < 29 or y >= 389:
            outside = row
        else:
            outside = row[:37 * 4] + row[677 * 4:]
        if outside != exterior * (len(outside) // 4):
            raise SystemExit("Embedded slot altered exterior pixels")
if len(set(slot_frames)) != 3:
    raise SystemExit("Embedded lesson did not progress")
# Reuse the full-size landmark oracle with slot dimensions and transformed coordinates.
width, height = slot_width, slot_height
for frame, x, y, color, name in [
    (slot_frames[1], 1020, 270, mint, "inner edge"),
    (slot_frames[2], 930, 390, center_fill, "center"),
    *[(slot_frames[2], x, y, triangle_fill, "triangle")
      for x, y in ((780, 240), (1080, 240), (1080, 540), (780, 540))],
]:
    landmark(frame, 37 + x / 2, 29 + y / 2, color, "embedded " + name, radius=3)
# Separate title and equation regions from both the plot and progress rail.
def ink_count(frame, x0, y0, x1, y1):
    return sum(1 for y in range(y0, y1) for x in range(x0, x1)
               if max(frame[4 * (y * width + x):4 * (y * width + x) + 3]) > 160)
if ink_count(slot_frames[2], 70, 130, 300, 148) < 15:
    raise SystemExit("Missing embedded theorem label")
if ink_count(slot_frames[2], 70, 157, 300, 177) < 15:
    raise SystemExit("Missing embedded final equation")
width, height = 1280, 720
landmark(final, 1190, 390, (26, 15, 10), "Pythagoras background", radius=0, tolerance=4)


# Independent physical-pixel oracle for the embedded triangle capture.
raw = subprocess.check_output([renderer, "pythagoras-embedded", "2"])
offset = 0
for scale in (1, 2):
    w, h = 900 * scale, 500 * scale
    frame_size = w * h * 4
    parents = []
    for parent in range(2):
        pairs = []
        for phase in range(7):
            pair = []
            for suppressed in range(2):
                frame = raw[offset:offset + frame_size]
                if len(frame) != frame_size:
                    raise SystemExit("Truncated embedded capture")
                offset += frame_size
                pair.append(frame)
            pairs.append(pair)
        parents.append(pairs)
    def pixel(frame, x, y):
        i = 4 * (y * w + x)
        return frame[i:i + 3]
    def exact(frame, x, y, expected, name, tolerance=3):
        actual = pixel(frame, x, y)
        if len(actual) != 3 or any(abs(a-b) > tolerance for a, b in zip(actual, expected)):
            raise SystemExit(f"{name} at {scale}x ({x},{y}): {list(actual)} expected {expected}")
    bg = (26, 15, 10)
    clear = (77, 26, 51)
    for parent_index, pairs in enumerate(parents):
        if pairs[4][0] != pairs[6][0]:
            before, after = pairs[4][0], pairs[6][0]
            differing = [i for i, (a, b) in enumerate(zip(before, after)) if a != b]
            i = differing[0]
            x, y = (i // 4) % w, (i // 4) // w
            start = i - i % 4
            raise SystemExit(
                f"Embedded backward seek changed final frame at {scale}x "
                f"parent={parent_index}: {len(differing)} differing bytes; "
                f"first pixel ({x},{y}) BGRA "
                f"{list(before[start:start+4])} -> {list(after[start:start+4])}"
            )
        for present, suppressed in pairs:
            exact(present, 730*scale, 110*scale, gold, "caller marker", 3)
            exact(present, 800*scale, 180*scale, clear, "marker bbox exterior")
            exact(present, 700*scale, 300*scale, clear, "slot exterior")
    # Title is the only change in each paired capture. Its reference ink must
    # cross the parent clip and survive exactly on the inside.
    full, clipped = parents[0][4], parents[1][4]
    left = right = 0
    for y in range(29*scale, 120*scale):
        for x in range(37*scale, 200*scale):
            f = pixel(full[0], x, y) != pixel(full[1], x, y)
            c = pixel(clipped[0], x, y) != pixel(clipped[1], x, y)
            if x < 100*scale:
                left += f
                if c: raise SystemExit("Title escaped parent clip")
            else:
                right += f
                if f and (not c or pixel(full[0], x, y) != pixel(clipped[0], x, y)):
                    raise SystemExit("Title changed inside parent clip")
    if not left or not right:
        raise SystemExit("Title does not cross parent clip")
    # First triangle's independently projected edge, away from its strokes.
    first = parents[0][1][0]
    for y in range(132*scale if scale == 1 else 266, 137*scale if scale == 1 else 271):
        edge = scale*487 - .75*(y + .5 - scale*119)
        for x in (math.floor(edge-.5), math.ceil(edge-.5), math.floor(edge-1.5), math.ceil(edge+.5)):
            # At one second smoothstep is one half; source-over alpha is .31.
            expected = tuple(round(.31*a + .69*b) for a,b in zip(gold,bg)) if x+.5 < edge else bg
            exact(first, x, y, expected, "corner edge")
    # The shared diagonal joins (487,119) to (517,269), in slot space.
    # Probe its nearest pixel and adjacent columns, away from the center glyph.
    for phase, alpha in ((3, .325), (4, .65)):
        frame = parents[0][phase][0]
        expected = tuple(round(alpha*a + (1-alpha)*b) for a,b in zip(mint,bg))
        for y in range(135*scale, 254*scale):
            if 180*scale <= y < 210*scale:
                continue
            x = round((487 + ((y+.5)/scale-119)/5)*scale-.5)
            for dx in (-1, 0, 1):
                exact(frame, x+dx, y, expected, "center diagonal")
if offset != len(raw):
    raise SystemExit("Unexpected embedded capture bytes")
