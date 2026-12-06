import GridGeometryLean.Comparisons
import GridGeometryLean.Vec
import Mathlib

/-! The convex-polygon containment test `_inside_convex` of `src/inside.jl`.

`insideConvexε` is the same-side edge test with an absolute tolerance `ε` on each raw edge
cross product; it is unsound both for small polygons and for collinear vertices.
`insideConvex` is the test in exact arithmetic with the bounding-box fallback for collinear
vertices, where normalizing each cross product by the positive factor `|e| * L` (edge length times a
coordinate scale) changes no sign.
It is sound for every convex polygon given in boundary order, and exact for triangles,
degenerate or not. -/

namespace GG

/-- The edges of the closed polygon through `vs`, each from a vertex to its successor. -/
def edges (vs : List P2) : List (P2 × P2) := vs.zip (vs.rotate 1)

theorem edges_tri (a b c : P2) : edges [a, b, c] = [(a, b), (b, c), (c, a)] := rfl

-- models the inclusive bounding-box test on the vertices in `_inside_convex`, src/inside.jl
def inBBox (vs : List P2) (p : P2) : Prop :=
  (∃ v ∈ vs, v.1 ≤ p.1) ∧ (∃ v ∈ vs, p.1 ≤ v.1) ∧ (∃ v ∈ vs, v.2 ≤ p.2) ∧ (∃ v ∈ vs, p.2 ≤ v.2)

-- models the absolute-tolerance edge test, `lt_r`/`gt_r` (src/comparisons.jl) on raw `cross2`
def insideConvexε (ε : ℝ) (vs : List P2) (p : P2) : Prop :=
  ¬((∃ e ∈ edges vs, ltR ε (cross3 e.1 e.2 p) 0) ∧ (∃ e ∈ edges vs, gtR ε (cross3 e.1 e.2 p) 0))

-- models `_inside_convex`, src/inside.jl, in exact arithmetic
def insideConvex (vs : List P2) (p : P2) : Prop :=
  ¬((∃ e ∈ edges vs, cross3 e.1 e.2 p < 0) ∧ (∃ e ∈ edges vs, 0 < cross3 e.1 e.2 p)) ∧
    ((∃ e ∈ edges vs, cross3 e.1 e.2 p ≠ 0) ∨ inBBox vs p)

/-- Every vertex lies weakly on the same side of every edge, and not all on the edge lines:
`vs` lists a convex polygon with nonempty interior in boundary order. -/
def ConvexInOrder (vs : List P2) : Prop :=
  ((∀ e ∈ edges vs, ∀ v ∈ vs, 0 ≤ cross3 e.1 e.2 v) ∨
    (∀ e ∈ edges vs, ∀ v ∈ vs, cross3 e.1 e.2 v ≤ 0)) ∧
  ∃ e ∈ edges vs, ∃ v ∈ vs, cross3 e.1 e.2 v ≠ 0

/-! ### Affine functions and their convex level sets -/

/-- `f` preserves affine combinations. -/
def IsAff (f : P2 → ℝ) : Prop :=
  ∀ (x y : P2) (s t : ℝ), s + t = 1 → f (s • x + t • y) = s * f x + t * f y

theorem isAff_cross3 (a b : P2) : IsAff (cross3 a b) := by
  intro x y s t hst
  obtain rfl : t = 1 - s := by linarith
  exact cross3_affine a b x y s

theorem isAff_fst : IsAff (fun q ↦ q.1) := by
  intro x y s t _
  simp

theorem isAff_snd : IsAff (fun q ↦ q.2) := by
  intro x y s t _
  simp

theorem IsAff.neg {f : P2 → ℝ} (hf : IsAff f) : IsAff (fun q ↦ -f q) := by
  intro x y s t hst
  dsimp only
  rw [hf x y s t hst]
  ring

theorem convex_nonneg {f : P2 → ℝ} (hf : IsAff f) : Convex ℝ {q | 0 ≤ f q} := by
  intro x hx y hy s t hs ht hst
  simp only [Set.mem_ofPred_eq] at *
  rw [hf x y s t hst]
  positivity

theorem convex_exists_le {f : P2 → ℝ} (hf : IsAff f) (S : Set P2) :
    Convex ℝ {q | ∃ v ∈ S, f v ≤ f q} := by
  rintro x ⟨v, hv, hvx⟩ y ⟨w, hw, hwy⟩ s t hs ht hst
  simp only [Set.mem_ofPred_eq]
  rw [hf x y s t hst]
  rcases le_total (f v) (f w) with h | h
  · have : f v = s * f v + t * f v := by rw [← add_mul, hst, one_mul]
    exact ⟨v, hv, by linarith [mul_le_mul_of_nonneg_left hvx hs,
      mul_le_mul_of_nonneg_left (h.trans hwy) ht]⟩
  · have : f w = s * f w + t * f w := by rw [← add_mul, hst, one_mul]
    exact ⟨w, hw, by linarith [mul_le_mul_of_nonneg_left (h.trans hvx) hs,
      mul_le_mul_of_nonneg_left hwy ht]⟩

/-- The convex hull of the vertices lies within their bounding box. -/
theorem inBBox_of_mem_hull {vs : List P2} {p : P2} (hp : p ∈ convexHull ℝ {v | v ∈ vs}) :
    inBBox vs p := by
  have lo {f : P2 → ℝ} (hf : IsAff f) : ∃ v ∈ vs, f v ≤ f p :=
    convexHull_min (t := {q | ∃ v ∈ {v | v ∈ vs}, f v ≤ f q}) (fun v hv ↦ ⟨v, hv, le_rfl⟩)
      (convex_exists_le hf {v | v ∈ vs}) hp
  obtain ⟨v1, hv1, h1⟩ := lo isAff_fst
  obtain ⟨v2, hv2, h2⟩ := lo isAff_fst.neg
  obtain ⟨v3, hv3, h3⟩ := lo isAff_snd
  obtain ⟨v4, hv4, h4⟩ := lo isAff_snd.neg
  exact ⟨⟨v1, hv1, h1⟩, ⟨v2, hv2, neg_le_neg_iff.mp h2⟩, ⟨v3, hv3, h3⟩,
    ⟨v4, hv4, neg_le_neg_iff.mp h4⟩⟩

/-! ### The tolerance test is unsound -/

/-- Every absolute tolerance on the cross products accepts points outside some triangle:
shrinking the triangle shrinks its cross products below the tolerance. -/
theorem insideConvexε_not_sound : ∀ ε > 0, ∃ a b c p,
    cross3 a b c ≠ 0 ∧ p ∉ convexHull ℝ {a, b, c} ∧ insideConvexε ε [a, b, c] p := by
  intro ε hε
  set k := √ε / 2 with hk
  have hk0 : 0 < k := by positivity
  have hk2 : k ^ 2 = ε / 4 := by
    rw [hk, div_pow, Real.sq_sqrt hε.le]
    norm_num
  refine ⟨(0, 0), (k, 0), (0, k), (k, k), ?_, ?_, ?_⟩
  · simp only [cross3]
    nlinarith
  · intro hp
    have h := convexHull_min (t := {q | 0 ≤ cross3 (k, 0) (0, k) q}) ?_
      (convex_nonneg (isAff_cross3 _ _)) hp
    · simp only [cross3, Set.mem_ofPred_eq] at h
      nlinarith
    · intro q hq
      simp only [Set.mem_insert_iff, Set.mem_singleton_iff] at hq
      rcases hq with rfl | rfl | rfl <;> simp only [cross3, Set.mem_ofPred_eq] <;> nlinarith
  · rintro ⟨⟨e, he, hlt, -⟩, -⟩
    apply hlt
    have hsmall : |cross3 e.1 e.2 (k, k)| < ε := by
      simp only [edges_tri, List.mem_cons, List.not_mem_nil, or_false] at he
      rcases he with rfl | rfl | rfl <;> simp only [cross3] <;> rw [abs_lt] <;>
        constructor <;> nlinarith
    exact Or.inr (Or.inl ⟨hsmall, by simpa using hε⟩)

/-- With no tolerance, collinear vertices put every point of their line inside. -/
theorem insideConvex0_collinear_unsound :
    insideConvexε 0 [(0, 0), (1, 0), (2, 0)] (5, 0) ∧
      (5, 0) ∉ convexHull ℝ {((0 : ℝ), (0 : ℝ)), (1, 0), (2, 0)} := by
  constructor
  · rintro ⟨⟨e, he, hlt, -⟩, -⟩
    apply hlt
    left
    simp only [edges_tri, List.mem_cons, List.not_mem_nil, or_false] at he
    rcases he with rfl | rfl | rfl <;> norm_num [cross3]
  · intro hp
    have h := convexHull_min (t := {q | 0 ≤ -q.1 + 2}) ?_ (convex_nonneg ?_) hp
    · norm_num at h
    · intro q hq
      simp only [Set.mem_insert_iff, Set.mem_singleton_iff] at hq
      rcases hq with rfl | rfl | rfl <;> norm_num
    · intro x y s t hst
      simp only [Prod.fst_add, Prod.smul_fst, smul_eq_mul]
      linear_combination (-2) * hst

/-! ### Soundness for convex polygons -/

theorem insideConvex_of_weak_sign {vs : List P2} {p : P2}
    (h : (∀ e ∈ edges vs, ∀ v ∈ vs, 0 ≤ cross3 e.1 e.2 v) ∨
      (∀ e ∈ edges vs, ∀ v ∈ vs, cross3 e.1 e.2 v ≤ 0))
    (hp : p ∈ convexHull ℝ {v | v ∈ vs}) : insideConvex vs p := by
  refine ⟨?_, Or.inr (inBBox_of_mem_hull hp)⟩
  rintro ⟨⟨e1, he1, hneg⟩, ⟨e2, he2, hpos⟩⟩
  rcases h with h | h
  · have : 0 ≤ cross3 e1.1 e1.2 p :=
      convexHull_min (t := {q | 0 ≤ cross3 e1.1 e1.2 q}) (fun v hv ↦ h e1 he1 v hv)
        (convex_nonneg (isAff_cross3 _ _)) hp
    linarith
  · have : 0 ≤ -cross3 e2.1 e2.2 p :=
      convexHull_min (t := {q | 0 ≤ -cross3 e2.1 e2.2 q})
        (fun v hv ↦ neg_nonneg.mpr (h e2 he2 v hv)) (convex_nonneg (isAff_cross3 _ _).neg) hp
    linarith

/-- Every point of a convex polygon passes the test. -/
theorem insideConvex_of_mem_hull {vs : List P2} {p : P2} (hconv : ConvexInOrder vs)
    (hp : p ∈ convexHull ℝ {v | v ∈ vs}) : insideConvex vs p :=
  insideConvex_of_weak_sign hconv.1 hp

/-! ### Blindness to winding -/

theorem cross3_swap (a b p : P2) : cross3 b a p = -cross3 a b p := by
  unfold cross3
  ring

theorem mem_edges {vs : List P2} {e : P2 × P2} :
    e ∈ edges vs ↔ ∃ (i : ℕ) (h : i < vs.length),
      e = (vs[i], vs[(i + 1) % vs.length]'(Nat.mod_lt _ (by omega))) := by
  unfold edges
  rw [List.mem_iff_getElem]
  simp [List.getElem_zip, List.getElem_rotate, eq_comm]

theorem swap_mem_edges {vs : List P2} {e : P2 × P2} (he : e ∈ edges vs.reverse) :
    e.swap ∈ edges vs := by
  rw [mem_edges] at he ⊢
  obtain ⟨i, hi, rfl⟩ := he
  simp only [List.length_reverse] at hi ⊢
  rcases Nat.lt_or_ge (i + 1) vs.length with h | h
  · refine ⟨vs.length - 2 - i, by omega, ?_⟩
    have h1 : (vs.length - 2 - i + 1) % vs.length = vs.length - 1 - i := by
      rw [Nat.mod_eq_of_lt (by omega)]
      omega
    simp only [List.getElem_reverse, Nat.mod_eq_of_lt h, h1, Prod.swap_prod_mk, Prod.mk.injEq]
    constructor <;> first | trivial | (congr 1; omega)
  · refine ⟨vs.length - 1, by omega, ?_⟩
    have h0 : (i + 1) % vs.length = 0 := by
      rw [show i + 1 = vs.length by omega, Nat.mod_self]
    have h1 : (vs.length - 1 + 1) % vs.length = 0 := by
      rw [show vs.length - 1 + 1 = vs.length by omega, Nat.mod_self]
    simp only [List.getElem_reverse, h0, h1, Prod.swap_prod_mk, Prod.mk.injEq]
    constructor <;> first | trivial | (congr 1; omega)

theorem exists_edges_reverse {vs : List P2} {p : P2} (P : ℝ → Prop) :
    (∃ e ∈ edges vs.reverse, P (cross3 e.1 e.2 p)) ↔ ∃ e ∈ edges vs, P (-cross3 e.1 e.2 p) := by
  constructor
  · rintro ⟨e, he, h⟩
    refine ⟨e.swap, swap_mem_edges he, ?_⟩
    rwa [Prod.fst_swap, Prod.snd_swap, cross3_swap, neg_neg]
  · rintro ⟨e, he, h⟩
    refine ⟨e.swap, swap_mem_edges (vs := vs.reverse) (by rwa [List.reverse_reverse]), ?_⟩
    rwa [Prod.fst_swap, Prod.snd_swap, cross3_swap]

/-- Listing the vertices in the opposite order does not change the answer. -/
theorem insideConvex_reverse {vs : List P2} {p : P2} :
    insideConvex vs.reverse p ↔ insideConvex vs p := by
  have h1 := exists_edges_reverse (vs := vs) (p := p) (fun d ↦ d < 0)
  have h2 := exists_edges_reverse (vs := vs) (p := p) (fun d ↦ 0 < d)
  have h3 := exists_edges_reverse (vs := vs) (p := p) (fun d ↦ d ≠ 0)
  have h4 : inBBox vs.reverse p ↔ inBBox vs p := by simp [inBBox]
  simp only [neg_lt_zero, neg_pos, ne_eq, neg_eq_zero] at h1 h2 h3
  unfold insideConvex
  simp only [ne_eq] at *
  rw [h1, h2, h3, h4]
  constructor <;> rintro ⟨h, h'⟩ <;> exact ⟨fun ⟨x, y⟩ ↦ h ⟨y, x⟩, h'⟩

/-! ### Exactness for triangles -/

theorem mem_hull3 {a b c p : P2} {α β γ : ℝ} (hα : 0 ≤ α) (hβ : 0 ≤ β) (hγ : 0 ≤ γ)
    (hs : α + β + γ = 1) (hp : p = α • a + β • b + γ • c) : p ∈ convexHull ℝ {a, b, c} := by
  have := (convex_convexHull ℝ ({a, b, c} : Set P2)).sum_mem (t := Finset.univ)
    (w := ![α, β, γ]) (z := ![a, b, c]) ?_ ?_ ?_
  · simpa [Fin.sum_univ_three, hp, add_assoc] using this
  · intro i _
    fin_cases i <;> simpa
  · simpa [Fin.sum_univ_three, add_assoc] using hs
  · intro i _
    fin_cases i <;> apply subset_convexHull <;> simp

/-- A point on the line through `a` with direction `u` is `a` plus a multiple of `u`. -/
theorem eq_on_line {a u q : P2} (hu : 0 < u.1 ^ 2 + u.2 ^ 2) (h : cross3 a (a + u) q = 0) :
    q = a + (((q.1 - a.1) * u.1 + (q.2 - a.2) * u.2) / (u.1 ^ 2 + u.2 ^ 2)) • u := by
  simp only [cross3, Prod.fst_add, Prod.snd_add, add_sub_cancel_left] at h
  ext <;> simp <;> field_simp
  · linear_combination (-u.2) * h
  · linear_combination u.1 * h

theorem mem_segment_param (a u : P2) {s s' t : ℝ} (h1 : s ≤ t) (h2 : t ≤ s') :
    a + t • u ∈ segment ℝ (a + s • u) (a + s' • u) := by
  rcases eq_or_lt_of_le (h1.trans h2) with h | h
  · obtain rfl : t = s := by linarith
    exact left_mem_segment ℝ _ _
  · have hne : s' - s ≠ 0 := by linarith
    refine ⟨(s' - t) / (s' - s), (t - s) / (s' - s), div_nonneg (by linarith) (by linarith),
      div_nonneg (by linarith) (by linarith), by field_simp; ring, ?_⟩
    ext <;> simp <;> field_simp <;> ring

/-- On a line `a + s • u`, a coordinate bound between vertices is a parameter bound. -/
theorem param_of_coord {u0 s s' : ℝ} (hu : 0 < u0) (h : s * u0 ≤ s' * u0) : s ≤ s' :=
  le_of_mul_le_mul_right h hu

theorem tri_complete_collinear {a b c p : P2} (hd : a ≠ b ∧ b ≠ c ∧ a ≠ c)
    (hD : cross3 a b c = 0) (h : insideConvex [a, b, c] p) : p ∈ convexHull ℝ {a, b, c} := by
  obtain ⟨u, rfl⟩ : ∃ u, b = a + u := ⟨b - a, (add_sub_cancel a b).symm⟩
  have hu : 0 < u.1 ^ 2 + u.2 ^ 2 := by
    rcases (show u.1 ≠ 0 ∨ u.2 ≠ 0 by
      by_contra hc
      push Not at hc
      exact hd.1 (by ext <;> simp [hc])) with h | h
    · positivity
    · positivity
  obtain ⟨sc, rfl⟩ : ∃ s : ℝ, c = a + s • u := ⟨_, eq_on_line hu hD⟩
  have hsc0 : sc ≠ 0 := by rintro rfl; exact hd.2.2 (by simp)
  have hsc1 : sc ≠ 1 := by rintro rfl; exact hd.2.1 (by simp)
  set K := cross3 a (a + u) p with hKdef
  have hd2 : cross3 (a + u) (a + sc • u) p = (sc - 1) * K := by
    simp only [hKdef, cross3, Prod.fst_add, Prod.snd_add, Prod.smul_fst, Prod.smul_snd,
      smul_eq_mul]
    ring
  have hd3 : cross3 (a + sc • u) a p = -sc * K := by
    simp only [hKdef, cross3, Prod.fst_add, Prod.snd_add, Prod.smul_fst, Prod.smul_snd,
      smul_eq_mul]
    ring
  obtain ⟨hns, hnz⟩ := h
  simp only [edges_tri, List.mem_cons, List.not_mem_nil, or_false, exists_eq_or_imp,
    exists_eq_left, hd2, hd3, ← hKdef] at hns hnz
  -- The edge directions `1`, `sc - 1`, `-sc` (in units of `u`) have mixed signs, so a point
  -- off the line is strictly on both sides of some edges.
  have hK : K = 0 := by
    by_contra hK
    apply hns
    rcases lt_or_gt_of_ne hK with hK | hK <;> rcases lt_or_gt_of_ne hsc1 with h1 | h1 <;>
      rcases lt_or_gt_of_ne hsc0 with h0 | h0
    all_goals
      first
      | exact ⟨Or.inl hK, Or.inr (Or.inl (by nlinarith))⟩
      | exact ⟨Or.inl hK, Or.inr (Or.inr (by nlinarith))⟩
      | exact ⟨Or.inr (Or.inl (by nlinarith)), Or.inl hK⟩
      | exact ⟨Or.inr (Or.inr (by nlinarith)), Or.inl hK⟩
  have hbb : inBBox [a, a + u, a + sc • u] p := by
    rcases hnz with hnz | hnz
    · simp [hK] at hnz
    · exact hnz
  obtain ⟨sp, rfl⟩ : ∃ s : ℝ, p = a + s • u := ⟨_, eq_on_line hu hK⟩
  -- Every vertex is `a + s • u` with `s ∈ {0, 1, sc}`.
  have hvert : ∀ v ∈ [a, a + u, a + sc • u], ∃ s : ℝ,
      a + s • u ∈ ({a, a + u, a + sc • u} : Set P2) ∧ v = a + s • u := by
    intro v hv
    simp only [List.mem_cons, List.not_mem_nil, or_false] at hv
    rcases hv with rfl | rfl | rfl
    · exact ⟨0, by simp, by simp⟩
    · exact ⟨1, by simp, by simp⟩
    · exact ⟨sc, by simp, rfl⟩
  have finish : ∀ s s' : ℝ, a + s • u ∈ ({a, a + u, a + sc • u} : Set P2) →
      a + s' • u ∈ ({a, a + u, a + sc • u} : Set P2) → s ≤ sp → sp ≤ s' →
      a + sp • u ∈ convexHull ℝ {a, a + u, a + sc • u} :=
    fun s s' hs hs' h1 h2 ↦ segment_subset_convexHull hs hs' (mem_segment_param a u h1 h2)
  obtain ⟨⟨v1, hv1, h1⟩, ⟨v2, hv2, h2⟩, ⟨v3, hv3, h3⟩, ⟨v4, hv4, h4⟩⟩ := hbb
  obtain ⟨s1, hs1, rfl⟩ := hvert v1 hv1
  obtain ⟨s2, hs2, rfl⟩ := hvert v2 hv2
  obtain ⟨s3, hs3, rfl⟩ := hvert v3 hv3
  obtain ⟨s4, hs4, rfl⟩ := hvert v4 hv4
  simp only [Prod.fst_add, Prod.snd_add, Prod.smul_fst, Prod.smul_snd, smul_eq_mul,
    add_le_add_iff_left] at h1 h2 h3 h4
  rcases lt_trichotomy u.1 0 with hx | hx | hx
  · exact finish s2 s1 hs2 hs1 (param_of_coord (neg_pos.mpr hx) (by linarith))
      (param_of_coord (neg_pos.mpr hx) (by linarith))
  · have hy : u.2 ≠ 0 := by
      rintro hy
      simp [hx, hy] at hu
    rcases lt_or_gt_of_ne hy with hy | hy
    · exact finish s4 s3 hs4 hs3 (param_of_coord (neg_pos.mpr hy) (by linarith))
        (param_of_coord (neg_pos.mpr hy) (by linarith))
    · exact finish s3 s4 hs3 hs4 (param_of_coord hy h3) (param_of_coord hy h4)
  · exact finish s1 s2 hs1 hs2 (param_of_coord hx h1) (param_of_coord hx h2)

theorem tri_complete_nondegenerate {a b c p : P2} (hD : cross3 a b c ≠ 0)
    (h : insideConvex [a, b, c] p) : p ∈ convexHull ℝ {a, b, c} := by
  obtain ⟨hns, -⟩ := h
  simp only [edges_tri, List.mem_cons, List.not_mem_nil, or_false, exists_eq_or_imp,
    exists_eq_left] at hns
  set D := cross3 a b c with hDdef
  set d1 := cross3 a b p with hd1
  set d2 := cross3 b c p with hd2
  set d3 := cross3 c a p with hd3
  have hsum : d1 + d2 + d3 = D := by
    simp only [hDdef, hd1, hd2, hd3, cross3]
    ring
  have hx : d2 * a.1 + d3 * b.1 + d1 * c.1 = D * p.1 := by
    simp only [hDdef, hd1, hd2, hd3, cross3]
    ring
  have hy : d2 * a.2 + d3 * b.2 + d1 * c.2 = D * p.2 := by
    simp only [hDdef, hd1, hd2, hd3, cross3]
    ring
  -- Barycentric coordinates `d2 / D`, `d3 / D`, `d1 / D`: all of one sign with `D`.
  have hw : 0 ≤ d1 / D ∧ 0 ≤ d2 / D ∧ 0 ≤ d3 / D := by
    rcases lt_or_gt_of_ne hD with hD | hD
    · have hneg : d1 < 0 ∨ d2 < 0 ∨ d3 < 0 := by
        by_contra hc
        push Not at hc
        linarith
      have hpos : ¬(0 < d1 ∨ 0 < d2 ∨ 0 < d3) := fun h' ↦ hns ⟨hneg, h'⟩
      push Not at hpos
      exact ⟨div_nonneg_of_nonpos hpos.1 hD.le, div_nonneg_of_nonpos hpos.2.1 hD.le,
        div_nonneg_of_nonpos hpos.2.2 hD.le⟩
    · have hpos : 0 < d1 ∨ 0 < d2 ∨ 0 < d3 := by
        by_contra hc
        push Not at hc
        linarith
      have hneg : ¬(d1 < 0 ∨ d2 < 0 ∨ d3 < 0) := fun h' ↦ hns ⟨h', hpos⟩
      push Not at hneg
      exact ⟨div_nonneg hneg.1 hD.le, div_nonneg hneg.2.1 hD.le, div_nonneg hneg.2.2 hD.le⟩
  refine mem_hull3 (α := d2 / D) (β := d3 / D) (γ := d1 / D) hw.2.1 hw.2.2 hw.1 ?_ ?_
  · field_simp
    linarith
  · ext <;> simp <;> field_simp <;> linarith

/-- For a triangle, degenerate or not, the test accepts exactly the convex hull. -/
theorem insideConvex_tri_iff (a b c p : P2) (hd : a ≠ b ∧ b ≠ c ∧ a ≠ c) :
    insideConvex [a, b, c] p ↔ p ∈ convexHull ℝ {a, b, c} := by
  have hset : {v | v ∈ [a, b, c]} = ({a, b, c} : Set P2) := by
    ext
    simp
  constructor
  · intro h
    by_cases hD : cross3 a b c = 0
    · exact tri_complete_collinear hd hD h
    · exact tri_complete_nondegenerate hD h
  · intro hp
    refine insideConvex_of_weak_sign ?_ (hset ▸ hp)
    rcases le_total 0 (cross3 a b c) with hD | hD
    · left
      intro e he v hv
      simp only [edges_tri, List.mem_cons, List.not_mem_nil, or_false] at he hv
      rcases he with rfl | rfl | rfl <;> rcases hv with rfl | rfl | rfl <;>
        simp only [cross3] at hD ⊢ <;> linarith
    · right
      intro e he v hv
      simp only [edges_tri, List.mem_cons, List.not_mem_nil, or_false] at he hv
      rcases he with rfl | rfl | rfl <;> rcases hv with rfl | rfl | rfl <;>
        simp only [cross3] at hD ⊢ <;> linarith

end GG
