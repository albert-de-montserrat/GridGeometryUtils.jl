import Mathlib

/-! Tolerance comparisons of `src/comparisons.jl` over `ℝ`, with the tolerance `ε`
(`1000 * eps(T)` in Julia) kept symbolic. -/

namespace GG

-- models `isequal_r(a, b)`, src/comparisons.jl
def eqR (ε a b : ℝ) : Prop := a = b ∨ (|a| < ε ∧ |b| < ε) ∨ |a - b| < ε * max |a| |b|

-- models `lt_r(a, b)`, src/comparisons.jl
def ltR (ε a b : ℝ) : Prop := ¬ eqR ε a b ∧ a < b

-- models `gt_r(a, b)`, src/comparisons.jl
def gtR (ε a b : ℝ) : Prop := ¬ eqR ε a b ∧ a > b

-- models `leq_r(a, b)`, src/comparisons.jl
def leqR (ε a b : ℝ) : Prop := eqR ε a b ∨ a < b

-- models `geq_r(a, b)`, src/comparisons.jl
def geqR (ε a b : ℝ) : Prop := eqR ε a b ∨ a > b

theorem eqR_symm {ε a b : ℝ} : eqR ε a b ↔ eqR ε b a := by
  unfold eqR
  rw [abs_sub_comm, max_comm, eq_comm]
  tauto

theorem trichotomy {ε a b : ℝ} :
    (ltR ε a b ∨ eqR ε a b ∨ gtR ε a b) ∧ ¬(ltR ε a b ∧ gtR ε a b) := by
  unfold ltR gtR
  constructor
  · by_cases h : eqR ε a b
    · exact Or.inr (Or.inl h)
    · rcases lt_trichotomy a b with h' | h' | h'
      · exact Or.inl ⟨h, h'⟩
      · exact absurd (Or.inl h') h
      · exact Or.inr (Or.inr ⟨h, h'⟩)
  · rintro ⟨⟨_, h1⟩, ⟨_, h2⟩⟩
    exact lt_asymm h1 h2

theorem leqR_iff {ε a b : ℝ} : leqR ε a b ↔ ltR ε a b ∨ eqR ε a b := by
  unfold leqR ltR
  by_cases h : eqR ε a b <;> simp [h]

/-- The test at zero is the absolute one, given a tolerance in `(0, 1]`. -/
theorem eqR_zero_abs {ε d : ℝ} (hε : 0 < ε) (hε1 : ε ≤ 1) : eqR ε d 0 ↔ |d| < ε := by
  unfold eqR
  constructor
  · rintro (h | ⟨h, _⟩ | h)
    · simpa [h] using hε
    · exact h
    · exfalso
      simp only [abs_zero, sub_zero, max_eq_left (abs_nonneg d)] at h
      nlinarith [abs_nonneg d]
  · intro h
    exact Or.inr (Or.inl ⟨h, by simpa using hε⟩)

theorem eqR_not_trans : ∃ ε > 0, ∃ a b c, eqR ε a b ∧ eqR ε b c ∧ ¬ eqR ε a c := by
  refine ⟨1/10, by norm_num, 1, 109/100, 118/100, ?_, ?_, ?_⟩
  · right; right
    rw [abs_of_neg (by norm_num), abs_of_pos (by norm_num), abs_of_pos (by norm_num)]
    rw [max_eq_right (by norm_num)]; norm_num
  · right; right
    rw [abs_of_neg (by norm_num), abs_of_pos (by norm_num), abs_of_pos (by norm_num)]
    rw [max_eq_right (by norm_num)]; norm_num
  · unfold eqR
    rw [abs_of_neg (by norm_num : (1:ℝ) - 118/100 < 0), abs_of_pos (by norm_num : (0:ℝ) < 1),
      abs_of_pos (by norm_num : (0:ℝ) < 118/100), max_eq_right (by norm_num)]
    norm_num

end GG
