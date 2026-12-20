import Std

-- The cuts lie on successive sides of the enclosing square.
def cuts (a b : Int) : (Int × Int) × (Int × Int) × (Int × Int) × (Int × Int) :=
  ((a,0), (a+b,a), (b,a+b), (0,b))

def difference (p q : Int × Int) : Int × Int := (q.1-p.1, q.2-p.2)
def cross (p q : Int × Int) : Int := p.1*q.2-p.2*q.1

def edges (a b : Int) : (Int × Int) × (Int × Int) × (Int × Int) × (Int × Int) :=
  let p := cuts a b
  (difference p.1 p.2.1, difference p.2.1 p.2.2.1,
   difference p.2.2.1 p.2.2.2, difference p.2.2.2 p.1)

def doubledArea (a b : Int) : Int :=
  let p := cuts a b
  cross p.1 p.2.1 + cross p.2.1 p.2.2.1 +
    cross p.2.2.1 p.2.2.2 + cross p.2.2.2 p.1

def lengthSq (v : Int × Int) : Int := v.1*v.1 + v.2*v.2
def dot (u v : Int × Int) : Int := u.1*v.1 + u.2*v.2

theorem edge_lengths (a b : Int) :
    let e := edges a b
    lengthSq e.1 = a*a+b*b ∧ lengthSq e.2.1 = a*a+b*b ∧
    lengthSq e.2.2.1 = a*a+b*b ∧ lengthSq e.2.2.2 = a*a+b*b := by
  have h₁ : a+b-a = b := by omega
  have h₂ : b-(a+b) = -a := by omega
  simp [edges, cuts, difference, lengthSq, h₁, h₂, Int.neg_mul, Int.mul_neg, Int.add_comm]

theorem edge_angles (a b : Int) :
    let e := edges a b
    dot e.1 e.2.1 = 0 ∧ dot e.2.1 e.2.2.1 = 0 ∧
    dot e.2.2.1 e.2.2.2 = 0 ∧ dot e.2.2.2 e.1 = 0 := by
  have h₁ : a+b-a = b := by omega
  have h₂ : b-(a+b) = -a := by omega
  simp only [edges, cuts, difference, dot, h₁, h₂, Int.sub_zero, Int.zero_sub, Int.neg_mul, Int.mul_neg, Int.neg_neg]
  have h : a*b = b*a := Int.mul_comm a b
  omega

-- Shoelace sum for P=(a,0), Q=(a+b,a), R=(b,a+b), S=(0,b).
theorem shoelace (a b : Int) :
    doubledArea a b =
      2*(a+b)*(a+b) - 4*a*b ∧
    doubledArea a b = 2*(a*a+b*b) := by
  simp only [doubledArea, cuts, cross, Int.mul_add, Int.add_mul, Int.mul_assoc, Int.mul_zero, Int.zero_mul, Int.sub_zero]
  have h : a*b = b*a := Int.mul_comm a b
  omega
