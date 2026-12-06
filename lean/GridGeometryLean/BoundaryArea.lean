import GridGeometryLean.Vec
import Mathlib

/-! The boundary parameter `boundary_param` of `src/intersections/intersections.jl` and the
chord area `intersecting_area` of `src/intersections/areas.jl`, in exact arithmetic.

The rectangle is taken in its own frame, `[-l/2, l/2] × [-h/2, h/2]` with `0 < l` and
`0 < h`; `local_coords` reaches that frame by a rotation, which leaves every `cross2`
unchanged (`cross2_rot`). `chordArea` is the signed shoelace sum `acc` that
`intersecting_area` accumulates before returning `abs(acc) / 2`. It is nonnegative, so the
`abs` changes nothing; the sums for a chord and its reverse add up to twice the area of the
rectangle when the endpoints differ, and both vanish when the endpoints coincide. -/

namespace GG

-- models `boundary_corner(r, i)` called as `boundary_corner(r, k % 4)`, src/intersections/areas.jl
noncomputable def corner (l h : ℝ) (k : ℕ) : P2 :=
  match k % 4 with
  | 0 => (-l / 2, -h / 2)
  | 1 => (l / 2, -h / 2)
  | 2 => (l / 2, h / 2)
  | _ => (-l / 2, h / 2)

-- the inverse of `boundary_param` on `[0, 4)`; `boundary_point` in test/test_intersections.jl
noncomputable def pointOf (l h s : ℝ) : P2 :=
  if s < 1 then (-l / 2 + s * l, -h / 2)
  else if s < 2 then (l / 2, -h / 2 + (s - 1) * h)
  else if s < 3 then (l / 2 - (s - 2) * l, h / 2)
  else (-l / 2, h / 2 - (s - 3) * h)

-- `boundary_param(p, r)`, src/intersections/intersections.jl, with `p` in the frame of `r`
-- and exact comparisons, stated in coordinates; off the boundary, where Julia throws, it is
-- `0`. `bparamUnit` is the computation as Julia performs it, in units of the sides, and
-- equals this one (`bparamUnit_eq`).
noncomputable def bparam (l h : ℝ) (p : P2) : ℝ :=
  let ox := -l / 2
  let oy := -h / 2
  let withinx := ox ≤ p.1 ∧ p.1 ≤ ox + l
  let withiny := oy ≤ p.2 ∧ p.2 ≤ oy + h
  if withinx ∧ p.2 = oy then (p.1 - ox) / l
  else if withiny ∧ p.1 = ox + l then 1 + (p.2 - oy) / h
  else if withinx ∧ p.2 = oy + h then 2 + (ox + l - p.1) / l
  else if withiny ∧ p.1 = ox then 3 + (oy + h - p.2) / h
  else 0

-- models `boundary_param(p, r)`, src/intersections/intersections.jl: the point in units of
-- the sides, `u, v ∈ [0, 1]` on the rectangle, compared exactly
noncomputable def bparamUnit (l h : ℝ) (p : P2) : ℝ :=
  let u := p.1 / l + 1 / 2
  let v := p.2 / h + 1 / 2
  let withinx := 0 ≤ u ∧ u ≤ 1
  let withiny := 0 ≤ v ∧ v ≤ 1
  if withinx ∧ v = 0 then u
  else if withiny ∧ u = 1 then 1 + v
  else if withinx ∧ v = 1 then 3 - u
  else if withiny ∧ u = 0 then 4 - v
  else 0

/-- Measuring in units of a positive side: the conditions on the scaled coordinate. -/
theorem unit_iff {s : ℝ} (hs : 0 < s) (z : ℝ) :
    (0 ≤ z / s + 1 / 2 ↔ -s / 2 ≤ z) ∧ (z / s + 1 / 2 ≤ 1 ↔ z ≤ -s / 2 + s) ∧
      (z / s + 1 / 2 = 0 ↔ z = -s / 2) ∧ (z / s + 1 / 2 = 1 ↔ z = -s / 2 + s) := by
  have e : z / s + 1 / 2 = (z + s / 2) / s := by field_simp
  rw [e]
  refine ⟨?_, ?_, ?_, ?_⟩
  · rw [le_div_iff₀ hs]; constructor <;> intro H <;> linarith
  · rw [div_le_one hs]; constructor <;> intro H <;> linarith
  · rw [div_eq_zero_iff]; constructor
    · rintro (H | H) <;> linarith
    · intro H; left; linarith
  · rw [div_eq_one_iff_eq hs.ne']; constructor <;> intro H <;> linarith

/-- For positive sides, computing in units of the sides gives the same parameter. -/
theorem bparamUnit_eq {l h : ℝ} (hl : 0 < l) (hh : 0 < h) (p : P2) :
    bparamUnit l h p = bparam l h p := by
  obtain ⟨x, y⟩ := p
  obtain ⟨x0, x1, xz, xo⟩ := unit_iff hl x
  obtain ⟨y0, y1, yz, yo⟩ := unit_iff hh y
  simp only [bparamUnit, bparam, x0, x1, xz, xo, y0, y1, yz, yo]
  have hl' := hl.ne'
  have hh' := hh.ne'
  split_ifs <;> field_simp <;> ring

/-- `p` lies on the boundary of the rectangle `[-l/2, l/2] × [-h/2, h/2]`. -/
def OnBoundary (l h : ℝ) (p : P2) : Prop :=
  (-l / 2 ≤ p.1 ∧ p.1 ≤ l / 2 ∧ (p.2 = -h / 2 ∨ p.2 = h / 2)) ∨
    (-h / 2 ≤ p.2 ∧ p.2 ≤ h / 2 ∧ (p.1 = -l / 2 ∨ p.1 = l / 2))

-- models one pass of the corner loop `for s in 1:7` in `intersecting_area`,
-- src/intersections/areas.jl; the state is the last point of the walk and the running sum
noncomputable def cornerStep (l h s1 s2 : ℝ) (st : P2 × ℝ) (k : ℕ) : P2 × ℝ :=
  if (k : ℝ) ≤ s1 ∨ s2 ≤ (k : ℝ) then st
  else (corner l h k, st.2 + cross2 st.1 (corner l h k))

-- models `intersecting_area(p1, p2, r)`, src/intersections/areas.jl, for the boundary points
-- at parameters `s1` and `s2`, as the sum `acc` before `abs(acc) / 2`
noncomputable def chordArea (l h s1 s2 : ℝ) : ℝ :=
  let s2' := if s2 < s1 then s2 + 4 else s2
  let q1 := pointOf l h s1
  let q2 := pointOf l h s2
  let st := (List.range' 1 7).foldl (cornerStep l h s1 s2') (q1, 0)
  st.2 + cross2 st.1 q2 + cross2 q2 q1

/-! ### Edges -/

/-- The point at fraction `u` along edge `e` (`0` bottom, `1` right, `2` top, `3` left),
each edge run counter-clockwise. -/
noncomputable def edgePt (l h : ℝ) (e : ℕ) (u : ℝ) : P2 :=
  match e with
  | 0 => (-l / 2 + u * l, -h / 2)
  | 1 => (l / 2, -h / 2 + u * h)
  | 2 => (l / 2 - u * l, h / 2)
  | _ => (-l / 2, h / 2 - u * h)

/-- Along one edge, the shoelace term is proportional to the distance walked. -/
theorem cross2_edgePt (l h : ℝ) (e : ℕ) (u v : ℝ) :
    cross2 (edgePt l h e u) (edgePt l h e v) = l * h / 2 * (v - u) := by
  rcases e with _ | _ | _ | e <;> simp [edgePt, cross2] <;> ring

theorem corner_eq (l h : ℝ) (k : ℕ) : corner l h k = edgePt l h (k % 4) 0 := by
  obtain hk | hk | hk | hk : k % 4 = 0 ∨ k % 4 = 1 ∨ k % 4 = 2 ∨ k % 4 = 3 := by omega
  all_goals simp [corner, edgePt, hk]

theorem pointOf_edge {l h s : ℝ} {n : ℕ} (hn : n ≤ 3) (h0 : (n : ℝ) ≤ s) (h1 : s ≤ n + 1) :
    pointOf l h s = edgePt l h n (s - n) := by
  rcases h1.eq_or_lt with rfl | h1
  · interval_cases n <;> norm_num [pointOf, edgePt]
    all_goals ring
  · interval_cases n <;> simp only [pointOf, edgePt] at * <;> push_cast at * <;>
      split_ifs <;> first | (exfalso; linarith) | (ext <;> simp)

theorem exists_edge {s : ℝ} (hs : s ∈ Set.Ico 0 4) :
    ∃ n : ℕ, n ≤ 3 ∧ (n : ℝ) ≤ s ∧ s < n + 1 := by
  refine ⟨⌊s⌋₊, ?_, Nat.floor_le hs.1, Nat.lt_floor_add_one s⟩
  have : ⌊s⌋₊ < 4 := (Nat.floor_lt hs.1).2 (by exact_mod_cast hs.2)
  omega

/-! ### The boundary parameter -/

theorem bparam_mem {l h : ℝ} {p : P2} (hl : 0 < l) (hh : 0 < h) (hp : OnBoundary l h p) :
    bparam l h p ∈ Set.Ico 0 4 := by
  obtain ⟨x, y⟩ := p
  simp only [OnBoundary] at hp
  simp only [bparam]
  split_ifs with h1 h2 h3 h4
  · have : (x - -l / 2) / l ≤ 1 := (div_le_one hl).2 (by linarith)
    exact ⟨div_nonneg (by linarith) hl.le, by linarith⟩
  · have : (y - -h / 2) / h ≤ 1 := (div_le_one hh).2 (by linarith)
    have := div_nonneg (by linarith : 0 ≤ y - -h / 2) hh.le
    exact ⟨by linarith, by linarith⟩
  · have : (-l / 2 + l - x) / l ≤ 1 := (div_le_one hl).2 (by linarith)
    exact ⟨by have := div_nonneg (by linarith : 0 ≤ -l / 2 + l - x) hl.le; linarith,
      by linarith⟩
  · have hy : -h / 2 < y := by
      rcases h4.1.1.eq_or_lt with hy | hy
      · exact absurd ⟨⟨by linarith, by linarith⟩, hy.symm⟩ h1
      · exact hy
    have : (-h / 2 + h - y) / h < 1 := (div_lt_one hh).2 (by linarith)
    exact ⟨by have := div_nonneg (by linarith : 0 ≤ -h / 2 + h - y) hh.le; linarith,
      by linarith⟩
  · exfalso
    rcases hp with ⟨hx0, hx1, hy | hy⟩ | ⟨hy0, hy1, hx | hx⟩
    · exact h1 ⟨⟨hx0, by linarith⟩, hy⟩
    · exact h3 ⟨⟨hx0, by linarith⟩, by linarith⟩
    · exact h4 ⟨⟨hy0, by linarith⟩, hx⟩
    · exact h2 ⟨⟨hy0, by linarith⟩, by linarith⟩

theorem pointOf_bparam {l h : ℝ} {p : P2} (hl : 0 < l) (hh : 0 < h) (hp : OnBoundary l h p) :
    pointOf l h (bparam l h p) = p := by
  have hmem := bparam_mem hl hh hp
  obtain ⟨x, y⟩ := p
  simp only [OnBoundary] at hp
  simp only [bparam] at hmem ⊢
  split_ifs at hmem ⊢ with h1 h2 h3 h4
  · have hu1 : (x - -l / 2) / l ≤ 1 := (div_le_one hl).2 (by linarith)
    rw [pointOf_edge (n := 0) (by norm_num) (by simpa using hmem.1) (by simpa using hu1)]
    ext
    · simp only [edgePt]; field_simp; ring
    · simp [edgePt, h1.2]
  · have hu0 : 0 ≤ (y - -h / 2) / h := div_nonneg (by linarith) hh.le
    have hu1 : (y - -h / 2) / h ≤ 1 := (div_le_one hh).2 (by linarith)
    rw [pointOf_edge (n := 1) (by norm_num) (by push_cast; linarith) (by push_cast; linarith)]
    ext <;> simp [edgePt, h2.2] <;> field_simp <;> ring
  · have hu0 : 0 ≤ (-l / 2 + l - x) / l := div_nonneg (by linarith) hl.le
    have hu1 : (-l / 2 + l - x) / l ≤ 1 := (div_le_one hl).2 (by linarith)
    rw [pointOf_edge (n := 2) (by norm_num) (by push_cast; linarith) (by push_cast; linarith)]
    ext <;> simp [edgePt, h3.2] <;> field_simp <;> ring
  · have hu0 : 0 ≤ (-h / 2 + h - y) / h := div_nonneg (by linarith) hh.le
    have hu1 : (-h / 2 + h - y) / h ≤ 1 := (div_le_one hh).2 (by linarith)
    rw [pointOf_edge (n := 3) (by norm_num) (by push_cast; linarith) (by push_cast; linarith)]
    ext
    · simp [edgePt, h4.2]
    · simp only [edgePt]; field_simp; ring
  · exfalso
    rcases hp with ⟨hx0, hx1, hy | hy⟩ | ⟨hy0, hy1, hx | hx⟩
    · exact h1 ⟨⟨hx0, by linarith⟩, hy⟩
    · exact h3 ⟨⟨hx0, by linarith⟩, by linarith⟩
    · exact h4 ⟨⟨hy0, by linarith⟩, hx⟩
    · exact h2 ⟨⟨hy0, by linarith⟩, by linarith⟩

/-! ### The corner walk

The corner loop walks counter-clockwise from parameter `s1` to the unwrapped parameter
`s2' ∈ [s1, s1 + 4)`, inserting every corner strictly between them, so that consecutive
points of the walk share an edge. `walkPt` places the unwrapped parameters `[0, 8)` on the
boundary. -/

/-- The boundary point at unwrapped parameter `t ∈ [0, 8)`. -/
noncomputable def walkPt (l h t : ℝ) : P2 := if t < 4 then pointOf l h t else pointOf l h (t - 4)

theorem walkPt_edge {l h t : ℝ} {n : ℕ} (hn : n ≤ 7) (h0 : (n : ℝ) ≤ t) (h1 : t ≤ n + 1) :
    walkPt l h t = edgePt l h (n % 4) (t - n) := by
  unfold walkPt
  by_cases hn3 : n ≤ 3
  · rw [Nat.mod_eq_of_lt (by omega : n < 4)]
    split_ifs with ht
    · exact pointOf_edge hn3 h0 h1
    · have hn' : (n : ℝ) ≤ 3 := by exact_mod_cast hn3
      have ht4 : t = 4 := by linarith
      have : (n : ℝ) = 3 := by linarith
      have hn3' : n = 3 := by exact_mod_cast this
      subst ht4 hn3'
      norm_num [pointOf, edgePt]
      ring
  · have hn4 : n % 4 = n - 4 := by omega
    have hn' : ((n - 4 : ℕ) : ℝ) = n - 4 := by
      rw [Nat.cast_sub (by omega)]; norm_num
    have h4 : (4 : ℝ) ≤ n := by exact_mod_cast (by omega : 4 ≤ n)
    rw [ite_eq_right (by linarith), hn4,
      pointOf_edge (n := n - 4) (by omega) (by rw [hn']; linarith) (by rw [hn']; linarith), hn']
    ring_nf

theorem cross2_walkPt {l h a b : ℝ} {n : ℕ} (hn : n ≤ 7) (ha0 : (n : ℝ) ≤ a) (ha1 : a ≤ n + 1)
    (hb0 : (n : ℝ) ≤ b) (hb1 : b ≤ n + 1) :
    cross2 (walkPt l h a) (walkPt l h b) = l * h / 2 * (b - a) := by
  rw [walkPt_edge hn ha0 ha1, walkPt_edge hn hb0 hb1, cross2_edgePt]
  ring

theorem corner_walkPt (l h : ℝ) {k : ℕ} (hk : k ≤ 7) : corner l h k = walkPt l h k := by
  rw [corner_eq, walkPt_edge hk le_rfl (by linarith), sub_self]

/-- The state after the corner loop has passed `j`: the walk stands at parameter `t` on the
edge `[n, n + 1]`, and its running sum is proportional to the length walked from `s1`. -/
def WalkInv (l h s1 s2' : ℝ) (j : ℕ) (st : P2 × ℝ) : Prop :=
  ∃ (t : ℝ) (n : ℕ), st.1 = walkPt l h t ∧ st.2 = l * h / 2 * (t - s1) ∧ s1 ≤ t ∧ t ≤ s2' ∧
    (t ≤ s1 ∨ t ≤ j) ∧ (n : ℝ) ≤ t ∧ t ≤ n + 1 ∧ (j ≤ n ∨ s2' ≤ n + 1)

theorem walkInv_step {l h s1 s2' : ℝ} (h8 : s2' < 8) {j : ℕ} {st : P2 × ℝ}
    (hinv : WalkInv l h s1 s2' j st) :
    WalkInv l h s1 s2' (j + 1) (cornerStep l h s1 s2' st (j + 1)) := by
  obtain ⟨t, n, hst1, hst2, hs1t, hts2, htj, hn0, hn1, hjn⟩ := hinv
  unfold cornerStep
  push_cast
  split_ifs with hskip
  · -- the corner is skipped and the walk stays put
    refine ⟨t, ?_⟩
    have htj' : t ≤ s1 ∨ t ≤ j + 1 := htj.imp_right fun h ↦ by linarith
    by_cases hc : (j + 1 ≤ n) ∨ s2' ≤ n + 1
    · exact ⟨n, hst1, hst2, hs1t, hts2, by push_cast; exact htj', hn0, hn1, by exact_mod_cast hc⟩
    · simp only [not_or, not_le] at hc
      have hjn' : j = n := by
        rcases hjn with hjn | hjn
        · omega
        · linarith [hc.2]
      subst hjn'
      rcases hskip with hskip | hskip
      · have ht : t = j + 1 := by linarith
        refine ⟨j + 1, hst1, hst2, hs1t, hts2, by push_cast; exact htj', by push_cast; linarith,
          by push_cast; linarith, Or.inl le_rfl⟩
      · exact absurd hskip (by linarith [hc.2])
  · -- the corner joins the walk
    simp only [not_or, not_le] at hskip
    obtain ⟨hk1, hk2⟩ := hskip
    have hk7 : j + 1 ≤ 7 := by
      have : ((j + 1 : ℕ) : ℝ) < 8 := by push_cast; linarith
      exact Nat.lt_succ_iff.mp (by exact_mod_cast this)
    have hjt : (j : ℝ) ≤ t := by
      rcases hjn with hjn | hjn
      · exact le_trans (by exact_mod_cast hjn) hn0
      · have : ((j + 1 : ℕ) : ℝ) < n + 1 := by push_cast; linarith
        have : j + 1 < n + 1 := by exact_mod_cast this
        have : j < n := by omega
        exact le_trans (by exact_mod_cast this.le) hn0
    have htk : t ≤ j + 1 := by rcases htj with h | h <;> linarith
    refine ⟨j + 1, j + 1, ?_, ?_, hk1.le, hk2.le, Or.inr (by push_cast; exact le_rfl),
      by push_cast; exact le_rfl, by push_cast; linarith, Or.inl le_rfl⟩
    · simp only
      rw [← Nat.cast_succ, corner_walkPt l h hk7]
    · simp only
      have hc := cross2_walkPt (l := l) (h := h) (n := j) (by omega) hjt htk (by linarith) le_rfl
      rw [← Nat.cast_succ, corner_walkPt l h hk7, hst1, hst2]
      push_cast at hc ⊢
      rw [hc]
      ring

theorem walkInv_foldl {l h s1 s2' : ℝ} (h8 : s2' < 8) :
    ∀ (m j : ℕ) (st : P2 × ℝ), WalkInv l h s1 s2' j st →
      WalkInv l h s1 s2' (j + m) ((List.range' (j + 1) m).foldl (cornerStep l h s1 s2') st) := by
  intro m
  induction m with
  | zero => intro j st hinv; simpa using hinv
  | succ m ih =>
    intro j st hinv
    rw [List.range'_succ, List.foldl_cons, show j + (m + 1) = (j + 1) + m by omega]
    exact ih (j + 1) _ (walkInv_step h8 hinv)

/-- For parameters in `[0, 4)`, the corner walk sums to the length walked, so the shoelace
sum is the walk term plus the closing chord term. -/
theorem chordArea_eq {l h s1 s2 : ℝ} (hs : s1 ∈ Set.Ico 0 4) (ht : s2 ∈ Set.Ico 0 4) :
    chordArea l h s1 s2 =
      l * h / 2 * ((if s2 < s1 then s2 + 4 else s2) - s1) +
        cross2 (pointOf l h s2) (pointOf l h s1) := by
  set s2' := if s2 < s1 then s2 + 4 else s2 with hs2'
  have hs12 : s1 ≤ s2' := by rw [hs2']; split_ifs <;> linarith [hs.2, ht.1]
  have h8 : s2' < 8 := by rw [hs2']; split_ifs <;> linarith [hs.2, ht.2]
  have hq2 : pointOf l h s2 = walkPt l h s2' := by
    rw [hs2']; unfold walkPt; split_ifs <;> first | (exfalso; linarith [ht.2, ht.1]) | ring_nf
  have hinit : WalkInv l h s1 s2' 0 (pointOf l h s1, 0) :=
    ⟨s1, ⌊s1⌋₊, by simp [walkPt, hs.2], by ring, le_rfl, hs12, Or.inl le_rfl,
      Nat.floor_le hs.1, (Nat.lt_floor_add_one s1).le, Or.inl (Nat.zero_le _)⟩
  obtain ⟨t, n, hst1, hst2, hs1t, hts2, -, hn0, hn1, hjn⟩ := walkInv_foldl h8 7 0 _ hinit
  have hn7 : n ≤ 7 := by
    have : (n : ℝ) < 8 := by linarith
    exact Nat.lt_succ_iff.mp (by exact_mod_cast this)
  have hs2n : s2' ≤ n + 1 := by
    rcases hjn with hjn | hjn
    · have : n = 7 := by omega
      subst this; push_cast; linarith
    · exact hjn
  simp only [chordArea, ← hs2']
  rw [hst1, hst2, hq2, cross2_walkPt hn7 hn0 hn1 (by linarith) hs2n]
  ring

/-! ### Chord areas -/

/-- The walk runs counter-clockwise, so the signed sum is nonnegative and `abs` in
`intersecting_area` changes nothing. -/
theorem chordArea_nonneg {l h s1 s2 : ℝ} (hl : 0 < l) (hh : 0 < h) (hs : s1 ∈ Set.Ico 0 4)
    (ht : s2 ∈ Set.Ico 0 4) : 0 ≤ chordArea l h s1 s2 := by
  rw [chordArea_eq hs ht]
  obtain ⟨m, hm, hm0, hm1⟩ := exists_edge hs
  obtain ⟨n, hn, hn0, hn1⟩ := exists_edge ht
  rw [pointOf_edge hm hm0 hm1.le, pointOf_edge hn hn0 hn1.le]
  obtain ⟨u, rfl⟩ : ∃ u, s1 = m + u := ⟨s1 - m, by ring⟩
  obtain ⟨v, rfl⟩ : ∃ v, s2 = n + v := ⟨s2 - n, by ring⟩
  have hu0 : 0 ≤ u := by linarith
  have hu1 : 0 ≤ 1 - u := by linarith
  have hv0 : 0 ≤ v := by linarith
  have hv1 : 0 ≤ 1 - v := by linarith
  have hlh : 0 ≤ l * h := by positivity
  have k1 := mul_nonneg (mul_nonneg hlh hu0) hv0
  have k2 := mul_nonneg (mul_nonneg hlh hu0) hv1
  have k3 := mul_nonneg (mul_nonneg hlh hu1) hv0
  have k4 := mul_nonneg (mul_nonneg hlh hu1) hv1
  simp only [add_sub_cancel_left]
  interval_cases m <;> interval_cases n <;> push_cast at * <;> split_ifs <;>
    simp only [edgePt, cross2] <;> linarith

/-- The two pieces a chord cuts the rectangle into have complementary areas. -/
theorem chordArea_compl {l h s1 s2 : ℝ} (hs : s1 ∈ Set.Ico 0 4) (ht : s2 ∈ Set.Ico 0 4)
    (hne : s1 ≠ s2) : chordArea l h s1 s2 + chordArea l h s2 s1 = 2 * (l * h) := by
  rw [chordArea_eq hs ht, chordArea_eq ht hs, cross2_antisymm (pointOf l h s1)]
  rcases lt_or_gt_of_ne hne with h12 | h12
  · rw [ite_eq_right (by linarith), ite_eq_left h12]; ring
  · rw [ite_eq_left h12, ite_eq_right (by linarith)]; ring

/-- Coincident chord endpoints visit no corner and enclose nothing in either direction, so
the two areas do not sum to the area of the rectangle. -/
theorem chordArea_self {l h s : ℝ} : chordArea l h s s = 0 := by
  have hstep : ∀ (st : P2 × ℝ) (k : ℕ), cornerStep l h s s st k = st := fun st k ↦ by
    simp [cornerStep, le_total]
  simp only [chordArea, lt_self_iff_false, ite_false]
  rw [List.foldl_fixed' (fun k ↦ hstep _ k)]
  simp [cross2]
  ring

end GG
