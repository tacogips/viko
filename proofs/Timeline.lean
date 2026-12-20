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

-- Adjacent positive cues partition their shared span at the boundary.
theorem adjacent_partition (start first second now : Nat)
    (_hfirst : 0 < first) (_hsecond : 0 < second)
    (hstart : start ≤ now) (hend : now < start + first + second) :
    (start ≤ now ∧ now < start + first) ∨
    (start + first ≤ now ∧ now < start + first + second) := by
  omega

theorem cue_local_bound (start duration now : Nat)
    (hstart : start ≤ now) (hend : now < start + duration) :
    now - start < duration := by
  omega
