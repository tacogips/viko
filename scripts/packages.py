from pathlib import Path
import re

for name in ("animation", "knowledge", "lesson"):
    files = list(Path(name).glob("*.odin"))
    if not files:
        raise SystemExit(f"No source for {name}")
    for path in files:
        for spec in re.findall(r'^\s*import\s+(?:\w+\s+)?"([^"]+)"', path.read_text(), re.M):
            if spec.startswith("core:"):
                continue
            if name == "lesson" and spec in ("../animation", "../knowledge"):
                continue
            if name in ("lesson", "animation") and spec in ("gekko:ui", "gekko:scene_paint"):
                continue
            raise SystemExit(f"{path} unexpected import {spec}")
