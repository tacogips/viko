import json
import os
from pathlib import Path
import subprocess
import sys

if "RAVEN_RUN_DIR" not in os.environ:
    os.execv(".raven/raven", [".raven/raven", "builds", "run", "--",
                              sys.executable, "-B", __file__, *sys.argv[1:]])

directory = Path(os.environ["RAVEN_RUN_DIR"])
subprocess.run(["quint", "run", "specs/transport.qnt", "--backend", "rust",
                "--invariant", "safe", "--max-samples", "200", "--max-steps", "50",
                "--seed", "42", "--n-traces", "12", "--out-itf",
                str(directory / "trace-{seq}.itf.json")], check=True)
traces = sorted(directory.glob("*.itf.json"))
if len(traces) != 12:
    raise SystemExit(f"Missing traces under {directory}")
seen = set()
for path in traces:
    states = json.loads(path.read_text())["states"]
    args = [".raven/replay"]
    expected = []
    for i, state in enumerate(states):
        op = state["op"]
        seen.add(op)
        if i:
            args.extend([op, state["input"]["#bigint"]])
        expected.append(state["cursor"]["#bigint"] + " " + str(state["running"]).lower())
    if subprocess.check_output(args, text=True).splitlines() != expected:
        raise SystemExit(f"Playback mismatch at {path}, seed 42")
if seen != {"init", "seek", "tick", "play", "pause"}:
    raise SystemExit(f"Incomplete coverage {seen}")
print(f"Replayed {len(traces)} transport traces in {directory}")
