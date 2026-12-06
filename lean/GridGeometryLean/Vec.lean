import Mathlib

/-! Vector primitives of `src/utils.jl` and `src/rotation_matrices.jl` on `ℝ × ℝ`. -/

namespace GG

abbrev P2 := ℝ × ℝ

-- models `cross2(u, v)`, src/utils.jl
def cross2 (u v : P2) : ℝ := u.1 * v.2 - u.2 * v.1

-- models `cross2(a, b, c)`, src/utils.jl
def cross3 (a b c : P2) : ℝ := (b.1 - a.1) * (c.2 - a.2) - (b.2 - a.2) * (c.1 - a.1)

-- models the clockwise rotation `rotation_matrix(sinθ, cosθ)`, src/rotation_matrices.jl
def rot (s c : ℝ) (v : P2) : P2 := (c * v.1 + s * v.2, -s * v.1 + c * v.2)

theorem cross3_eq (a b c : P2) : cross3 a b c = cross2 (b - a) (c - a) := by
  simp [cross2, cross3]

theorem cross2_antisymm (u v : P2) : cross2 u v = -cross2 v u := by
  simp [cross2]; ring

theorem cross3_translate (a b c t : P2) :
    cross3 (a + t) (b + t) (c + t) = cross3 a b c := by
  simp [cross3]

theorem cross3_affine (a b : P2) (p q : P2) (θ : ℝ) :
    cross3 a b (θ • p + (1 - θ) • q) = θ * cross3 a b p + (1 - θ) * cross3 a b q := by
  simp [cross3]; ring

theorem cross2_rot {s c : ℝ} (h : s ^ 2 + c ^ 2 = 1) (u v : P2) :
    cross2 (rot s c u) (rot s c v) = cross2 u v := by
  simp [cross2, rot]
  linear_combination (u.1 * v.2 - u.2 * v.1) * h

theorem normSq_rot {s c : ℝ} (h : s ^ 2 + c ^ 2 = 1) (v : P2) :
    (rot s c v).1 ^ 2 + (rot s c v).2 ^ 2 = v.1 ^ 2 + v.2 ^ 2 := by
  simp [rot]
  linear_combination (v.1 ^ 2 + v.2 ^ 2) * h

end GG
