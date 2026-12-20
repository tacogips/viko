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
coverage = set()
for path in traces:
    states = json.loads(path.read_text())["states"]
    args = [".raven/replay"]
    expected = []
    for i, state in enumerate(states):
        op = state["op"]
        seen.add(op)
        if i:
            previous = states[i - 1]
            before = int(previous["cursor"]["#bigint"])
            after = int(state["cursor"]["#bigint"])
            value = int(state["input"]["#bigint"])
            if op == "seek":
                if after < before: coverage.add("backward seek")
                if after == before: coverage.add("repeated seek")
                if value > 10: coverage.add("past-end seek")
            if op == "tick" and not previous["running"]: coverage.add("paused tick")
            if op == "tick" and previous["running"] and after == 10 and not state["running"]:
                coverage.add("end stop")
            if after == 5 and any(int(old["cursor"]["#bigint"]) == 5 for old in states[:i - 1]):
                coverage.add("six-second revisit")
            args.extend([op, state["input"]["#bigint"]])
        expected.append(state["cursor"]["#bigint"] + " " + str(state["running"]).lower() + " " + state["phase"]["#bigint"])
    if subprocess.check_output(args, text=True).splitlines() != expected:
        raise SystemExit(f"Playback mismatch at {path}, seed 42")
if seen != {"init", "seek", "tick", "play", "pause"}:
    raise SystemExit(f"Incomplete coverage {seen}")
required = {"backward seek", "repeated seek", "past-end seek", "paused tick", "end stop", "six-second revisit"}
if missing := required - coverage:
    raise SystemExit(f"Missing mandatory transport scenarios: {sorted(missing)}")
print(f"Replayed {len(traces)} transport traces in {directory}")
