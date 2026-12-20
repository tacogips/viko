# Rendering a lesson at an arbitrary time

This document describes the shipped design at `a12376e`. The [compiler design](design.md)
covers the graph in more detail. [The handover](handover.md) records what was run.

## Contract between the host and the lesson

1. The host supplies a catalog, a topic request, known topics and storage for the
   plan. The [compiler](../../knowledge/knowledge.odin) resolves an alias and walks
   the prerequisite edges backwards. It orders shared prerequisites once and
   stops at known branches. It reports an issue for an invalid request or
   insufficient storage. Keep the catalog, borrowed strings and step storage
   alive throughout playback.
2. The [lesson package](../../lesson/lesson.odin) maps a time to a step and its
   local time. A cue can be sampled without drawing the preceding frames.
   The same input at a repeated timestamp must yield the same picture.
   The planner accepts a bounded set of English and Japanese request forms.
   It does not generate arbitrary animations from prose.
3. The caller supplies a canvas in its active frame. The
   [scene dispatcher](../../animation/scene.odin) draws in the destination slot.
   The host owns the viewport, clipping, scale, playback clock and frame
   lifetime. Abort the frame on a failed sample. Gekko owns Metal and the
   window. The [offline renderer](../../examples/render) is a second consumer
   that emits BGRA frames.
4. When integrating with Bukko, share the Gekko checkout exposed by Emaki.
   Test a seek after document navigation, a resized slot, cancellation on
   document close and two independent lessons in one window before claiming
   reader integration. Do not create a second GPU device in the lesson.

## Scene contracts

| Scene | What changes with time | Independent evidence |
| --- | --- | --- |
| Sine | A point on the unit circle and its projection onto a wave | [Calculus](../../proofs/Calculus.lean) and scene samples |
| Derivative | A tangent tracks a point on a parabola | Numerical samples and the calculus proof |
| Integral | Successively refined midpoint sums | Samples at cue boundaries |
| Shear | The transformed grid and basis vectors move together | [Shear](../../proofs/Shear.lean) and embedded capture checks |
| Pythagoras | Four congruent corner triangles surround a square formed by two triangles | [Squared lengths, perpendicularity and area partition](../../proofs/Pythagoras.lean) |
| Taylor | Degrees 1, 3, 5 and 7 add successive signed terms around zero | [Exact coefficient identities](../../proofs/Taylor.lean), independent numeric and pixel checks |

The Pythagorean drawing submits six ordered triangles to Gekko. A triangle
partition replaces the old strip approximation. The algebra verifies the
partition. Clipping, ordering and seam behavior still require rendered checks.

For Taylor, the polynomial is the prefix of
`x − x³/6 + x⁵/120 − x⁷/5040` through the active degree. The
[sampler](../../animation/taylor.odin) exposes the current partial sum and
the new term. The overlay compares the curve to sine. The Lean statements
reason about exact arithmetic. The Python reference checks floating-point
samples independently. Neither establishes the accuracy of an arbitrary
series or rules out image regressions.

## How to extend it

Register the topic, aliases, prerequisite edges and visual ID. Provide a
time-indexed sampler and a renderer in the appropriate package. A historical
sequence can use the [typed relation renderer](../../lesson/relations.odin).
A new discipline needs its own subject-specific renderer and fixtures.
Keep graph traversal independent of GPU state. Verify the mathematics in
Lean and model discontinuities, backward seeking and completion in
[Quint](../../specs/transport.qnt). Replay the traces through Odin. Compare
direct playback with sampling inside a translated and clipped host canvas.
