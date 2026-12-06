import GridGeometryLean.Vec
import Mathlib

/-! The area and perimeter formulas of `src/areas.jl`, in exact arithmetic.

`muladd(a, b, c)` is `a * b + c` over `ℝ`. The hexagon is centered at the origin with
`θ = 0`; translating it leaves every `cross3` unchanged (`cross3_translate`), and rotating
it leaves every `cross2` and length unchanged (`cross2_rot`, `normSq_rot`). -/

namespace GG

open Real

-- models vertex `k + 1` of `Hexagon(center, radius)` with `center = (0, 0)` and `θ = 0`,
-- src/polygons.jl
noncomputable def hexV (r : ℝ) (k : ℕ) : P2 := (r * cos (k * π / 3), r * sin (k * π / 3))

-- models `distance(p1, p2)`, src/points.jl
noncomputable def dist2 (a b : P2) : ℝ := √((b.1 - a.1) ^ 2 + (b.2 - a.2) ^ 2)

/-- The `muladd` form in `area(::Triangle)` is half the absolute `cross3` of its vertices. -/
theorem tri_area_eq (x1 y1 x2 y2 x3 y3 : ℝ) :
    |x1 * (y2 - y3) + (x2 * (y3 - y1) + x3 * (y1 - y2))| / 2 =
      |cross3 (x1, y1) (x2, y2) (x3, y3)| / 2 := by
  congr 2
  simp only [cross3]
  ring

/-- Each triangle of the fan from the center to consecutive vertices has the same signed
area, `r² sin(π/3) / 2`. -/
theorem hex_fan_term (r : ℝ) (k : ℕ) :
    cross3 0 (hexV r k) (hexV r (k + 1)) = r ^ 2 * (√3 / 2) := by
  simp only [hexV, cross3, Prod.fst_zero, Prod.snd_zero, sub_zero]
  have h : ((k + 1 : ℕ) : ℝ) * π / 3 = k * π / 3 + π / 3 := by push_cast; ring
  rw [h, cos_add, sin_add, cos_pi_div_three, sin_pi_div_three]
  linear_combination (r ^ 2 * (√3 / 2)) * sin_sq_add_cos_sq ((k : ℝ) * π / 3)

/-- The fan of six triangles at angles `kπ/3` gives `area(::Hexagon)`. -/
theorem hex_area (r : ℝ) :
    ∑ k ∈ Finset.range 6, cross3 0 (hexV r k) (hexV r (k + 1)) / 2 = 3 * √3 / 2 * r ^ 2 := by
  simp only [hex_fan_term, Finset.sum_const, Finset.card_range, nsmul_eq_mul]
  push_cast
  ring

/-- Every side of the hexagon has length `r`, so `perimeter(::Hexagon)` is `6r`. -/
theorem hex_side {r : ℝ} (hr : 0 ≤ r) (k : ℕ) : dist2 (hexV r k) (hexV r (k + 1)) = r := by
  simp only [dist2, hexV]
  have h : ((k + 1 : ℕ) : ℝ) * π / 3 = k * π / 3 + π / 3 := by push_cast; ring
  rw [h, cos_add, sin_add, cos_pi_div_three, sin_pi_div_three]
  have h3 : √3 ^ 2 = 3 := Real.sq_sqrt (by norm_num)
  rw [show (r * (cos (k * π / 3) * (1 / 2) - sin (k * π / 3) * (√3 / 2)) -
        r * cos (k * π / 3)) ^ 2 +
      (r * (sin (k * π / 3) * (1 / 2) + cos (k * π / 3) * (√3 / 2)) -
        r * sin (k * π / 3)) ^ 2 = r ^ 2 by
    linear_combination (r ^ 2 * (sin (k * π / 3) ^ 2 + cos (k * π / 3) ^ 2) / 4) * h3 +
      r ^ 2 * sin_sq_add_cos_sq ((k : ℝ) * π / 3)]
  exact Real.sqrt_sq hr

/-- The slanted leg of `Trapezoid(origin, h, l1, l2)` joins `origin + (l1, 0)` to
`origin + (l2, h)`; its length is the last term of `perimeter(::Trapezoid)`. -/
theorem trapezoid_slant (l1 l2 h : ℝ) : dist2 (l1, 0) (l2, h) = √(h ^ 2 + (l1 - l2) ^ 2) := by
  simp only [dist2]
  congr 1
  ring

/-- Ramanujan's approximation in `perimeter(::Ellipse)` is exact for a circle. -/
theorem ramanujan_circle (a : ℝ) (ha : 0 ≤ a) :
    π * (3 * (a + a) - √((3 * a + a) * (a + 3 * a))) = 2 * π * a := by
  rw [show (3 * a + a) * (a + 3 * a) = (4 * a) ^ 2 by ring,
    Real.sqrt_sq (by linarith)]
  ring

end GG
