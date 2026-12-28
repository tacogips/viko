# Odin development

Use the odin-coding skill for package changes, raven-quint for state machines
and raven-lean for verified algorithms. Work from a reviewed invariant or theorem,
implement the smallest change that satisfies it, then run `mise run test`.
Use `mise run verify:formal` for Raven discovery, proofs, model checks and replay.
Inspect the plan with `mise exec -- raven verify --list`.
Keep generated traces and verification binaries under .raven. Check in a minimized failing
trace under tests when it becomes a regression test.

Use the homebrew-release skill for Odin CLI archives, GitHub Releases for
Homebrew, tap formula updates and installation checks.

For Odin package boundaries and dependency checks, use the
[odin-package-design skill](.agents/skills/odin-package-design/SKILL.md).
Run `mise run verify:packages` after changing imports. Update its checks
when replacing the sample packages with your own.

## Temporary files

Resolve `root=$(python3 -B scripts/odin_paths.py)` before changing HOME.
This creates `$ODIN_BUILD_ROOT/<checkout>-<hash>`, where ODIN_BUILD_ROOT
defaults to `$HOME/.builds/odin`. The hash is the first 12 hexadecimal digits
of SHA-256 of the canonical absolute checkout path. Never hardcode a checkout
name in the build root. For isolated runs use `mktemp -d "$root/run.XXXXXXXX"`.
Point TMPDIR, TMP and TEMP at that private run directory and clean up only
that run on exit. Keep Raven traces and verification binaries under `.raven`.

Bootstrap with `mise run build:raven` if Raven is unavailable, then use
`mise exec --` to put the project binary on PATH. Capture Raven’s active output
before changing HOME, then prepare only if absent:

```sh
root=$(python3 -B scripts/odin_paths.py) || exit $?
output=$(raven home) || exit $?
if [ ! -e .raven ] && [ ! -L .raven ]; then
  raven builds prepare --project "$PWD" || exit $?
fi
[ -d .raven ] && [ "$(cd .raven && pwd -P)" = "$output" ] || exit 1
```

Only then switch HOME. Create scratch under the captured root and Raven
artifacts under the captured output; do not recompute them after the switch.
Use `raven builds path` for migration planning. Preparation can publish the
Raven link and then fail on a dangling `_apalache-out`; exit immediately under
the original HOME and retry in a separate invocation, preserving both links.
