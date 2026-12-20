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
  action step = {
    nondet x = 0.to(12).oneOf()
    all {
      prior' = cursor, priorRunning' = running, input' = x,
      any {
        all {op' = "seek", degree' = degreeAt(if (x > 10) 10 else x), phase' = scenePhase(if (x > 10) 10 else x), cursor' = if (x > 10) 10 else x, running' = (running and x < 10)},
        all {op' = "play", degree' = degreeAt(cursor), phase' = scenePhase(cursor), cursor' = cursor, running' = (cursor < 10)},
        all {op' = "pause", degree' = degreeAt(cursor), phase' = scenePhase(cursor), cursor' = cursor, running' = false},
        all {op' = "tick", degree' = degreeAt(if (running) (if (cursor+x > 10) 10 else cursor+x) else cursor), phase' = scenePhase(if (running) (if (cursor+x > 10) 10 else cursor+x) else cursor), cursor' = if (running) (if (cursor+x > 10) 10 else cursor+x) else cursor,
             running' = (running and cursor+x < 10)}
      }
    }
  }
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
