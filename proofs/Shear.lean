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
