Read docs/viko/brief.md first and comply with its boundaries. Implement the approved design with tests. Resolve outstanding findings from review.md or the preceding verify step.

Create source files and knowledge/public_check/main.odin if absent. A missing package or failing baseline is a reason to implement, not an endpoint. Keep helper routines package-private. Follow the canonical limits and failure order from design.md. Use short, readable procedures.

Keep temporary source copies under a private run directory from scripts/odin_paths.py. Exclude .raven, _apalache-out, workflow sessions and build products from copies at every depth. Keep verification evidence in the current checkout's prepared Raven output.
