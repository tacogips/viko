import json
import os
from pathlib import Path
import subprocess
import sys

raven = ".raven/raven"
if "RAVEN_RUN_DIR" not in os.environ:
    os.execv(raven, [raven, "builds", "run", "--",
                     sys.executable, "-B", __file__, *sys.argv[1:]])

directory = Path(os.environ["RAVEN_RUN_DIR"])
ready = subprocess.check_output([raven, "veil", "install", "--check"], text=True)
status, _, quint_home = ready.partition("\n")[0].partition(" ")
if status != "ready" or not Path(quint_home).is_absolute():
    raise SystemExit("Raven did not report a ready Veil installation")
# Reuse Raven's pinned Rust evaluator for the existing sample and trace counts.
subprocess.run(["quint", "run", "specs/transport.qnt", "--backend", "rust",
                "--invariant", "safe", "--max-samples", "200", "--max-steps", "50",
                "--seed", "42", "--n-traces", "12", "--out-itf",
                str(directory / "trace-{seq}.itf.json")], check=True,
               env=dict(os.environ, QUINT_HOME=quint_home))
# Directed inputs exercise both directions across stage boundaries, repetition,
# paused ticks, and clamping. Expected states are calculated from the model.
directed = [("tick", 2), ("seek", 3), ("seek", 6), ("seek", 8),
            ("seek", 3), ("seek", 3), ("seek", 5), ("seek", 0),
            ("play", 0), ("tick", 12), ("seek", 12)]
def model_state(cursor, running, op, value):
    phase = next((i for i, bound in enumerate((20, 50, 80, 100, 110))
                  if cursor * 12 < bound), 5)
    degree = 1 if cursor * 4 < 10 else 3 if cursor * 4 < 20 else 5 if cursor * 4 < 30 else 7
    integer = lambda n: {"#bigint": str(n)}
    return {"cursor": integer(cursor), "running": running, "phase": integer(phase),
            "degree": integer(degree), "op": op, "input": integer(value)}
cursor, running = 0, False
states = [model_state(cursor, running, "init", 0)]
for op, value in directed:
    if op == "seek":
        cursor, running = min(value, 10), running and value < 10
    elif op == "play":
        running = cursor < 10
    elif op == "pause":
        running = False
    elif running:
        cursor = min(cursor + value, 10)
        running = cursor < 10
    states.append(model_state(cursor, running, op, value))
(directory / "directed.itf.json").write_text(json.dumps({"states": states}))
traces = sorted(directory.glob("*.itf.json"))
if len(traces) != 13:
    raise SystemExit(f"Missing traces under {directory}")
seen = set()
coverage = set()
degrees = set()
def compare(path, expected, actual):
    if len(actual) != len(expected):
        raise SystemExit(f"Playback length mismatch at {path}")
    for step, (want, got) in enumerate(zip(expected, actual)):
        if len(want.split()) != 4 or len(got.split()) != 4:
            raise ValueError(f"Invalid playback fields at {path} step {step}")
        for name, wanted, observed in zip(("cursor", "running", "phase", "degree"), want.split(), got.split()):
            if wanted != observed:
                raise ValueError(f"{name} mismatch at {path} step {step}: expected {wanted}, got {observed}")

for path in traces:
    states = json.loads(path.read_text())["states"]
    args = [".raven/replay"]
    expected = []
    for i, state in enumerate(states):
        op = state["op"]
        degrees.add(int(state["degree"]["#bigint"]))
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
                old_degree = int(previous["degree"]["#bigint"])
                new_degree = int(state["degree"]["#bigint"])
                if new_degree > old_degree: coverage.add("forward stage seek")
                if new_degree < old_degree: coverage.add("backward stage seek")
            if op == "tick" and not previous["running"]: coverage.add("paused tick")
            if op == "tick" and previous["running"] and after == 10 and not state["running"]:
                coverage.add("end stop")
            if after == 5 and any(int(old["cursor"]["#bigint"]) == 5 for old in states[:i - 1]):
                coverage.add("six-second revisit")
            args.extend([op, state["input"]["#bigint"]])
        expected.append(state["cursor"]["#bigint"] + " " + str(state["running"]).lower() + " " + state["phase"]["#bigint"] + " " + state["degree"]["#bigint"])
    actual = subprocess.check_output(args, text=True).splitlines()
    compare(path, expected, actual)
    if path.name == "directed.itf.json":
        # Mutate a private ITF copy, leaving the directed input pristine.
        mutated = json.loads(path.read_text())
        mutated["states"][1]["degree"]["#bigint"] = str(
            int(mutated["states"][1]["degree"]["#bigint"]) + 2)
        mutation_path = directory / "degree-mutation.itf.json"
        mutation_path.write_text(json.dumps(mutated))
        mutated_states = json.loads(mutation_path.read_text())["states"]
        changed = expected.copy()
        fields = changed[1].split()
        fields[-1] = mutated_states[1]["degree"]["#bigint"]
        changed[1] = " ".join(fields)
        try:
            compare(mutation_path, changed, subprocess.check_output(args, text=True).splitlines())
        except ValueError as error:
            if "degree mismatch" not in str(error) or "step 1" not in str(error):
                raise
        else:
            raise SystemExit("Mutated degree was not detected")
        compare(path, expected, subprocess.check_output(args, text=True).splitlines())
if seen != {"init", "seek", "tick", "play", "pause"}:
    raise SystemExit(f"Incomplete coverage {seen}")
required = {"backward seek", "repeated seek", "past-end seek", "paused tick", "end stop", "six-second revisit", "forward stage seek", "backward stage seek"}
if missing := required - coverage:
    raise SystemExit(f"Missing mandatory transport scenarios: {sorted(missing)}")
if degrees != {1, 3, 5, 7}:
    raise SystemExit(f"Missing degree coverage: {sorted(degrees)}")
print(f"Replayed {len(traces)} transport traces in {directory}")
