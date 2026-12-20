import Std

-- Numerators of the odd terms, expressed over denominators 1, 6,
-- 120 and 5040. Clearing denominators proves the recurrence for any
-- rational input a/b with b nonzero, without a claim about native sin.
def term1 (a : Int) : Int := a
def term3 (a : Int) : Int := -(a^3)
def term5 (a : Int) : Int := a^5
def term7 (a : Int) : Int := -(a^7)

theorem recurrence_three (a : Int) : term3 a = -term1 a * a^2 := by
  simp [term1, term3, Int.pow_succ, Int.mul_assoc, Int.neg_mul]

theorem recurrence_five (a : Int) : term5 a = -term3 a * a^2 := by
  simp [term3, term5, Int.pow_succ, Int.mul_assoc]

theorem recurrence_seven (a : Int) : term7 a = -term5 a * a^2 := by
  simp [term5, term7, Int.pow_succ, Int.mul_assoc, Int.neg_mul]

theorem factorial_denominators : 6 = 2 * 3 ∧ 120 = 6 * 4 * 5 ∧ 5040 = 120 * 6 * 7 := by decide

-- For x = a/b the term denominators are b, 6*b³, 120*b⁵,
-- and 5040*b⁷. These identities clear the denominators in the
-- recurrence T_d = -T_(d-2)*x²/((d-1)*d).
theorem rational_recurrence (a b : Int) :
    term3 a * (b * b^2 * 2 * 3) =
      -term1 a * a^2 * (6 * b^3) ∧
    term5 a * (6 * b^3 * b^2 * 4 * 5) =
      -term3 a * a^2 * (120 * b^5) ∧
    term7 a * (120 * b^5 * b^2 * 6 * 7) =
      -term5 a * a^2 * (5040 * b^7) := by
  simp [term1, term3, term5, term7]
  grind

theorem partial_sum_one (a : Int) : term1 a = a := by
  rfl

theorem partial_sum_three (a b : Int) :
    6 * term1 a * b^2 + term3 a = 6*a*b^2 - a^3 := by
  simp [term1, term3]
  grind

theorem partial_sum_five (a b : Int) :
    120 * term1 a * b^4 + 20 * term3 a * b^2 + term5 a =
      120*a*b^4 - 20*a^3*b^2 + a^5 := by
  simp [term1, term3, term5]
  grind

-- Partial sum numerator at the common denominator 5040*b^7.
theorem partial_sum (a b : Int) :
    (5040 * term1 a * b^6 + 840 * term3 a * b^4 +
      42 * term5 a * b^2 + term7 a) =
    5040*a*b^6 - 840*a^3*b^4 + 42*a^5*b^2 - a^7 := by
  simp [term1, term3, term5, term7]
  grind
