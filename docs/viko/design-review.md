# Viko design review

**Decision — Approved for implementation.**

## Prior findings

- Traversal now stops at the first fault encountered in depth-first order. The mixed-fault acceptance case specifies which diagnostic wins in each branch order and checks that both failures return a zero lesson and preserve all output sentinels.
- The design makes every slice returned from the built-in catalog immutable by caller contract, including nested aliases and slices reachable through emitted topics. Separate output buffers support independent calls.
- The coordinator completed the offline reference review. Manim's `Scene.next_section` and timed `Scene.play` provide context for Viko's visual IDs and explicit cue intervals. The Math-To-Manim reverse tree design describes recursive prerequisite discovery and foundations-first sequencing. Viko encodes those prerequisites as authored, inspectable edges. I checked both local snapshots as text. The final paragraph of `design.md` still describes the reference review as pending. The current status is recorded in the [reference review](references.md).

## Feasibility and coverage

- An explicit stack can traverse the required graph after cuts at known topics. Active nodes detect cycles, finished nodes deduplicate shared prerequisites, and edge declaration order determines sibling order. Bounded scratch can stage topic indices and checked durations until traversal and capacity checks succeed, preserving the caller's buffer on failure.
- The API covers caller-defined catalogs, Japanese and English input, the three demo visual IDs, and complete lessons with narration, formula, cue, and duration. Checked positive durations give strictly increasing start times, so binary search can select a cue and its local offset directly. The host owns its renderer and storage.
- The historical example exercises mandatory prerequisites, chronology, and influence. All three relationships remain inspectable, and only mandatory prerequisites affect lesson order. The acceptance cases cover known-topic cuts, diamonds, missing topics, cycles, seek boundaries, and failure atomicity.

## Verification

- `MISE_OFFLINE=1 mise run test:knowledge` exited **1**. Preparation completed and Odin reported that the `knowledge/` package directory was absent. No package tests ran during this design review.
