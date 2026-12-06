import Mathlib
import GridGeometryLean.Vec

/-! Crossing parameters of two segments, `_crossing`, `intersection` and `dointersect`
of `src/lines.jl`. -/

namespace GG

open Classical in
-- models `_crossing(s1, s2)`, src/lines.jl; `none` stands for `nothing` (parallel segments)
noncomputable def crossing (p1 p2 q1 q2 : P2) : Option (ℝ × ℝ) :=
  if cross2 (p2 - p1) (q2 - q1) = 0 then none
  else some (cross2 (q1 - p1) (q2 - q1) / cross2 (p2 - p1) (q2 - q1),
             cross2 (q1 - p1) (p2 - p1) / cross2 (p2 - p1) (q2 - q1))

theorem crossing_eq_none_iff {p1 p2 q1 q2 : P2} :
    crossing p1 p2 q1 q2 = none ↔ cross2 (p2 - p1) (q2 - q1) = 0 := by
  unfold crossing
  split_ifs with h <;> simp [h]

theorem crossing_meets {p1 p2 q1 q2 : P2} (h : cross2 (p2 - p1) (q2 - q1) ≠ 0) :
    ∃ t u, crossing p1 p2 q1 q2 = some (t, u) ∧
      p1 + t • (p2 - p1) = q1 + u • (q2 - q1) := by
  refine ⟨cross2 (q1 - p1) (q2 - q1) / cross2 (p2 - p1) (q2 - q1),
    cross2 (q1 - p1) (p2 - p1) / cross2 (p2 - p1) (q2 - q1), by simp [crossing, h], ?_⟩
  ext <;> simp only [Prod.fst_add, Prod.snd_add, Prod.smul_fst, Prod.smul_snd, smul_eq_mul] <;>
    field_simp <;> simp only [cross2, Prod.fst_sub, Prod.snd_sub] <;> ring

theorem crossing_symm {p1 p2 q1 q2 : P2} {t u : ℝ}
    (h : crossing p1 p2 q1 q2 = some (t, u)) : crossing q1 q2 p1 p2 = some (u, t) := by
  have h0 : cross2 (p2 - p1) (q2 - q1) ≠ 0 := fun h0 => by simp [crossing, h0] at h
  have h0' : cross2 (q2 - q1) (p2 - p1) ≠ 0 := by
    rw [cross2_antisymm]; exact neg_ne_zero.mpr h0
  simp only [crossing, h0, h0', ite_false, Option.some.injEq, Prod.mk.injEq] at h ⊢
  obtain ⟨rfl, rfl⟩ := h
  constructor <;> rw [div_eq_div_iff h0' h0] <;>
    simp only [cross2, Prod.fst_sub, Prod.snd_sub] <;> ring

/-- A common point of the two lines at parameters `t`, `u` forces `t`, `u` to be the
crossing parameters. -/
theorem crossing_unique {p1 p2 q1 q2 : P2} {t u : ℝ}
    (h : cross2 (p2 - p1) (q2 - q1) ≠ 0)
    (hm : p1 + t • (p2 - p1) = q1 + u • (q2 - q1)) :
    crossing p1 p2 q1 q2 = some (t, u) := by
  have h1 := congrArg Prod.fst hm
  have h2 := congrArg Prod.snd hm
  simp at h1 h2
  simp only [crossing, h, ite_false, Option.some.injEq, Prod.mk.injEq]
  constructor
  · rw [div_eq_iff h]; simp only [cross2, Prod.fst_sub, Prod.snd_sub]; linear_combination
      (q1.2 - q2.2) * h1 + (q2.1 - q1.1) * h2
  · rw [div_eq_iff h]; simp only [cross2, Prod.fst_sub, Prod.snd_sub]; linear_combination
      (p1.2 - p2.2) * h1 + (p2.1 - p1.1) * h2

-- `dointersect(s1, s2)` (src/lines.jl) for non-parallel segments
theorem dointersect_iff {p1 p2 q1 q2 : P2} (h : cross2 (p2 - p1) (q2 - q1) ≠ 0) :
    (∃ t u, crossing p1 p2 q1 q2 = some (t, u) ∧ t ∈ Set.Icc (0 : ℝ) 1 ∧
      u ∈ Set.Icc (0 : ℝ) 1) ↔
    (segment ℝ p1 p2 ∩ segment ℝ q1 q2).Nonempty := by
  rw [segment_eq_image', segment_eq_image']
  constructor
  · rintro ⟨t, u, hc, ht, hu⟩
    obtain ⟨t', u', hc', hm⟩ := crossing_meets h
    rw [hc] at hc'
    obtain ⟨rfl, rfl⟩ := Prod.mk.inj (Option.some.inj hc')
    exact ⟨_, ⟨t, ht, rfl⟩, ⟨u, hu, hm.symm⟩⟩
  · rintro ⟨x, ⟨t, ht, rfl⟩, ⟨u, hu, hx⟩⟩
    exact ⟨t, u, crossing_unique h hx.symm, ht, hu⟩

end GG
