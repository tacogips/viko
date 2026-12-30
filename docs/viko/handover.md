# Viko handover · 2026-12-21

**Paused on main after the Taylor lesson.** The last feature commit is
`a12376e`. There is no pending feature run to resume. The next operator can
start from a clean recursive checkout. See the [current design](rendering.md)
and the [original design](design.md).

## Landed and checked

| Anchor | Result |
| --- | --- |
| `cb17787`, `024a04f` | Catalog validation, prerequisite traversal, lesson storage bounds and independent seeks |
| `5b41a43`, `7a38e0a` | Matrix shear lesson and host-owned rendering checks |
| `76fea14`, `8038b21` | Pythagorean area dissection and six native triangles. [Watch 13 seconds](../examples/pythagoras.mp4) |
| `a12376e` | Taylor lesson, bilingual request aliases, term sampling and native capture tests. [Watch 12 seconds](../examples/taylor.mp4) |

The integrated `mise run --jobs 1 test` passed on macOS. Three Odin suites
finished 31, 27 and 29 tests. The independent numeric check compared 24
Taylor samples. The suite ran Lean proofs, checked the Quint transport model,
replayed 13 traces and captured the renderer, including rejection of an unknown
request. The two MP4 examples are 1280 × 720 at 30 fps, 390 and 360 frames.
Generated logs and intermediates stay under the resolved Raven build directory.

## Reproduce

```sh
git submodule update --init --recursive
mise install
mise run --jobs 1 test
mise run build
out="$(mise exec -- raven home)"
"$out/viko" taylor 360 | ffmpeg -v error -f rawvideo -pix_fmt bgra -s 1280x720 -r 30 -i - -c:v libx264 -pix_fmt yuv420p "$out/taylor.mp4"
riela workflow validate viko-math --workflow-definition-dir .riela/workflows
```

The pins at the checkpoint are Gekko `aa06a03` and Raven `fbc2ff1`.
Use the pinned versions for reproduction. FFmpeg is only used to encode
the preview. For a compiled lesson with prerequisites try the request
`Explain Taylor series` in place of the direct scene ID.

## Resume when requested

1. Verify the public host API inside an actual Bukko document. The existing
   embedded tests exercise a host fixture. Reader navigation, lifecycle and
   persisted playback still require application-level evidence.
2. Keep mathematics first. Pick a new topic with an independently checkable
   value, add the prerequisite graph and test the scene at arbitrary times.
   The history diagram is an example of typed relations. Broader physics,
   biology, computing and history lesson libraries remain open.
3. Use the checked-in `viko-math` workflow. Astra 6.3 drafts the first design,
   Neon checks design and implementation, Sonnet revises and implements.
   Use medium effort. Require a successful command gate and a fresh explicit
   approval before merging any new feature.
