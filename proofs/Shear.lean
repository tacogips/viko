import Std

abbrev Vec := Int × Int
abbrev Mat := Int × Int × Int × Int

def action (m : Mat) (v : Vec) : Vec :=
  (m.1 * v.1 + m.2.1 * v.2, m.2.2.1 * v.1 + m.2.2.2 * v.2)

def scale (n : Int) (v : Vec) : Vec := (n * v.1, n * v.2)
def add (u v : Vec) : Vec := (u.1 + v.1, u.2 + v.2)
def e1 : Vec := (1, 0)
def e2 : Vec := (0, 1)
def identity : Mat := (1, 0, 0, 1)
def shear : Mat := (1, 1, 0, 1)

theorem basis_decomposition (a b c d x y : Int) :
    action (a,b,c,d) (x,y) = add (scale x (action (a,b,c,d) e1)) (scale y (action (a,b,c,d) e2)) := by
  simp [action, add, scale, e1, e2, Int.mul_comm]

theorem identity_formula (x y : Int) : action identity (x,y) = (x,y) := by simp [action, identity]
theorem shear_formula (x y : Int) : action shear (x,y) = (x+y,y) := by simp [action, shear]
theorem endpoint_basis : action identity e1 = (1,0) ∧ action identity e2 = (0,1) ∧ action shear e1 = (1,0) ∧ action shear e2 = (1,1) := by decide
theorem endpoint_values : action identity (2,2) = (2,2) ∧ action shear (2,2) = (4,2) := by decide

theorem endpoint_sums :
    add (scale 2 (action identity e1)) (scale 2 (action identity e2)) = (2,2) ∧
    add (scale 2 (action shear e1)) (scale 2 (action shear e2)) = (4,2) := by decide

-- Denominator-cleared shaft and its two equally backed, opposite wings.
def dot (u v : Vec) : Int := u.1 * v.1 + u.2 * v.2
def cross (u v : Vec) : Int := u.1 * v.2 - u.2 * v.1

theorem wing_symmetry_direction (p q : Int) (hp : 0 ≤ p) (_hpq : p ≤ q) (hq : 0 < q) :
    let d : Vec := (q+p, -q)
    let left : Vec := (-(q+p)-(q+p)+q, q+q+(q+p))
    let right : Vec := (-(q+p)-(q+p)-q, q+q-(q+p))
    dot d left = dot d right ∧ dot d left < 0 ∧
    cross d left = -cross d right ∧ 0 < cross d left := by
  dsimp [dot, cross]
  have h1 : 0 ≤ (q+p)*p := Int.mul_nonneg (by omega) hp
  have h3 : 0 ≤ (q+p)*q := Int.mul_nonneg (by omega) (by omega)
  have h2 : 0 < q*q := Int.mul_pos hq hq
  simp only [Int.mul_add, Int.add_mul, Int.mul_sub, Int.mul_neg, Int.neg_mul] at *
  have h4 : p*q = q*p := Int.mul_comm p q
  omega
