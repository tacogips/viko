# Knowledge package review

**Decision — Changes required.** The workflow verification passed all five tests. Lookup differs from the reviewed catalog contract, and the five tests omit required acceptance cases.

## Findings

1. **Lookup collapses distinct catalog keys.** The helper at [knowledge.odin:14](../../knowledge/knowledge.odin#L14) uses Odin's Unicode-aware `strings.trim_space`. The [reviewed design](design.md#text-and-example-catalog) specifies ASCII whitespace trimming and an exact byte match after ASCII case folding. For example, `demo("　正弦　")` resolves to sine even though those U+3000 spaces should remain part of the key. A custom catalog with separate aliases `"旋律"` and `"　旋律　"` is also rejected as ambiguous. Use ASCII-only trimming for lookup keys, queries, and canonical ID validation, and cover both examples.
2. **Cycle and capacity behavior lack regression tests.** The active-node and output-capacity checks are present at [knowledge.odin:59](../../knowledge/knowledge.odin#L59) and [knowledge.odin:67](../../knowledge/knowledge.odin#L67). None of the five tests asserts a cycle or undersized output diagnostic. Cover a required cycle with its edge index, a cycle hidden by prior knowledge, unchanged output on failure, and an exact-size retry. The documented limits, full-depth traversal, and allocation behavior also remain unverified.
3. **The historical test leaves outgoing influence untested.** The target has only an incoming influence edge at [planner_test.odin:20](../../knowledge/planner_test.odin#L20), so the test would pass if traversal incorrectly followed outgoing influence edges. Exercise an outgoing influence edge or a contextual cycle, assert the exact ordered lesson, and inspect the authored relation kinds.

## Behavior reviewed

The iterative traversal follows Requires edges in declaration order, cuts at known IDs, and emits each reachable topic once after its prerequisites. It stages results before writing the caller's buffer. Positive durations and checked addition support direct binary-search seeking at half-open cue boundaries. Callers supply catalog and step storage, and the package has no clock, renderer, application window, subprocess, or code evaluation. All three requested Japanese and English demo targets are present. The design includes historical usage.

## Verification

- Riela command gate, `mise run test:knowledge` — exit **0**, all five tests passed. The complete log and exit code are in the accepted output for `verify-attempt-2-exec-10` in `.raven/workflow/artifacts/viko-math-session-1/runtime-snapshot.json`.
- Independent `MISE_OFFLINE=1 mise exec -- odin check knowledge/public_check -vet` — exit **0**. Odin checked the importing package without executing its assertions.
- Independent `MISE_OFFLINE=1 mise run test:knowledge` — exit **1**. The sandbox denied the linker write to the configured `.raven/knowledge-test` output. The command gate result supplies the runtime evidence.
