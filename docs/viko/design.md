# Headless lesson compiler

Proposed contract for review. Bukko supplies a topic request and can seek to any cue with a lesson-relative time. The same planner accepts catalogs for mathematics, physics, biology, computer science, other sciences and history. Only the example catalog knows mathematical vocabulary.

Keep one portable Odin package in `knowledge/` with private helpers and only Odin core imports. The host maps visual IDs to its own Gekko scenes and owns all storage. Compilation needs no clock, window, renderer, filesystem, network or subprocess. Text, formulas and visual IDs are inert data. Never evaluate expressions, shell input or generated code.

## Public surface

Proposed Odin signatures, with durations in integer milliseconds.

```odin
math_catalog :: proc() -> Catalog
lookup       :: proc(catalog: Catalog, text: string) -> (id: string, err: Issue)
plan         :: proc(catalog: Catalog, target: string, known: []string, out: []Step) -> (lesson: Lesson, err: Issue)
compile      :: proc(catalog: Catalog, text: string, known: []string, out: []Step) -> (lesson: Lesson, err: Issue)
cue_at       :: proc(lesson: Lesson, time_ms: i64) -> (step: Step, local_ms: i64, ok: bool)
demo         :: proc(text: string) -> (cue: string, ok: bool)
```

| Public value | Fields and meaning |
| --- | --- |
| Catalog | `topics: []Topic`, `edges: []Edge`, both in author order |
| Topic | `id: string`, `aliases: []string`, `narration, formula, visual_id: string`, `duration_ms: i64` |
| Edge | `from, to: string` and `kind: Relation` with values `.Requires`, `.Precedes`, `.Influences` |
| Step | `topic: Topic` and `start_ms: i64`. The topic carries the complete cue and text. |
| Lesson | `target: string`, `steps: []Step` and `total_ms: i64` |
| Issue | `code: Code`, `id, related: string` and zero-based `edge_index: int` when applicable, otherwise −1. The zero code means success. |

Callers can inspect every edge directly, including links to skipped topics. A requires B means B must be taught before A. A precedes B records chronological order. A influences B records influence from A to B. Neither contextual relation schedules a step, even when it closes a loop. Repeated edges are visible and harmless.

The host provides writable, non-overlapping step storage, conveniently one slot per topic. Compilation uses bounded local scratch and performs no heap allocation. On success the lesson borrows the written prefix of `out`. Keep that prefix and all catalog data alive and unchanged through the last read. Retain the target ID from the catalog so query and known inputs may be released on return. Diagnostics may borrow input strings. No release procedure or shared mutable cache is needed.

`math_catalog()` returns views of shared program-lifetime data. Callers must treat every returned slice and its backing storage as immutable, including `Catalog.topics`, `Catalog.edges` and every nested `Topic.aliases`. This contract also applies to any views or topic copies derived from them, including topics carried in returned steps. Odin slices permit writes, so concurrent calls rely on callers honoring this contract and supplying separate output buffers.

## Text and example catalog

`compile` resolves one topic with `lookup`, then calls `plan`. Trim outer ASCII whitespace and fold ASCII A–Z to lowercase on both query and lookup keys. Match the entire resulting byte string against IDs and aliases. IDs themselves must be nonempty, trimmed and ASCII-lowercased. References and known IDs use exact canonical spelling. Repeated keys on one topic are fine. Blank queries and unmatched phrases return `.UnknownText`. No tokenization, fuzzy matching, Unicode normalization, translation or free-form lesson generation. Authors can register complete phrases as aliases. Lookup language does not change authored narration.

Example content, with each ID also serving as its visual ID. The requires column gives edge order.

| ID | Additional aliases | Requires | Narration | Formula | ms |
| --- | --- | --- | --- | --- | ---: |
| angle | 角度 | — | Measure a turn in radians. | θ = s/r | 1000 |
| function | 関数 | — | Map each input to one output. | y = f(x) | 1000 |
| sine | 正弦, sin | angle, function | Read the vertical coordinate on the unit circle. | y = sin θ | 2000 |
| limit | 極限 | function | Follow the output as the input approaches a point. | limₓ→ₐ f(x) | 1500 |
| derivative | 微分 | limit | Take the limit of secant slopes. | limₕ→₀ (f(x+h)−f(x))/h | 2500 |
| integral | 積分 | limit | Refine a sum of signed areas. | ∫ₐᵇ f(x) dx | 2500 |

`demo` uses the same lookup and planning rules with built-in storage on the stack and no known topics. Return the final topic's static visual ID only for sine, derivative or integral. For any other target or failure return `("", false)`. Never return a prerequisite or a slice into local storage.

## Planning invariant and limits

For a valid target, follow only outgoing Requires edges, cutting every branch at a known ID. **Each remaining reachable topic appears exactly once, after all its uncut prerequisites.** A foundation has no outgoing Requires edges and is emitted. A known topic is omitted, including a known target, which yields a successful empty lesson. Unreachable topics never appear.

1. Validate catalog structure. Resolve the target and check known IDs. Use topic indices for a local known mask, visit marks, explicit traversal stack and ordered result indices.
2. Begin at the target. Skip known or finished nodes. Mark each newly entered node active. Each stack frame resumes at the next edge in catalog order. Resolve only required children during traversal. An active child identifies a cycle on the current path.
3. After all required children finish, check the duration addition, append the node index to the local result and mark it finished. The active marks describe exactly the stack. Every appended child therefore precedes its parent, and a finished node cannot be appended again. Shared children retain their first encounter position. No map iteration or chronological sort affects order.
4. Check output capacity before writing any steps. Copy the ordered topics into the prefix with consecutive start times beginning at zero. Return the checked sum as total duration.

Initial bounds are 256 topics, 1024 edges, 256 known entries, 16 aliases per topic and 256 bytes per raw lookup key or query. These are design choices for small authored lessons. Reject excess before traversal, without truncation. Narration and formula are borrowed without copying. A simple linear scan per visited node costs at most 256 passes over the edges. Linear endpoint lookup adds at most 256 ID comparisons per edge. Key collision checks may be quadratic in key count. Use a fixed array of indices for traversal, never recursive calls proportional to input depth. Revisit indexing if larger catalogs are needed.

## Failure and seek policy

Return a zero lesson and leave output untouched on any error. Run the validation, resolution, traversal and capacity checks in the following order. Within validation use declaration order for each check. During traversal, stop at the first error encountered in the depth-first walk.

- `.LimitExceeded` for size violations. Then `.InvalidTopic` for invalid IDs, blank aliases, blank narration or visual ID, or nonpositive duration. Formula may be empty. Reject duplicate IDs before checking cross-topic normalized key collisions (`.DuplicateID`, `.AmbiguousKey`).
- `.InvalidEdge` for an unknown relation or blank endpoint. Contextual endpoints must exist (`.MissingTopic`). Defer Requires destination resolution until traversing that edge so incomplete unrelated branches and dependencies below known nodes do not block a lesson. Require every edge source to exist.
- `.UnknownText` for failed lookup or `.MissingTopic` for a missing direct target or unrecognized prior-knowledge ID. Duplicate known entries are idempotent. Standalone lookup stops after structural validation and text resolution.
- When following a Requires edge, return `.MissingTopic` for an absent destination or `.Cycle` for an active destination. Report the source as `id`, the destination as `related` and the original edge index. A self-loop is a cycle. When finishing a topic, check its addition against the maximum signed 64-bit total before adding. On overflow return `.DurationOverflow` with that topic's ID, empty `related` and `edge_index = -1`. An overflow encountered while finishing one branch takes precedence over a missing prerequisite or cycle in a later branch.
- `.OutputTooSmall` if fewer slots than emitted steps are available. Retry with one slot per catalog topic.

For a successful nonempty lesson, binary search for the last start at or before the supplied time. Each step owns the half-open interval from its start to the next start or total. Return the step and time minus its start. Negative times, times at or past total and empty lessons yield a zero step, zero offset and false. Seeking is read-only, allocation-free and independent of previous calls.

## Historical usage

For a lesson on the French Revolution, supply these topics with empty formulas and 1000 ms each. Use the IDs as visual IDs.

| ID | Narration |
| --- | --- |
| estates | Identify the three estates. |
| assembly | Explain who formed the National Assembly. |
| bastille | Locate the storming of the Bastille on the timeline. |
| enlightenment | Introduce Enlightenment ideas about government. |

Declare `assembly Requires estates`, `assembly Precedes bastille` and `enlightenment Influences assembly`. With this catalog named `history`, an Odin caller can use the following sequence inside a procedure.

```odin
storage: [4]knowledge.Step
lesson, issue := knowledge.compile(history, "assembly", nil, storage[:])
if issue.code == .None {
    step, offset, ok := knowledge.cue_at(lesson, 1250)
    assert(ok && step.topic.visual_id == "assembly" && offset == 250)
}
```

Only estates and assembly play. Inspect `history.edges` for the other two relationships. Supplying estates as known moves assembly to time zero.

## Acceptance tests

Run `mise run test:knowledge` after implementation. Exercise exported names from an importing package as well as package tests.

- Check all three English IDs and 正弦, 微分, 積分 through demo and compile. Verify trimmed mixed case, aliases, blank and ambiguous keys, an unsupported demo foundation, and literal shell-like text. Assert exact topic fields and durations, including sine starting at 2000 ms.
- For A requiring B then C, both requiring D, expect D, B, C, A. Reverse the two root edges and expect D, C, B, A. Repeat with reordered topic storage, duplicate edges, known D, known B and known A. Verify a cut hides a missing descendant or cycle.
- Test a foundation, missing target, missing child, self-loop, longer cycle, disconnected cycle and exact diagnostics. Confirm the historical sequence above, all three inspectable edges, and unchanged scheduling with a contextual cycle.
- Seek backward and forward through zero, every boundary and the preceding millisecond, total, negative time and empty output. Verify offsets and identical repeated results.
- Exercise each limit at and above capacity, a full-depth chain, invalid metadata, exact maximum duration and overflow by one. Check sentinel output on failure, exact-size retry, independent output buffers and zero heap allocations.
- Give target `a` two required children `b` and `c`. Declare the edges in order `a Requires b`, `a Requires c`, `b Requires d`, `c Requires missing`. Set `d` to the maximum signed 64-bit duration and the other topics to 1 ms. With no known topics and ample sentinel-filled output, expect `.DurationOverflow` with `id = "b"`, empty `related` and `edge_index = -1`. Swap the first two edges and expect `.MissingTopic` with `id = "c"`, `related = "missing"` and `edge_index = 3`. Both calls must return the zero lesson and preserve every sentinel.

## Reference scope

The local [reference notes](references.md) informed these design decisions.

- **ManimCommunity/manim.** The notes describe scenes and time-dependent mathematical objects. Each lesson step therefore carries a visual ID and a duration, and `cue_at` supplies the host with the cue and its local offset for any lesson-relative time. The host maps the cue to its scene and can sample it directly without replaying earlier cues.
- **HarleyCoops/Math-To-Manim.** The notes describe working backward from the target and teaching from foundations. The planner uses a catalog with inspectable Requires edges, cuts the walk at known IDs and emits each shared prerequisite once in foundations-first order. Catalog authoring supplies the relationships. Lookup and validation feed sequencing, which returns inert cue data for the host.

The coordinator completed the offline reference review using the local source snapshots. See [reference notes](references.md) and [design review](design-review.md).
