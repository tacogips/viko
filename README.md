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

Choose `sine`, `derivative`, `integral` or `all`. The second argument is the frame count per scene, including both endpoints. FFmpeg is an optional external encoder. The library has no subprocess or video codec dependency.

## Embed

Import the animation directory and map the Odin collection `gekko` to the host's Gekko checkout. Bukko can use `-collection:gekko=vendor/emaki/odin/gekko` to share Emaki's pin. Call `animation.sample` inside a Gekko UI frame with a 16:9 slot in logical points. Supply a fresh Canvas with a window pointer, backing scale and writable label storage. Abort the frame if the call fails. Commit and pass the populated label prefix to scene_paint before resetting temporary memory. The renderer, timeline, allocator and window belong to the host. See [the standalone consumer](examples/render/main.odin).

Use `plot` with an Odin callback for parametric curves in the 1280 × 720 design space. Return false at breaks. Use `advance` for pause, play, seek and bounded millisecond ticks.

## Verification

`mise run prove` checks time clamping and monotonicity in Lean. `mise run model` simulates a bounded transport in Quint and replays ITF traces against Odin. `mise run test:animation` checks the embedded frame, clipping and overflow boundaries. These checks cover transport and layout, not the mathematical truth of arbitrary authored lessons.

See [design references](docs/viko/references.md) and the [lesson compiler plan](docs/viko/design.md).
