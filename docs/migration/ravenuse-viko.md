# Viko’s Raven migration

[Direct output and Veil](ravendone-viko.md) supersedes this record’s instructions on `.raven` and `prepare`.

This follows the pinned Raven’s [native helper migration](../../vendor/raven/docs/migration/raven-native.md),
[bootstrap guide](../../vendor/raven/docs/migration/raven-init.md), and
[project verification guide](../../vendor/raven/docs/migration/raven-verify.md).

- Bootstrap builds `bin/raven` from the pin, then runs `raven builds prepare`
  (P1). Before changing HOME, use `raven home` for the active output (P4) and
  `raven builds path` for placement planning (P3). The package dependency helper
  uses the pinned Raven version of the P12 edit. The build task compiles the
  CLI on each invocation, so it has no cached source list to update (P9).
- The tracked `lean-odin` and `quint-odin` links are supported by `raven init`.
  The checkout already had no copied setup script, demo project or Raven
  path tests. The stale path-test entry was removed from the template inventory.
  No tracked Viko generated bindings were present to renew.
- `raven.json` preserves the previous simulation parameters and supplies the
  transport replay mapping and compiler flags. The deterministic sequence
  now runs in Quint alongside the seeded simulation. Odin compares the
  cursor, running state, Pythagoras phase and Taylor degree after initialization
  and every action. The replay requires the previous action, degree and
  scenario coverage and rejects a two-degree change at step 1 of the directed trace.

| Former task body | Inventory coverage in `raven verify --list` |
| --- | --- |
| `prove` ran five explicit Lean commands | `proof` for Calculus, Pythagoras, Shear, Taylor and Timeline |
| `model` type-checked and simulated transport, compiled the replayer, and ran the directed and random comparisons | `model specs/transport.qnt` (200 samples × 50 steps and one directed run), `build tests/replay`, and `replay tests/replay (specs/transport.qnt)` |

The gate requires the task names and aggregate dependencies, so `prove` and
`model` depend on `verify:formal`. mise runs the shared dependency once
within `test`. The Python replay entry point forwards to Raven’s transport
selection. The native test tasks, Taylor numeric oracle and renderer checks
remain in the aggregate.

Local verification passed all eight Raven parts, replayed 13 traces, and
rejected the directed mutant at step 1. All 27 animation tests and the
package and changed-line safety checks passed. Transport coverage is bounded
simulation. The independent aggregate gate is pending.

## Gekko gaps

This slice required no Gekko API additions. The replay observes Viko’s existing
animation API, and the renderer uses the same clamped progress calculation.
The Raven migration notes identify the dependency helper and old setup and
path-test scripts as duplicates between Emaki and Bukko. This checkout only
had the dependency helper.
