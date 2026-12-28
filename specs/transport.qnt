module transport {
  pure def scenePhase(c: int): int =
    if (c * 12 < 20) 0 else if (c * 12 < 50) 1
    else if (c * 12 < 80) 2 else if (c * 12 < 100) 3
    else if (c * 12 < 110) 4 else 5
  // Quarter boundaries for the ten-unit transport, independent of the renderer.
  pure def degreeAt(c: int): int =
    if (c * 4 < 10) 1 else if (c * 4 < 20) 3
    else if (c * 4 < 30) 5 else 7
  var degree: int
  var phase: int
  var cursor: int
  var running: bool
  var prior: int
  var priorRunning: bool
  var op: str
  var input: int
  action init = all {cursor' = 0, degree' = degreeAt(0), phase' = scenePhase(0), running' = false, prior' = 0, priorRunning' = false, op' = "init", input' = 0}
  action move(kind: str, x: int, destination: int, active: bool): bool = all {
    prior' = cursor, priorRunning' = running, input' = x, op' = kind,
    cursor' = destination, running' = active, phase' = scenePhase(destination), degree' = degreeAt(destination)
  }
  action seek(x: int): bool = move("seek", x, if (x > 10) 10 else x, running and x < 10)
  action play(x: int): bool = move("play", x, cursor, cursor < 10)
  action pause(x: int): bool = move("pause", x, cursor, false)
  action tick(x: int): bool = move("tick", x,
    if (running) (if (cursor + x > 10) 10 else cursor + x) else cursor,
    running and cursor + x < 10)
  action step = {
    nondet x = 0.to(12).oneOf()
    any {seek(x), play(x), pause(x), tick(x)}
  }

  // Deterministically exercise both directions, repeated seeks and a paused tick.
  run directedTest = init
    .then(tick(2))
    .then(seek(3))
    .then(seek(6))
    .then(seek(8))
    .then(seek(3))
    .then(seek(3))
    .then(seek(5))
    .then(seek(0))
    .then(play(0))
    .then(tick(12))
    .then(seek(12))
    .expect(safe)
  val stage1 = degree == 1
  val stage3 = degree == 3
  val stage5 = degree == 5
  val stage7 = degree == 7
  val backwardSeek = op == "seek" and cursor < prior
  val repeatedSeek = op == "seek" and cursor == prior
  val forwardStageSeek = op == "seek" and degreeAt(prior) < degree
  val backwardStageSeek = op == "seek" and degreeAt(prior) > degree
  val pausedTick = op == "tick" and not(priorRunning) and cursor == prior
  val endClamp = op == "seek" and input > 10 and cursor == 10
  val tickEndClamp = op == "tick" and priorRunning and prior + input > 10 and cursor == 10 and not(running)
  val safe = degree == degreeAt(cursor) and cursor >= 0 and cursor <= 10 and (cursor < 10 or not(running))
    and (op == "seek" or cursor >= prior)
    and (op != "pause" or (not(running) and cursor == prior))
    and (op != "seek" or cursor == (if (input <= 10) input else 10))
}
