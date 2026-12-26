import Mathlib

/-! The cubed-sphere panel maps `cubedsphere_direction` and `cubedsphere_locate` of
`src/cubedsphere.jl` in exact arithmetic. Panels are numbered `0, …, 5` here and `1, …, 6` in Julia.

`direction ∘ locate` is normalization for every nonzero direction. `locate ∘ direction` is the
identity on the open panels only: an edge or a corner belongs to several panels, and `locate`
returns the first of them (`locate_direction_edge`). -/

namespace GG

open Real

abbrev P3 := ℝ × ℝ × ℝ

def dot (u v : P3) : ℝ := u.1 * v.1 + u.2.1 * v.2.1 + u.2.2 * v.2.2

def cross (u v : P3) : P3 :=
  (u.2.1 * v.2.2 - u.2.2 * v.2.1, u.2.2 * v.1 - u.1 * v.2.2, u.1 * v.2.1 - u.2.1 * v.1)

-- models `CubedSphereFrames`, src/cubedsphere.jl
structure Frames where
  n : Fin 6 → P3
  e1 : Fin 6 → P3
  e2 : Fin 6 → P3

-- models the default `CubedSphereFrames()`, src/cubedsphere.jl
def canonical : Frames where
  n := ![(1, 0, 0), (0, 1, 0), (-1, 0, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1)]
  e1 := ![(0, 1, 0), (-1, 0, 0), (0, -1, 0), (1, 0, 0), (1, 0, 0), (0, 1, 0)]
  e2 := ![(0, 0, 1), (0, 0, 1), (0, 0, 1), (0, 0, 1), (0, 1, 0), (1, 0, 0)]

/-- `u`, `v`, `w` are orthonormal. -/
structure IsFrame (u v w : P3) : Prop where
  uu : dot u u = 1
  vv : dot v v = 1
  ww : dot w w = 1
  uv : dot u v = 0
  uw : dot u w = 0
  vw : dot v w = 0

/-- Every panel frame is orthonormal, and the panel centers are the six distinct directions
`±n p`, `±e1 p`, `±e2 p` of each panel `p`. -/
structure CubeAligned (F : Frames) : Prop where
  frame : ∀ p, IsFrame (F.n p) (F.e1 p) (F.e2 p)
  inj : Function.Injective F.n
  neg_n : ∀ p, ∃ q, -F.n p = F.n q
  e1 : ∀ p, ∃ q, F.e1 p = F.n q
  neg_e1 : ∀ p, ∃ q, -F.e1 p = F.n q
  e2 : ∀ p, ∃ q, F.e2 p = F.n q
  neg_e2 : ∀ p, ∃ q, -F.e2 p = F.n q

/-- `d` scaled to unit length. -/
noncomputable def normalize (d : P3) : P3 := (√(dot d d))⁻¹ • d

/-- The point of the plane tangent to panel `p` at its center, with coordinates `s`, `t`. -/
def tangentPoint (F : Frames) (p : Fin 6) (s t : ℝ) : P3 := F.n p + s • F.e1 p + t • F.e2 p

/-- The tangent-plane coordinate `tan ((2a - 1) π/4)` of the logical coordinate `a`. -/
noncomputable def tanCoord (a : ℝ) : ℝ := tan ((2 * a - 1) * (π / 4))

-- models `cubedsphere_direction`, src/cubedsphere.jl
noncomputable def direction (F : Frames) (p : Fin 6) (a b : ℝ) : P3 :=
  normalize (tangentPoint F p (tanCoord a) (tanCoord b))

open Classical in
-- models the loop body of `cubedsphere_locate`, src/cubedsphere.jl, on the state `(p, c)`
noncomputable def panelStep (F : Frames) (d : P3) (s : Fin 6 × ℝ) (k : Fin 6) : Fin 6 × ℝ :=
  if s.2 < dot (F.n k) d then (k, dot (F.n k) d) else s

-- models the loop of `cubedsphere_locate`, src/cubedsphere.jl: the final state `(p, c)`
noncomputable def panelMax (F : Frames) (d : P3) : Fin 6 × ℝ :=
  [1, 2, 3, 4, 5].foldl (panelStep F d) (0, dot (F.n 0) d)

/-- The logical coordinate of the tangent-plane coordinate `t`, inverse of `tanCoord`. -/
noncomputable def logicalCoord (t : ℝ) : ℝ := arctan t / (π / 2) + 1 / 2

-- models the coordinates `(a, b)` of `cubedsphere_locate`, src/cubedsphere.jl, before `clamp`
noncomputable def rawCoords (F : Frames) (d : P3) : ℝ × ℝ :=
  (logicalCoord (dot (F.e1 (panelMax F d).1) d / (panelMax F d).2),
   logicalCoord (dot (F.e2 (panelMax F d).1) d / (panelMax F d).2))

-- models `clamp(x, 0, 1)`
noncomputable def clamp01 (x : ℝ) : ℝ := max 0 (min x 1)

-- models `cubedsphere_locate`, src/cubedsphere.jl
noncomputable def locate (F : Frames) (d : P3) : Fin 6 × ℝ × ℝ :=
  ((panelMax F d).1, clamp01 (rawCoords F d).1, clamp01 (rawCoords F d).2)

/-! ### Dot product and orthonormal frames -/

theorem dot_comm (u v : P3) : dot u v = dot v u := by simp only [dot]; ring

theorem dot_add_right (u v w : P3) : dot u (v + w) = dot u v + dot u w := by
  simp only [dot, Prod.fst_add, Prod.snd_add]; ring

theorem dot_smul_right (k : ℝ) (u v : P3) : dot u (k • v) = k * dot u v := by
  simp only [dot, Prod.smul_fst, Prod.smul_snd, smul_eq_mul]; ring

theorem dot_smul_left (k : ℝ) (u v : P3) : dot (k • u) v = k * dot u v := by
  rw [dot_comm, dot_smul_right, dot_comm]

theorem dot_neg_left (u v : P3) : dot (-u) v = -dot u v := by
  simp only [dot, Prod.fst_neg, Prod.snd_neg]; ring

theorem dot_neg_right (u v : P3) : dot u (-v) = -dot u v := by
  rw [dot_comm, dot_neg_left, dot_comm]

/-- An orthonormal triple is a basis: `d` is the sum of its projections. -/
theorem IsFrame.expand {u v w : P3} (h : IsFrame u v w) (d : P3) :
    d = dot u d • u + dot v d • v + dot w d • w := by
  obtain ⟨u1, u2, u3⟩ := u
  obtain ⟨v1, v2, v3⟩ := v
  obtain ⟨w1, w2, w3⟩ := w
  obtain ⟨uu, vv, ww, uv, uw, vw⟩ := h
  simp only [dot] at uu vv ww uv uw vw
  let M : Matrix (Fin 3) (Fin 3) ℝ := !![u1, u2, u3; v1, v2, v3; w1, w2, w3]
  have h1 : M * M.transpose = 1 := by
    ext i j
    fin_cases i <;> fin_cases j <;>
      simp [M, Matrix.mul_apply, Fin.sum_univ_three] <;> linarith
  have h2 : M.transpose * M = 1 := mul_eq_one_comm.mp h1
  have e (i j : Fin 3) := congrFun (congrFun h2 i) j
  have e00 := e 0 0
  have e01 := e 0 1
  have e02 := e 0 2
  have e11 := e 1 1
  have e12 := e 1 2
  have e22 := e 2 2
  simp [M, Matrix.mul_apply, Fin.sum_univ_three] at e00 e01 e02 e11 e12 e22
  obtain ⟨x, y, z⟩ := d
  ext <;> simp only [dot, Prod.fst_add, Prod.snd_add, Prod.smul_fst, Prod.smul_snd, smul_eq_mul]
  · linear_combination -x * e00 - y * e01 - z * e02
  · linear_combination -x * e01 - y * e11 - z * e12
  · linear_combination -x * e02 - y * e12 - z * e22

section tangentPoint

variable {F : Frames} {p : Fin 6} (h : IsFrame (F.n p) (F.e1 p) (F.e2 p)) (s t : ℝ)
include h

theorem dot_n_tangentPoint : dot (F.n p) (tangentPoint F p s t) = 1 := by
  simp [tangentPoint, dot_add_right, dot_smul_right, h.uu, h.uv, h.uw]

theorem dot_e1_tangentPoint : dot (F.e1 p) (tangentPoint F p s t) = s := by
  simp [tangentPoint, dot_add_right, dot_smul_right, h.vv, h.vw, dot_comm (F.e1 p) (F.n p), h.uv]

theorem dot_e2_tangentPoint : dot (F.e2 p) (tangentPoint F p s t) = t := by
  simp [tangentPoint, dot_add_right, dot_smul_right, h.ww, dot_comm (F.e2 p) (F.n p), h.uw,
    dot_comm (F.e2 p) (F.e1 p), h.vw]

theorem dot_self_tangentPoint :
    dot (tangentPoint F p s t) (tangentPoint F p s t) = 1 + s ^ 2 + t ^ 2 := by
  have e : dot (tangentPoint F p s t) (tangentPoint F p s t) =
      dot (tangentPoint F p s t) (F.n p + s • F.e1 p + t • F.e2 p) := rfl
  rw [e, dot_add_right, dot_add_right, dot_smul_right, dot_smul_right, dot_comm _ (F.n p),
    dot_comm _ (F.e1 p), dot_comm _ (F.e2 p), dot_n_tangentPoint h, dot_e1_tangentPoint h,
    dot_e2_tangentPoint h]
  ring

end tangentPoint

theorem normalize_smul {k : ℝ} (hk : 0 < k) (d : P3) : normalize (k • d) = normalize d := by
  rw [normalize, normalize, dot_smul_left, dot_smul_right, ← mul_assoc,
    sqrt_mul (mul_self_nonneg k), sqrt_mul_self hk.le, smul_smul, mul_inv]
  congr 1
  field_simp

/-! ### The canonical frames -/

theorem canonical_cubeAligned : CubeAligned canonical where
  frame p := by fin_cases p <;> constructor <;> simp [canonical, dot]
  inj p q h := by
    fin_cases p <;> fin_cases q <;> first | rfl | (exfalso; norm_num [canonical] at h)
  neg_n p := by
    fin_cases p
    exacts [⟨2, by simp [canonical]⟩, ⟨3, by simp [canonical]⟩, ⟨0, by simp [canonical]⟩,
      ⟨1, by simp [canonical]⟩, ⟨5, by simp [canonical]⟩, ⟨4, by simp [canonical]⟩]
  e1 p := by
    fin_cases p
    exacts [⟨1, by simp [canonical]⟩, ⟨2, by simp [canonical]⟩, ⟨3, by simp [canonical]⟩,
      ⟨0, by simp [canonical]⟩, ⟨0, by simp [canonical]⟩, ⟨1, by simp [canonical]⟩]
  neg_e1 p := by
    fin_cases p
    exacts [⟨3, by simp [canonical]⟩, ⟨0, by simp [canonical]⟩, ⟨1, by simp [canonical]⟩,
      ⟨2, by simp [canonical]⟩, ⟨2, by simp [canonical]⟩, ⟨3, by simp [canonical]⟩]
  e2 p := by
    fin_cases p
    exacts [⟨4, by simp [canonical]⟩, ⟨4, by simp [canonical]⟩, ⟨4, by simp [canonical]⟩,
      ⟨4, by simp [canonical]⟩, ⟨1, by simp [canonical]⟩, ⟨0, by simp [canonical]⟩]
  neg_e2 p := by
    fin_cases p
    exacts [⟨5, by simp [canonical]⟩, ⟨5, by simp [canonical]⟩, ⟨5, by simp [canonical]⟩,
      ⟨5, by simp [canonical]⟩, ⟨3, by simp [canonical]⟩, ⟨2, by simp [canonical]⟩]

theorem canonical_rightHanded (p : Fin 6) :
    canonical.n p = cross (canonical.e1 p) (canonical.e2 p) := by
  fin_cases p <;> simp [canonical, cross]

/-! ### The panel centers are the axes of every panel -/

/-- The six directions `±n p`, `±e1 p`, `±e2 p`. -/
def axes (F : Frames) (p : Fin 6) : Fin 6 → P3 :=
  ![F.n p, -F.n p, F.e1 p, -F.e1 p, F.e2 p, -F.e2 p]

theorem axes_injective {F : Frames} {p : Fin 6} (h : IsFrame (F.n p) (F.e1 p) (F.e2 p)) :
    Function.Injective (axes F p) := by
  intro i j hij
  have hd := And.intro (congrArg (dot (F.n p)) hij)
    (And.intro (congrArg (dot (F.e1 p)) hij) (congrArg (dot (F.e2 p)) hij))
  fin_cases i <;> fin_cases j <;> first
    | rfl
    | (exfalso
       norm_num [axes, dot_neg_right, h.uu, h.vv, h.ww, h.uv, h.uw, h.vw,
         dot_comm (F.e1 p) (F.n p), dot_comm (F.e2 p) (F.n p), dot_comm (F.e2 p) (F.e1 p)]
         at hd)

/-- Six distinct axes among six centers leave no other center, and no repeated one: the
injectivity of `n` in `CubeAligned` follows from its other conditions. -/
theorem axes_cover {F : Frames} {p : Fin 6} (h : IsFrame (F.n p) (F.e1 p) (F.e2 p))
    (hx : ∀ i, ∃ q, axes F p i = F.n q) :
    Function.Injective F.n ∧ ∀ q, ∃ i, F.n q = axes F p i := by
  choose σ hσ using hx
  have hinj : Function.Injective σ := fun i j hij ↦
    axes_injective h (by rw [hσ, hσ, hij])
  have hsurj := Finite.surjective_of_injective hinj
  refine ⟨fun q r hqr ↦ ?_, fun q ↦ ?_⟩
  · obtain ⟨i, rfl⟩ := hsurj q
    obtain ⟨j, rfl⟩ := hsurj r
    rw [← hσ, ← hσ] at hqr
    rw [axes_injective h hqr]
  · obtain ⟨i, rfl⟩ := hsurj q
    exact ⟨i, (hσ i).symm⟩

theorem CubeAligned.exists_axis {F : Frames} (h : CubeAligned F) (p q : Fin 6) :
    ∃ i, F.n q = axes F p i := by
  refine (axes_cover (h.frame p) fun i ↦ ?_).2 q
  fin_cases i
  exacts [⟨p, rfl⟩, h.neg_n p, h.e1 p, h.neg_e1 p, h.e2 p, h.neg_e2 p]

/-! ### The panel loop -/

theorem foldl_panelStep (F : Frames) (d : P3) (l : List (Fin 6)) (s : Fin 6 × ℝ)
    (hs : s.2 = dot (F.n s.1) d) :
    (l.foldl (panelStep F d) s).2 = dot (F.n (l.foldl (panelStep F d) s).1) d ∧
      s.2 ≤ (l.foldl (panelStep F d) s).2 ∧
      ∀ k ∈ l, dot (F.n k) d ≤ (l.foldl (panelStep F d) s).2 := by
  induction l generalizing s with
  | nil => simp [hs]
  | cons k l ih =>
    have hk : (panelStep F d s k).2 = dot (F.n (panelStep F d s k).1) d ∧
        s.2 ≤ (panelStep F d s k).2 ∧ dot (F.n k) d ≤ (panelStep F d s k).2 := by
      unfold panelStep
      split_ifs with h
      · exact ⟨rfl, h.le, le_rfl⟩
      · exact ⟨hs, le_rfl, not_lt.mp h⟩
    obtain ⟨h1, h2, h3⟩ := ih _ hk.1
    simp only [List.foldl_cons, List.forall_mem_cons]
    exact ⟨h1, hk.2.1.trans h2, hk.2.2.trans h2, h3⟩

theorem panelMax_snd (F : Frames) (d : P3) : (panelMax F d).2 = dot (F.n (panelMax F d).1) d :=
  (foldl_panelStep F d _ _ rfl).1

theorem le_panelMax (F : Frames) (d : P3) (k : Fin 6) : dot (F.n k) d ≤ (panelMax F d).2 := by
  obtain ⟨-, h0, h⟩ := foldl_panelStep F d [1, 2, 3, 4, 5] (0, dot (F.n 0) d) rfl
  fin_cases k
  · exact h0
  all_goals exact h _ (by simp)

/-- On a tie the loop keeps the first panel. -/
theorem lt_panelMax_of_lt (F : Frames) (d : P3) {k : Fin 6} (hk : k < (panelMax F d).1) :
    dot (F.n k) d < (panelMax F d).2 := by
  revert hk
  simp only [panelMax, List.foldl_cons, List.foldl_nil, panelStep]
  split_ifs <;> fin_cases k <;> intro hk <;>
    dsimp only [Fin.zero_eta, Fin.mk_one, Fin.reduceFinMk] at * <;> first
    | linarith
    | exact absurd hk (by decide)

theorem panelMax_eq_of_lt {F : Frames} {d : P3} {q : Fin 6}
    (h : ∀ k ≠ q, dot (F.n k) d < dot (F.n q) d) : (panelMax F d).1 = q := by
  by_contra hne
  have h1 := h _ hne
  rw [← panelMax_snd] at h1
  exact h1.not_ge (le_panelMax F d q)

theorem panelMax_smul (F : Frames) {k : ℝ} (hk : 0 < k) (d : P3) :
    panelMax F (k • d) = ((panelMax F d).1, k * (panelMax F d).2) := by
  have step (s : Fin 6 × ℝ) (j : Fin 6) : panelStep F (k • d) (s.1, k * s.2) j =
      ((panelStep F d s j).1, k * (panelStep F d s j).2) := by
    simp only [panelStep, dot_smul_right, mul_lt_mul_iff_right₀ hk]
    split_ifs <;> rfl
  have fold (l : List (Fin 6)) (s : Fin 6 × ℝ) :
      l.foldl (panelStep F (k • d)) (s.1, k * s.2) =
        ((l.foldl (panelStep F d) s).1, k * (l.foldl (panelStep F d) s).2) := by
    induction l generalizing s with
    | nil => rfl
    | cons j l ih => rw [List.foldl_cons, List.foldl_cons, step, ih]
  rw [panelMax, dot_smul_right]
  exact fold _ (0, dot (F.n 0) d)

theorem rawCoords_smul (F : Frames) {k : ℝ} (hk : 0 < k) (d : P3) :
    rawCoords F (k • d) = rawCoords F d := by
  simp only [rawCoords, panelMax_smul F hk, dot_smul_right, mul_div_mul_left _ _ hk.ne']

/-- `locate` depends on the direction of `d` only, so `d` need not be normalized. -/
theorem locate_scale (F : Frames) {k : ℝ} (hk : 0 < k) (d : P3) :
    locate F (k • d) = locate F d := by
  simp only [locate, rawCoords_smul F hk, panelMax_smul F hk]

/-! ### Coordinates -/

theorem tanCoord_logicalCoord (t : ℝ) : tanCoord (logicalCoord t) = t := by
  have : (2 * logicalCoord t - 1) * (π / 4) = arctan t := by
    unfold logicalCoord; field_simp; ring
  rw [tanCoord, this, tan_arctan]

theorem logicalCoord_tanCoord {a : ℝ} (h : |2 * a - 1| < 2) : logicalCoord (tanCoord a) = a := by
  obtain ⟨h1, h2⟩ := abs_lt.mp h
  have hπ := pi_pos
  rw [logicalCoord, tanCoord, arctan_tan (by nlinarith) (by nlinarith)]
  field_simp
  ring

theorem logicalCoord_mem {t : ℝ} (h : |t| ≤ 1) : logicalCoord t ∈ Set.Icc (0 : ℝ) 1 := by
  obtain ⟨h1, h2⟩ := abs_le.mp h
  have hπ := pi_pos
  have l := arctan_mono h1
  have u := arctan_mono h2
  rw [arctan_neg, arctan_one] at l
  rw [arctan_one] at u
  have e : logicalCoord t = (2 * arctan t + π / 2) / π := by unfold logicalCoord; field_simp
  rw [e]
  exact ⟨div_nonneg (by linarith) hπ.le, (div_le_one hπ).mpr (by linarith)⟩

theorem abs_tanCoord_lt {a : ℝ} (h : a ∈ Set.Ioo (0 : ℝ) 1) : |tanCoord a| < 1 := by
  obtain ⟨h0, h1⟩ := h
  have hπ := pi_pos
  have l : tan (-(π / 4)) < tanCoord a :=
    tan_lt_tan_of_lt_of_lt_pi_div_two (by linarith) (by nlinarith) (by nlinarith)
  have u : tanCoord a < tan (π / 4) :=
    tan_lt_tan_of_lt_of_lt_pi_div_two (by nlinarith) (by linarith) (by nlinarith)
  rw [tan_neg, tan_pi_div_four] at l
  rw [tan_pi_div_four] at u
  exact abs_lt.mpr ⟨l, u⟩

theorem one_lt_tanCoord {a : ℝ} (h1 : 1 < a) (h2 : a < 3 / 2) : 1 < tanCoord a := by
  have hπ := pi_pos
  have l : tan (π / 4) < tanCoord a :=
    tan_lt_tan_of_lt_of_lt_pi_div_two (by linarith) (by nlinarith) (by nlinarith)
  rwa [tan_pi_div_four] at l

theorem clamp01_of_mem {x : ℝ} (h : x ∈ Set.Icc (0 : ℝ) 1) : clamp01 x = x := by
  rw [clamp01, min_eq_left h.2, max_eq_right h.1]

/-! ### The two maps -/

/-- The direction is a unit vector. In Lean `tan` is total; in Julia `|2a - 1| < 2` and
`|2b - 1| < 2` keep the angles away from its poles. -/
theorem direction_unit {F : Frames} {p : Fin 6} (h : IsFrame (F.n p) (F.e1 p) (F.e2 p))
    (a b : ℝ) : dot (direction F p a b) (direction F p a b) = 1 := by
  have hpos : 0 < 1 + tanCoord a ^ 2 + tanCoord b ^ 2 := by positivity
  rw [direction, normalize, dot_smul_left, dot_smul_right, dot_self_tangentPoint h, ← mul_assoc,
    ← mul_inv, mul_self_sqrt hpos.le, inv_mul_cancel₀ hpos.ne']

theorem abs_dot_le_panelMax {F : Frames} (h : CubeAligned F) (d : P3) (p : Fin 6) :
    |dot (F.n p) d| ≤ (panelMax F d).2 ∧ |dot (F.e1 p) d| ≤ (panelMax F d).2 ∧
      |dot (F.e2 p) d| ≤ (panelMax F d).2 := by
  have key {u : P3} (h1 : ∃ q, u = F.n q) (h2 : ∃ q, -u = F.n q) :
      |dot u d| ≤ (panelMax F d).2 := by
    obtain ⟨q, hq⟩ := h1
    obtain ⟨r, hr⟩ := h2
    rw [abs_le', ← dot_neg_left, hr, hq]
    exact ⟨le_panelMax F d q, le_panelMax F d r⟩
  exact ⟨key ⟨p, rfl⟩ (h.neg_n p), key (h.e1 p) (h.neg_e1 p), key (h.e2 p) (h.neg_e2 p)⟩

theorem locate_pos {F : Frames} (h : CubeAligned F) {d : P3} (hd : d ≠ 0) :
    0 < (panelMax F d).2 := by
  by_contra hc
  obtain ⟨h0, h1, h2⟩ := abs_dot_le_panelMax h d 0
  have z {x : ℝ} (hx : |x| ≤ (panelMax F d).2) : x = 0 :=
    abs_nonpos_iff.mp (hx.trans (not_lt.mp hc))
  apply hd
  rw [(h.frame 0).expand d, z h0, z h1, z h2]
  simp

/-- With `locate_pos`: the check `c > 0` rejects the zero direction and no other. -/
theorem panelMax_zero (F : Frames) : (panelMax F 0).2 = 0 := by
  rw [panelMax_snd]; simp [dot]

theorem locate_range {F : Frames} (h : CubeAligned F) {d : P3} (hd : d ≠ 0) :
    (rawCoords F d).1 ∈ Set.Icc (0 : ℝ) 1 ∧ (rawCoords F d).2 ∈ Set.Icc (0 : ℝ) 1 := by
  have hc := locate_pos h hd
  obtain ⟨-, h1, h2⟩ := abs_dot_le_panelMax h d (panelMax F d).1
  constructor <;> apply logicalCoord_mem <;> rw [abs_div, abs_of_pos hc, div_le_one hc]
  exacts [h1, h2]

theorem locate_eq {F : Frames} (h : CubeAligned F) {d : P3} (hd : d ≠ 0) :
    locate F d = ((panelMax F d).1, rawCoords F d) := by
  obtain ⟨h1, h2⟩ := locate_range h hd
  rw [locate, clamp01_of_mem h1, clamp01_of_mem h2]

theorem direction_locate {F : Frames} (h : CubeAligned F) {d : P3} (hd : d ≠ 0) :
    direction F (locate F d).1 (locate F d).2.1 (locate F d).2.2 = normalize d := by
  have hc := locate_pos h hd
  have hx := (h.frame (panelMax F d).1).expand d
  rw [← panelMax_snd] at hx
  rw [locate_eq h hd, direction, rawCoords, tanCoord_logicalCoord, tanCoord_logicalCoord,
    ← normalize_smul hc]
  congr 1
  conv_rhs => rw [hx]
  rw [tangentPoint, smul_add, smul_add, smul_smul, smul_smul, mul_div_cancel₀ _ hc.ne',
    mul_div_cancel₀ _ hc.ne']

/-- A center that dominates the other five axes of panel `p` is the selected panel. -/
theorem panelMax_tangentPoint {F : Frames} (h : CubeAligned F) {p q : Fin 6} {s t : ℝ}
    (hq : ∀ i, axes F p i ≠ F.n q →
      ![1, -1, s, -s, t, -t] i < dot (F.n q) (tangentPoint F p s t)) :
    (panelMax F (tangentPoint F p s t)).1 = q := by
  refine panelMax_eq_of_lt fun k hk ↦ ?_
  obtain ⟨i, hi⟩ := h.exists_axis p k
  have hv : dot (F.n k) (tangentPoint F p s t) = ![1, -1, s, -s, t, -t] i := by
    have f := h.frame p
    rw [hi]
    fin_cases i <;> simp [axes, dot_neg_left, dot_n_tangentPoint f, dot_e1_tangentPoint f,
      dot_e2_tangentPoint f]
  rw [hv]
  exact hq i fun e ↦ hk (h.inj (hi.trans e))

theorem locate_normalize {F : Frames} (h : CubeAligned F) (p : Fin 6) (s t : ℝ) :
    locate F (normalize (tangentPoint F p s t)) = locate F (tangentPoint F p s t) := by
  apply locate_scale
  rw [dot_self_tangentPoint (h.frame p)]
  positivity

theorem locate_direction_interior {F : Frames} (h : CubeAligned F) (p : Fin 6) {a b : ℝ}
    (ha : a ∈ Set.Ioo (0 : ℝ) 1) (hb : b ∈ Set.Ioo (0 : ℝ) 1) :
    locate F (direction F p a b) = (p, a, b) := by
  have f := h.frame p
  obtain ⟨a1, a2⟩ := abs_lt.mp (abs_tanCoord_lt ha)
  obtain ⟨b1, b2⟩ := abs_lt.mp (abs_tanCoord_lt hb)
  have hp : (panelMax F (tangentPoint F p (tanCoord a) (tanCoord b))).1 = p := by
    refine panelMax_tangentPoint h fun i hi ↦ ?_
    rw [dot_n_tangentPoint f]
    fin_cases i
    exacts [absurd rfl hi, by simp, by simpa using a2, by simp; linarith, by simpa using b2,
      by simp; linarith]
  have ha' : |2 * a - 1| < 2 := abs_lt.mpr ⟨by linarith [ha.1], by linarith [ha.2]⟩
  have hb' : |2 * b - 1| < 2 := abs_lt.mpr ⟨by linarith [hb.1], by linarith [hb.2]⟩
  rw [direction, locate_normalize h, locate, rawCoords, panelMax_snd, hp, dot_n_tangentPoint f,
    dot_e1_tangentPoint f, dot_e2_tangentPoint f, div_one, div_one, logicalCoord_tanCoord ha',
    logicalCoord_tanCoord hb', clamp01_of_mem (Set.Ioo_subset_Icc_self ha),
    clamp01_of_mem (Set.Ioo_subset_Icc_self hb)]

/-- Past the edge `a = 1` of panel `p`, `locate` selects the neighbor centered on `e1 p`. -/
theorem locate_direction_past_edge {F : Frames} (h : CubeAligned F) {p q : Fin 6}
    (hq : F.n q = F.e1 p) {a b : ℝ} (h1 : 1 < a) (h2 : a < 3 / 2)
    (hb : |tanCoord b| < tanCoord a) : (locate F (direction F p a b)).1 = q := by
  have ha := one_lt_tanCoord h1 h2
  obtain ⟨b1, b2⟩ := abs_lt.mp hb
  rw [direction, locate_normalize h]
  refine panelMax_tangentPoint h fun i hi ↦ ?_
  rw [hq, dot_e1_tangentPoint (h.frame p)]
  fin_cases i
  case «2» => exact absurd hq.symm hi
  all_goals (simp; linarith)

/-- The restriction to open panels in `locate_direction_interior` is needed: the midpoint of the
edge `a = 0` of panel `1` is located on panel `0`. -/
theorem locate_direction_edge : (locate canonical (direction canonical 1 0 (1 / 2))).1 = 0 := by
  have h0 : tanCoord 0 = -1 := by
    rw [tanCoord, show (2 * 0 - 1) * (π / 4) = -(π / 4) by ring, tan_neg, tan_pi_div_four]
  have h1 : tanCoord (1 / 2) = 0 := by simp [tanCoord]
  rw [direction, locate_normalize canonical_cubeAligned, h0, h1]
  norm_num [locate, panelMax, panelStep, tangentPoint, canonical, dot]

end GG
