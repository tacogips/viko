# Viko

A seekable mathematical animation library for Odin dev-2026-12 and Gekko on macOS. Draw directly into an existing document view or capture frames offline. The first three scenes connect the unit circle to a sine wave, follow a tangent to a parabola, and refine a midpoint sum.

[Rendering design](docs/viko/rendering.md) · [Progress and handover](docs/viko/handover.md)

[Watch the 15-second example](docs/examples/math.mp4)

![Three frames from the example](docs/examples/frames.png)

## Build and render

Clone with submodules initialized. Use mise to install the pinned tools.

```sh
git submodule update --init
mise install
mise run build
out="$(mise exec -- raven home)"
"$out/viko" all 150 | ffmpeg -f rawvideo -pix_fmt bgra -s 1280x720 -r 30 -i - -c:v libx264 -pix_fmt yuv420p math.mp4
```

Choose `sine`, `derivative`, `integral`, `shear`, `pythagoras`, `taylor` or `all`. For Taylor directly use `"$out/viko" taylor 5 > "$out/taylor.bgra"`; for the full prerequisite lesson use `"$out/viko" "Explain Taylor series" 5 > "$out/taylor-lesson.bgra"`. For the matrix lesson and its prerequisites, run `"$out/viko" "行列を説明して" 121 > "$out/matrix.bgra"` (or use `Explain matrix`). The second argument is the frame count per scene, including both endpoints. FFmpeg is an optional external encoder. The library has no subprocess or video codec dependency.

## From a topic to an animated explanation

[Watch the sine lesson](docs/examples/sine.mp4) · [Watch a history diagram](docs/examples/history.mp4)

```sh
"$out/viko" '正弦を説明して' 300 | ffmpeg -f rawvideo -pix_fmt bgra -s 1280x720 -r 30 -i - -c:v libx264 -pix_fmt yuv420p sine.mp4
```

The example accepts a catalog name or alias and a small set of request forms such as `Explain derivative`, `微分を可視化して` and `積分について教えて`. Labels in the sample catalog are in English. This is deterministic lookup and planning. Arbitrary prose, image interpretation, LLM calls, audio narration and TeX typesetting are outside the current implementation.

```odin
storage: [16]knowledge.Step
plan, issue := lesson.explain("正弦を説明して", nil, storage[:])
if issue.code == .None {
    // Angle, function, then sine. Seek directly to the sine section.
    ok := lesson.sample(&canvas, plan, 2500)
    if !ok {ui.abort_frame(&window)}
}
```

The reverse knowledge tree follows Requires edges backward from the requested topic. The compiler emits shared prerequisites once in stable order. Known topics cut off whole branches. A missing topic or a cycle returns a diagnostic before writing the lesson. Steps borrow the caller's storage and catalog strings. `knowledge.cue_at` uses a half-open timeline. The renderer samples any requested moment without stepping through previous frames. The command rescales each complete lesson to the requested frame count.

For other disciplines pass your own topics, narration, formulas, visual IDs and typed edges to `knowledge.compile`. Connect a renderer to those IDs. `lesson.relations` draws a directed diagram of two to seven topics with at most twelve links in author order. Chronology and influence links do not introduce mandatory prerequisites. Run the standalone renderer with `history 120` to see the French Revolution example.

## Embed

Import the animation directory and map the Odin collection `gekko` to the host's Gekko checkout. Bukko can use `-collection:gekko=vendor/emaki/odin/gekko` to share Emaki's pin. Call `animation.sample` inside a Gekko UI frame with a 16:9 slot in logical points. Supply a fresh Canvas with a window pointer, backing scale and writable label storage. Abort the frame if the call fails. Commit and pass the populated label prefix to scene_paint before resetting temporary memory. The renderer, timeline, allocator and window belong to the host. See [the standalone consumer](examples/render/main.odin).

For example, embed the Taylor request in a host-owned Canvas and slot:

```odin
storage: [16]knowledge.Step
plan, issue := lesson.explain("Explain Taylor series", nil, storage[:])
if issue.code == .None {
    // canvas.slot is the host's 16:9 destination; 2500 is lesson time in ms.
    if !lesson.sample(&canvas, plan, 2500) {ui.abort_frame(&window)}
}
```

Use `Plane`, `project` and `unproject` to convert between mathematical coordinates (y up) and screen coordinates (y down). The inverse is useful for scrubbing a curve from a pointer. Use `plot` with an Odin callback for parametric curves in the 1280 × 720 design space. Return false at breaks. Use `advance` for pause, play, seek and bounded millisecond ticks.

## Verification

Build the project’s pinned Raven and install Veil once per machine before running the formal checks.

```sh
mise run build:raven
mise exec -- raven veil install
mise exec -- raven verify --list
mise run verify:formal
```

Output goes to the directory that `raven home` prints. In a checkout with old `.raven` links run `bin/raven builds unlink` once.
`mise run verify:formal` combines bootstrap and verification. Raven discovers all five
Lean proofs, simulates the transport model, and replays 12 seeded traces and one
directed trace against Odin. Veil visits all 1093 reachable states of the transport model.
The Lean proofs cover exact arithmetic. The transport replay exercises the production cursor,
running state, Pythagoras phase and Taylor degree.

`mise run --jobs 1 test` also runs package verification, offscreen renderer captures,
lesson and animation tests, and the exported Taylor numeric comparison.
See the [Raven migration inventory](docs/migration/ravendone-viko.md) for task coverage.

See [design references](docs/viko/references.md) and the [lesson compiler plan](docs/viko/design.md).

Pythagoras construction: `"$out/viko" pythagoras 13 > "$out/proof.bgra"`. For the prerequisite and construction together, use `"$out/viko" "Explain Pythagorean theorem" 14 > "$out/lesson.bgra"`.
