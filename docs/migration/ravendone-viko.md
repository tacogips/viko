# Viko through raven commands, without the link `.raven`

Base commit `e5402ea`, which pins Raven `a3db4be`. Goals:

- (a) all formal work runs through raven commands. The [previous step](ravenuse-viko.md) did this. Here the model also gets an exhaustive check.
- (b) nothing uses the link `.raven`. Output goes to the directory that Raven names.

The change was tried in a clean clone. "Run" means observed there or in this checkout. "Read" means taken from the source.

## 0. What does not apply

- Rust reference: none. The reference is the behaviour of the base commit.
- Deleted Python helpers of Raven (P1 to P9 of `raven-native.md`): no use left except the preparation step in section 1.
- Copies of Raven's tests, demo project or setup script: none. `git ls-files | grep -E 'build_paths|raven-setup|negative|stage[0-9]|^counter/|^replay/|^src/'` prints nothing.
- Removed tasks: none in this step. The previous step replaced the bodies of `prove` and `model`.
- TLC and Apalache: no check starts them, before or after.
- Exported Lean code, generated bindings, `raven.model.json`, extractions, checked-in traces: none.
- New state or arithmetic: none, so no new model or proof.

## 1. Verified gap

| Gap | Where | Evidence |
| --- | --- | --- |
| `prepare` creates both links in every clone | `mise.toml:42` | run |
| Six tasks write fixed names through the link | `mise.toml:46`, `:60`, `:64`, `:74`, `:82` | read |
| Two scripts read through the link | `scripts/check_render.py:6`, `scripts/check_taylor_numeric.py:5` | read |
| The dependency helper creates the links and demands them | `.agents/skills/odin-package-design/scripts/deps.py:43`, `:92-114` | read |
| The model is only simulated. `raven verify` prints `1 model was simulated only` | `raven.json:3-10` | run |
| Java is installed for no check | `mise.toml:4` | run: the whole suite passes without the entry |
| Documents and skills teach `.raven`, `raven builds prepare` or Apalache | search of section 6 | read |

Already right and kept: `bin/raven` is the first binary and is ignored; `verify:formal` runs `raven verify` and is in `[tasks.test]` depends;
Raven finds all five proofs, the model and the replay, with 0 skipped and 0 unresolved (run).

## 2. User journey

```text
git clone https://github.com/tacogips/viko.git && cd viko
git submodule update --init
mise install
mise run build
out="$(mise exec -- raven home)"
"$out/viko" all 150 | ffmpeg ...
mise run test
```

`git status --short --ignored` then shows only `bin/` (run). `mise run verify:formal` needs Veil on the machine; without it Raven names the install command.

A checkout with old links keeps working: the links and `raven home` lead to the same directory (run). `bin/raven builds unlink` removes the links and keeps the output (run).
Until then `git status` lists both links, because `.gitignore` no longer names them. A real `.raven` directory first needs `bin/raven builds migrate`.

## 3. Decisions and invariants

| What | Where |
| --- | --- |
| Raven binary | `bin/raven`, as today |
| Renderer `viko`, which users run and `test:render` reads | the directory of `raven home` |
| Test binaries and the numeric sampler | `$RAVEN_RUN_DIR` of `bin/raven builds run`: private to each run, removed on success, kept and named on failure |

1. No task or script reads or writes `.raven` or `_apalache-out`.
2. A script gets the program it tests as its argument and does not look for a directory. Only `mise.toml` asks Raven for the place.
3. The five test binaries never share a name. Two runs at once no longer overwrite each other's. `viko` keeps one shared name, as today.
4. Each check of the base commit still runs, with the same samples, steps, seed and traces, the same memory check and the same render oracle.
5. All task names and all direct dependencies of `test` stay.
6. The behaviour of the library and the renderer does not change.

Tests get `-o:none`, as the project rules say. `build` keeps its flags, because users run its result.

## 4. Packages, API, ownership, failures

No public API and no import changes. No thread, handle, allocation or pointer is added.

The only production Odin change is a comment above `advance` in `animation/timeline.odin`. The gate demands a changed production file, and nothing in this step
needs a change of code. The comment tells an editor which model and replay judge the procedure. Review it as a comment and nothing more.

```odin
// specs/transport.qnt states these transitions for a duration of 10. Raven checks every state of
// that model, and tests/replay compares this procedure with its traces.
```

| Case | Result |
| --- | --- |
| Raven cannot create or find its directory | `|| exit 1` stops the task before the compiler or the oracle starts |
| A script is started without its program | exit 1 with a usage line |
| A test fails | the task fails; Raven keeps the run directory and prints it |
| Veil is not ready | the part `tool veil` fails and the check is blocked. This is never a pass |

## 5. Models and proofs

| File | Before | Now | Verdict |
| --- | --- | --- | --- |
| five files in `proofs/` | `raven verify` | the same | proved (run) |
| `specs/transport.qnt`, `safe` | simulator, 200 samples of 50 steps, seed 42 | the same | no violation (run) |
| `specs/transport.qnt`, `safe` | no exhaustive check | Veil, every reachable state | **holds, 1093 states** (run) |
| `tests/replay` | 12 seeded traces and one directed trace | the same | accepted (run) |

No verdict changed. No check is without a verdict. No Java remains.

**Expected number of states, derived without Quint.** `seek`, `pause`, `play` and `tick` take 13 inputs. A breadth-first search written in Python from the transition rules gives 1093 states,
the number Veil reports. A different number means the model changed.

**Witnesses.** The file has eleven named situations such as `backwardSeek` and `stage7`. They get no `refute` entries. The replay already fails unless its traces contain all four degrees,
all four actions and eight scenarios, and it checks them on the real procedure. Separate searches would repeat that.

**Cost.** The Veil check took about 30 s the first time on a busy machine and 2 s with a cached checker. The suite saves no Lean or Quint run in this step:
`prove` and `model` already share the one run of `verify:formal`. The new rules in `AGENTS.md` save repeated runs between roles.

## 6. Files

Rule: every live use of the old place is replaced. The search is

```sh
git grep -n -I -E '\.raven|_apalache-out|builds prepare|mise run prepare|[Aa]palache|TLC|java' -- ':!vendor'
```

Permitted after the change:

- `docs/migration/`: this file and the record of the previous step;
- `docs/viko/review.md` and `docs/viko/tests.md`: records of past runs;
- one passage in `AGENTS.md` and one in `README.md` on removing old links;
- one line in `deps.py` that also looks for a binary at the old place `.raven/raven`. It is Raven's own file, copied unchanged.

| File | Change |
| --- | --- |
| `mise.toml`, `raven.json` | section 7 |
| `.gitignore` | delete the lines `.raven` and `_apalache-out` |
| `scripts/check_render.py`, `scripts/check_taylor_numeric.py` | take the program as the only argument |
| `.agents/skills/odin-package-design/scripts/deps.py` | copy of the file of the same path in `vendor/raven` (P12) |
| `.agents/skills/odin-package-design/SKILL.md` | the two passages on the helper's output |
| `.claude/skills`, `.codex/skills` | section 9, step 6; the two trees stay identical |
| `animation/timeline.odin` | the comment of section 4 |
| `.github/workflows/verify.yml` | prepare Veil before the suite |
| `.riela/workflows/viko-math/prompts/{implement,test,review}.md` | output directory and fewer runs |
| `AGENTS.md`, `README.md`, `docs/viko/brief.md`, `docs/viko/handover.md`, `docs/migration/ravenuse-viko.md` | new commands |

Not changed: `scripts/odin_paths.py` and `scripts/odin-build.py` (scratch of the Odin compiler, no use of `.raven`), `scripts/packages.py`, `quint-odin` (imported by `tests/replay`).

## 7. Tasks

In `[tools]` delete the `java` line. Replace these tasks; the others stay as they are. `depends` does not change anywhere.

```toml
[tasks.prepare]
depends = ["build:raven"]
run = "bin/raven home --create"

[tasks."test:knowledge"]
depends = ["prepare"]
shell = "bin/raven builds run -- sh -e -c"
run = '''
odin test knowledge -o:none -vet -out:"$RAVEN_RUN_DIR/knowledge-test" -define:ODIN_TEST_FAIL_ON_BAD_MEMORY=true
odin run knowledge/public_check -o:none -vet -out:"$RAVEN_RUN_DIR/consumer"
'''

[tasks."verify:formal"]
depends = ["prepare"]
run = "bin/raven verify --jobs 2"

[tasks."test:animation"]
depends = ["prepare"]
shell = "bin/raven builds run -- sh -e -c"
run = 'odin test animation -o:none -collection:gekko=vendor/gekko -vet -out:"$RAVEN_RUN_DIR/animation-test" -define:ODIN_TEST_INLINE=true -define:ODIN_TEST_FAIL_ON_BAD_MEMORY=true'

[tasks.build]
depends = ["prepare"]
run = 'out="$(bin/raven home --create)" || exit 1; odin build examples/render -vet -collection:gekko=vendor/gekko -out:"$out/viko"'

[tasks."test:lesson"]
depends = ["prepare"]
shell = "bin/raven builds run -- sh -e -c"
run = 'odin test lesson -o:none -collection:gekko=vendor/gekko -vet -out:"$RAVEN_RUN_DIR/lesson-test" -define:ODIN_TEST_FAIL_ON_BAD_MEMORY=true'

[tasks."test:render"]
depends = ["build"]
run = 'out="$(bin/raven home)" || exit 1; python -B scripts/check_render.py "$out/viko"'

[tasks."test:taylor-numeric"]
depends = ["prepare"]
shell = "bin/raven builds run -- sh -e -c"
run = '''
odin build tests/taylor_numeric -o:none -collection:gekko=vendor/gekko -vet -out:"$RAVEN_RUN_DIR/taylor-numeric"
python -B scripts/check_taylor_numeric.py "$RAVEN_RUN_DIR/taylor-numeric"
'''
```

`verify:formal` exists and is in the aggregate; only its command names `bin/raven`, the pinned binary. In `raven.json` the model entry gets one field: `"verify": ["safe"]`.

`bin/raven verify --list` must then print 9 parts: `proof` five times, `build tests/replay`, `model specs/transport.qnt (simulate 200x50, 1 run)`,
`check specs/transport.qnt (safe: veil)` and `replay tests/replay (specs/transport.qnt)`; 0 skipped, 0 unresolved, no `needs Java`.

## 8. Acceptance

| | Check | Expected |
| --- | --- | --- |
| A1 | fresh clone in `$TMPDIR`, `mise run --jobs 3 test` | exit 0. `git status --short --ignored` names only `bin/` |
| A2 | in A1's log | 29 knowledge, 27 animation and 31 lesson tests; 24 Taylor samples; the closing line of `check_render.py`; 9 parts passed |
| A3 | `bin/raven quint verify specs/transport.qnt --invariant safe` | exit 0, `holds safe: veil, 1093 states` |
| A4 | in a clone, `bin/raven builds prepare`, `mise run build`, then `bin/raven builds unlink` | the renderer is reached through `.raven/viko` before; afterwards both links are gone and `"$(bin/raven home)/viko"` exists |
| A5 | `deps.py knowledge`, and `deps.py lesson --collection gekko=vendor/gekko --forbid tests` | exit 0 and no `.raven` afterwards |
| A6 | the search of section 6 | only the permitted places |

Mutation controls, each in a private copy:

| | Mutant | Must fail |
| --- | --- | --- |
| C1 | in `specs/transport.qnt`, `seek` moves to `x` instead of the clamped value | `raven quint refute M safe` exits 0 and `raven quint verify M --invariant safe` exits 1 with 2 states: a seek to 11 leaves the range 0 to 10 |
| C2 | in `animation/timeline.odin`, `.Seek` sets `s.now = ms` | `bin/raven verify specs/transport.qnt`: the replay fails, the model parts pass |
| C3 | permanent, inside `tests/replay` | the directed trace with a degree changed by two is rejected at step 1 |
| C4 | either script started without an argument | exit 1, usage line |

A1 to A5 and C1 to C4 passed with a prototype in the design step. The implementation
verified A3 to A6 and C1 to C4. A4 used a local clone with the pinned submodules and
confirmed the renderer still ran offscreen after unlinking. C1 found a seek to 11 in
the two-state Veil counterexample. In C2 the build, simulation and Veil check passed,
and the native replay failed as expected. C3 ran inside the successful formal suite.

`mise run --jobs 2 verify:formal` passed all 9 parts. The animation suite passed all
27 tests. The independent gate owns the full-suite run on the implementation, so A1
and the full A2 counts still rely on the prototype evidence. The hosted workflow
and a tool install on an empty machine remain unverified locally.

## 9. Instructions

After each edit run the workflow's `prebuild` type check. Do not repeat a formal run whose inputs did not change.

1. Run `mise run build:raven`, then `bin/raven veil install --check`. If it does not say `ready`, stop and report. Do not install or clean Veil.
2. Edit `mise.toml` and `raven.json` as in section 7 and `.gitignore` as in section 6.
3. `scripts/check_render.py`: replace the `Path` import and the line `renderer = Path(".raven/viko")` by an `import sys`, the test
   `if len(sys.argv) != 2: raise SystemExit("usage: check_render.py RENDERER")` and `renderer = sys.argv[1]`.
   `scripts/check_taylor_numeric.py`: the same with `SAMPLER`, and `subprocess.check_output([sys.argv[1]], text=True)`. Change no comparison.
4. Copy `deps.py` from `vendor/raven/.agents/skills/odin-package-design/scripts/`. In `SKILL.md` beside it replace the text from "The helper validates configured placement"
   to "for isolated runs." by: "The helper creates or finds the output directory with `raven home --create`. Inspect a conflict that Raven reports before retrying."
   Write "in the output directory" for "under .raven". Keep the platform and `#+test` passages.
5. Add the comment of section 4 above `advance`.
6. Skills, in `.claude` and `.codex` alike:
   - `odin-coding`: `mise run build:raven` for `mise run prepare`. Replace the checks of `src` and `replay`, which do not exist here, by
     `mise exec -- odin check animation -collection:gekko=vendor/gekko -vet -no-entry-point`.
   - `raven-ir`: `mise run build:raven` for `mise run prepare`. Take the sentences on Veil, `raven quint verify` and `raven quint refute` from Raven's own copy of this skill in place of the
     Apalache ones, but keep the spelling `mise exec -- raven` and leave out "Run `raven veil install` once".
   - `raven-quint`: after the first check command add that a rule that must hold uses `raven quint verify MODEL --invariant NAME`, a witness or mutant `raven quint refute MODEL NAME`, and that exit 3 means no verdict.
   - `homebrew-release`: replace the two sentences on the starter's `src` and `.raven/app` by: "The executable package is `examples/render`, with `-collection:gekko=vendor/gekko`.
     `mise run build` writes `viko` to the directory that `raven home` prints." Keep the rest of the paragraph.
7. `AGENTS.md`: replace the line "Keep generated traces and verification binaries under .raven." and the whole section "Temporary files" by the text of section 10.
8. `README.md`: set `out="$(mise exec -- raven home)"` once after `mise run build` and write `"$out/viko"` for `.raven/viko` and `"$out/NAME"` for other files. Drop `mise run prepare` from the build steps, since `build` depends on it.
   In "Verification" name `raven veil install` as a step done once per machine, say that Veil visits all 1093 states of the transport model, and replace the sentence on `.raven` by:
   "Output goes to the directory that `raven home` prints. In a checkout with old `.raven` links run `bin/raven builds unlink` once." Link this file.
9. `docs/viko/handover.md`: in "Reproduce", `out="$(mise exec -- raven home)"`, `"$out/viko"` and `"$out/taylor.mp4"`. `docs/viko/brief.md`: the snapshots lie in `references/` of the directory that `raven home` prints.
   `docs/migration/ravenuse-viko.md`: one line below the title says that this file replaces its statements on `.raven` and `prepare`. Leave the rest of that record.
10. Prompts of `viko-math`: in `implement.md` and `test.md` write "Exclude bin, workflow sessions and build products" and "Keep verification evidence in the directory that `raven home` prints."
    In `test.md` add: "Reuse a passed result with the same inputs, options and Raven commit." In `review.md` add: "Read the logs and repeat only what is missing, failed or outdated."
11. `verify.yml`: before `mise run test` add the steps `mise run build:raven` and `mise exec -- bin/raven veil install`. The hosted machine starts empty, so this is its once-per-machine step.
12. Run A1 to A6 and C1, C2, C4. Run the workflow's safety check and `git diff --check`. Compare the two skill trees with `diff -r .claude/skills .codex/skills`.
13. If this checkout has the links, run `bin/raven builds unlink`. Write the notes: commands, exit codes and logs, the table of section 5, "remaining Java: none", "checks without a verdict: none",
    "Lean and Quint runs saved in the suite: none", section 11 and the open points of section 13.

## 10. Text for `AGENTS.md`

```markdown
## Models

- What must hold: `mise exec -- raven quint verify MODEL --invariant NAME`. What must be
  violated, a witness or a mutant: `mise exec -- raven quint refute MODEL NAME`.
- Exit 0 is the expected verdict, 1 the opposite, 2 usage, 3 no verdict. Exit 3 is never
  a pass. A changed verdict is a finding: report it, do not adjust the model.
- At most two heavy searches at once, three minutes each.
- `raven veil install --check` must say `ready`. Installing Veil is a step of the machine,
  not of this project. Do not set RAVEN_VEIL_HOME here.

## Fewer runs

- While coding: `odin check` and the tests of the changed package.
- Part finished: only its models and proofs, with `mise exec -- raven verify PATH`.
- Review: read the logs. Repeat only what is missing, failed or outdated.
- Same inputs, options and Raven commit already passed: reuse the result.
- Complete test suite: once, before the merge.

## Output and temporary files

`mise run build:raven` builds the pinned Raven to the ignored `bin/raven`.
Write disposable files to `$RAVEN_RUN_DIR` below `raven builds run -- PROGRAM`.
Write lasting output to the directory that `raven home --create` prints. Quote the
path. Give a script the path of the program it tests as an argument.
In a checkout with old `.raven` links run `bin/raven builds unlink` once.

For scratch of the Odin compiler `python3 -B scripts/odin_paths.py` creates and prints
`$ODIN_BUILD_ROOT/<checkout>-<hash>` (default root `$HOME/.builds/odin`). Never hardcode
a checkout name. Use `mktemp -d "$root/run.XXXXXXXX"` for a run, point TMPDIR, TMP and
TEMP at it, and remove only that run on exit.

Capture both directories before changing HOME, because each can depend on it:

    root=$(python3 -B scripts/odin_paths.py) || exit $?
    output=$(mise exec -- raven home --create) || exit $?

For raven commands after the change set RAVEN_BUILD_ROOT to an absolute parent directory.
```

## 11. Consumers

| Consumer | How it uses Viko | What changes with the new pin |
| --- | --- | --- |
| Bukko (`vendor/viko`) | `odin/lesson_view/view.odin` imports `knowledge`, `lesson` and `animation` as sources | nothing. It calls no task or script of Viko, and its own `.raven` is not touched |

No other neighbouring project names Viko as a submodule or path (`git grep` in the tracked files).
Someone who calls the two check scripts directly must now pass the program. Someone who reads `.raven/viko` after `mise run build` must read `"$(raven home)/viko"`.

## 12. Gekko gaps

None. This step adds no drawing, window or input code.
Duplicates: `deps.py` is the same file in Raven, Viko, Emaki, Bukko and Gekko. This step takes Raven's version unchanged.

## 13. Left open

- `lean-odin` is a tracked link without a user, and `scripts/replay.py` only forwards to `raven verify specs/transport.qnt`. The gate refuses deleted files, so both stay. The operator can remove them.
- `prove` and `model` stay as names of `verify:formal`, because the gate refuses removed tasks.
- The hosted workflow installs Veil on every run, which can take most of an hour. A cache needs a decision on its size (about 5 GB) and place.
- The Homebrew skill names `mise run odin build`, a task that this project does not have. That is not part of this step.
- `docs/viko/handover.md` names the Raven pin of its checkpoint. It is history.
- Defects of Raven: none found.
