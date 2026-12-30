# Odin development

Use the odin-coding skill for package changes, raven-quint for state machines
and raven-lean for verified algorithms. Work from a reviewed invariant or theorem,
implement the smallest change that satisfies it, then run `mise run test`.
Use `mise run verify:formal` for Raven discovery, proofs, model checks and replay.
Inspect the plan with `mise exec -- raven verify --list`.
Check in a minimized failing trace under tests when it becomes a regression test.

Use the homebrew-release skill for Odin CLI archives, GitHub Releases for
Homebrew, tap formula updates and installation checks.

For Odin package boundaries and dependency checks, use the
[odin-package-design skill](.agents/skills/odin-package-design/SKILL.md).
Run `mise run verify:packages` after changing imports. Update its checks
when replacing the sample packages with your own.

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
