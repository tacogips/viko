module transport {
  var cursor: int
  var running: bool
  var prior: int
  var op: str
  var input: int
  action init = all {cursor' = 0, running' = false, prior' = 0, op' = "init", input' = 0}
  action step = {
    nondet x = 0.to(12).oneOf()
    all {
      prior' = cursor, input' = x,
      any {
        all {op' = "seek", cursor' = if (x > 10) 10 else x, running' = (running and x < 10)},
        all {op' = "play", cursor' = cursor, running' = (cursor < 10)},
        all {op' = "pause", cursor' = cursor, running' = false},
        all {op' = "tick", cursor' = if (running) (if (cursor+x > 10) 10 else cursor+x) else cursor,
             running' = (running and cursor+x < 10)}
      }
    }
  }
  val safe = cursor >= 0 and cursor <= 10 and (cursor < 10 or not(running))
    and (op == "seek" or cursor >= prior)
    and (op != "pause" or (not(running) and cursor == prior))
    and (op != "seek" or cursor == (if (input <= 10) input else 10))
}
