import Std

def elapsed (now start duration : Nat) := min (now - start) duration

theorem bounded (now start duration : Nat) : elapsed now start duration ≤ duration := by
  unfold elapsed
  omega

theorem before_start (now start duration : Nat) (h : now ≤ start) :
    elapsed now start duration = 0 := by
  unfold elapsed
  omega

theorem finished (now start duration : Nat) (h : start + duration ≤ now) :
    elapsed now start duration = duration := by
  unfold elapsed
  omega

theorem monotone (a b start duration : Nat) (h : a ≤ b) :
    elapsed a start duration ≤ elapsed b start duration := by
  unfold elapsed
  omega
