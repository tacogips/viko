# Viko

A seekable mathematical animation library for Odin dev-2026-12 and Gekko on macOS. Draw directly into an existing document view or capture frames offline. The first three scenes connect the unit circle to a sine wave, follow a tangent to a parabola, and refine a midpoint sum.

[Watch the 15-second example](docs/examples/math.mp4)

![Three frames from the example](docs/examples/frames.png)

## Build and render

Clone with submodules initialized. Use mise to install the pinned tools.

```sh
git submodule update --init
mise install
mise run build
.raven/viko all 150 | ffmpeg -f rawvideo -pix_fmt bgra -s 1280x720 -r 30 -i - -c:v libx264 -pix_fmt yuv420p math.mp4
```

Choose `sine`, `derivative`, `integral`, `shear` or `all`. For the matrix lesson and its prerequisites, run `.raven/viko "行列を説明して" 121 > .raven/matrix.bgra` (or use `Explain matrix`). The second argument is the frame count per scene, including both endpoints. FFmpeg is an optional external encoder. The library has no subprocess or video codec dependency.

## From a topic to an animated explanation

[Watch the sine lesson](docs/examples/sine.mp4) · [Watch a history diagram](docs/examples/history.mp4)

```sh
.raven/viko '正弦を説明して' 300 | ffmpeg -f rawvideo -pix_fmt bgra -s 1280x720 -r 30 -i - -c:v libx264 -pix_fmt yuv420p sine.mp4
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

For other disciplines pass your own topics, narration, formulas, visual IDs and typed edges to `knowledge.compile`. Connect a renderer to those IDs. `lesson.relations` draws a directed diagram of two to six topics with at most twelve links in author order. Chronology and influence links do not introduce mandatory prerequisites. Run the standalone renderer with `history 120` to see the French Revolution example.

## Embed

Import the animation directory and map the Odin collection `gekko` to the host's Gekko checkout. Bukko can use `-collection:gekko=vendor/emaki/odin/gekko` to share Emaki's pin. Call `animation.sample` inside a Gekko UI frame with a 16:9 slot in logical points. Supply a fresh Canvas with a window pointer, backing scale and writable label storage. Abort the frame if the call fails. Commit and pass the populated label prefix to scene_paint before resetting temporary memory. The renderer, timeline, allocator and window belong to the host. See [the standalone consumer](examples/render/main.odin).

Use `Plane`, `project` and `unproject` to convert between mathematical coordinates (y up) and screen coordinates (y down). The inverse is useful for scrubbing a curve from a pointer. Use `plot` with an Odin callback for parametric curves in the 1280 × 720 design space. Return false at breaks. Use `advance` for pause, play, seek and bounded millisecond ticks.

## Verification

`mise run prove` checks time clamping, monotonicity, a secant polynomial identity and the midpoint quadrature formula for x² on [0,3] in Lean. The proofs cover exact arithmetic. Odin tests separately compare floating-point areas against the formula for 2 through 64 rectangles. `mise run model` simulates a bounded transport in Quint and replays ITF traces against Odin. `mise run test:animation` checks the embedded frame, clipping and overflow boundaries. These checks cover transport and layout, not the mathematical truth of arbitrary authored lessons.

See [design references](docs/viko/references.md) and the [lesson compiler plan](docs/viko/design.md).

Pythagoras construction: `.raven/viko pythagoras 13 > .raven/proof.bgra`. For the prerequisite and construction together, use `.raven/viko "Explain Pythagorean theorem" 14 > .raven/lesson.bgra`.
