# Knowledge verification

Independent tests cover a diamond with a shared prerequisite, a known-topic cut hiding a missing dependency, error output preservation, Japanese demo mappings, literal shell-like input, and seek boundaries. `knowledge/public_check` imports the package and checks the public demo and compiler signatures. The existing host contract and planner tests also cover the sine sequence, historical context, and traversal error ordering.

On 2026-12-20, `MISE_OFFLINE=1 mise exec -- odin check knowledge/public_check -vet` exited 0. This checks the importing package but does not execute its assertions.

`MISE_OFFLINE=1 mise run test:knowledge` exited 1: the linker could not write `.raven/knowledge-test` in the sandbox. Odin reached linking after compiling the package tests, but none ran. `MISE_OFFLINE=1 mise run test` exited 1 when the Raven build could not write `.raven/raven`; the full suite did not complete. The command gate must rerun both commands with access to the configured build output. The broader acceptance cases in design.md remain unverified, including capacity limits, full-depth traversal, allocation behavior, and all diagnostics.

On 2026-12-20, independent coverage was extended for normalized alias collisions, duration overflow and unchanged output on failure, plus a caller-defined catalog through the imported public API. `MISE_OFFLINE=1 mise exec -- odin check knowledge/public_check -vet` exited 0; it type-checks but does not run the assertions. `MISE_OFFLINE=1 mise run test:knowledge` exited 1 at linking because the sandbox denied writing the Raven binary; no knowledge tests ran. `MISE_OFFLINE=1 mise run test` exited 1 at the lesson test linker for the same reason. The command gate must run both suites.
