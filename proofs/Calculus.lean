import Std

-- For f(x) = x² the slope of a secant is 2x + h for nonzero h.
-- After clearing the denominator this is an exact polynomial identity.
theorem secant_identity (x h : Int) :
    (x + h)^2 - x^2 = h * (2*x + h) := by
  grind

def oddSquares : Nat → Nat
  | 0 => 0
  | n+1 => oddSquares n + (2*n+1)^2

theorem odd_squares_identity (n : Nat) :
    3 * oddSquares n + n = 4*n^3 := by
  induction n with
  | zero => rfl
  | succ n ih =>
    rw [oddSquares]
    grind

-- Each rectangle uses width 3/n and midpoint 3(2i+1)/(2n).
-- For n>0 multiply the midpoint area and 9 by 4n³. The error is 9n
-- in those units, i.e. 9/(4n²) in the original coordinates.
theorem midpoint_area (n : Nat) :
    27 * oddSquares n + 9*n = 9 * (4*n^3) := by
  have h := odd_squares_identity n
  omega
