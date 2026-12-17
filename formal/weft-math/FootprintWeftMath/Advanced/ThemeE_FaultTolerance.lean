import Mathlib.Data.Set.Basic
import Mathlib.Data.Finset.Basic
import Mathlib.Data.Finset.Card
import FootprintWeftMath.Basic

/-!
# Theme E: Fault Tolerance & Contradiction Resilience (`k`-Fault-Tolerant Outer Sets)

Formalizes Research Question E and ChatGPT Proposal R-B from Issue #190:
`C_k(G) = ⋃_{F ⊆ G, |F| ≤ k} C*(G \ F)`.

## Epistemic Classification
- **Footprint Extension**: Formalizing `kFaultHistories` and `kFaultOuterUnits` over finite
  evidence sets `G : Finset ι` with explicit fault budget `k : Nat`, truth inclusion under
  `≤ k` faulty items, monotonicity in `k`, and the `k + 1` refutation threshold.
- **New Proposition / Theorem**:
  1. `kFaultHistories_iff_violation_count_le`: **Exact Violation-Counting Equivalence Theorem** —
     `h ∈ H_k(G) ↔ h ∈ Ω_M ∧ |{g ∈ G : h ∉ S(g)}| ≤ k`.
     This collapses the naive `∑_{j=0}^k C(|G|, j)` subset-union definition into a single
     `O(|G|)` violation count per history, with zero approximation loss!
- **New Counterexample / Witness**:
  1. `counterexample_k_plus_one_faults_excludes_truth`: If `k + 1` items are false, `C_k(G)`
     can exclude `u*`.
  2. `counterexample_common_cause_correlated_failure`: A single root-cause failure (e.g.
     Person–Device separation or 2 records derived from 1 faulty observation) that corrupts
     `k + 1` evidence items breaks `k`-fault tolerance — proving that independent fault
     budgeting must count *root sources/failure modes*, not raw record count.
-/

namespace FootprintWeftMath.Advanced.ThemeE

open FootprintWeftMath

section KFaultDefinitions

variable {Ω U ι : Type*} [DecidableEq ι]

/-- `k`-fault-tolerant consistent history set:
    `H_k(G) = {h ∈ Ω_M | ∃ F ⊆ G, |F| ≤ k ∧ ∀ g ∈ G \ F, h ∈ S g}`. -/
def kFaultHistories (modelSpace : Set Ω) (S : ι → Set Ω) (G : Finset ι) (k : Nat) : Set Ω :=
  {h ∈ modelSpace | ∃ F : Finset ι, F ⊆ G ∧ F.card ≤ k ∧ ∀ g ∈ G \ F, h ∈ S g}

/-- `k`-fault-tolerant outer confirmation-unit set `C_k(G) = proj q (H_k(G))`. -/
def kFaultOuterUnits (q : Ω → Set U) (modelSpace : Set Ω) (S : ι → Set Ω)
    (G : Finset ι) (k : Nat) : Set U :=
  proj q (kFaultHistories modelSpace S G k)

/-- Count of evidence items in `G` that falsify `h` (`h ∉ S g`). -/
noncomputable def violationCount (S : ι → Set Ω) (G : Finset ι) (h : Ω) : Nat := by
  classical
  exact (G.filter (fun g => h ∉ S g)).card

/-- [New Proposition] **Exact Violation-Counting Equivalence Theorem**:
    `h ∈ H_k(G) ↔ h ∈ Ω_M ∧ |{g ∈ G : h ∉ S g}| ≤ k`.
    Algorithmic consequence: evaluating `H_k(G)` does NOT require enumerating `C(|G|, k)`
    subsets `F ⊆ G`; checking `violationCount S G h ≤ k` is exact and `O(|G|)` per history. -/
theorem kFaultHistories_iff_violation_count_le
    (modelSpace : Set Ω) (S : ι → Set Ω) (G : Finset ι) (k : Nat) (h : Ω) :
    h ∈ kFaultHistories modelSpace S G k ↔
      h ∈ modelSpace ∧ violationCount S G h ≤ k := by
  classical
  simp only [kFaultHistories, violationCount, Set.mem_setOf_eq]
  constructor
  · rintro ⟨hm, F, hFG, hFcard, hsat⟩
    refine ⟨hm, ?_⟩
    have hsub : G.filter (fun g => h ∉ S g) ⊆ F := by
      intro g hg
      rw [Finset.mem_filter] at hg
      by_contra hgF
      exact hg.2 (hsat g (Finset.mem_sdiff.mpr ⟨hg.1, hgF⟩))
    exact (Finset.card_le_card hsub).trans hFcard
  · rintro ⟨hm, hcard⟩
    refine ⟨hm, G.filter (fun g => h ∉ S g), Finset.filter_subset _ G, hcard, ?_⟩
    intro g hg
    rw [Finset.mem_sdiff, Finset.mem_filter] at hg
    by_contra hnot
    exact hg.2 ⟨hg.1, hnot⟩

/-- [Footprint Extension] **0-Fault Tolerance Equals Exact Joint Consistency**:
    `H_0(G) = {h ∈ Ω_M | ∀ g ∈ G, h ∈ S g}`. -/
theorem kFaultHistories_zero (modelSpace : Set Ω) (S : ι → Set Ω) (G : Finset ι) :
    kFaultHistories modelSpace S G 0 = {h ∈ modelSpace | ∀ g ∈ G, h ∈ S g} := by
  ext h
  simp only [kFaultHistories, Set.mem_setOf_eq]
  constructor
  · rintro ⟨hm, F, _, hcard, hsat⟩
    have hF : F = ∅ := Finset.card_eq_zero.mp (Nat.eq_zero_of_le_zero hcard)
    subst hF
    refine ⟨hm, fun g hg => hsat g (by simpa using hg)⟩
  · rintro ⟨hm, hall⟩
    exact ⟨hm, ∅, Finset.empty_subset G, le_rfl, fun g hg => hall g (Finset.mem_sdiff.mp hg).1⟩

/-- [Footprint Extension] **Exact `k`-Fault Truth Inclusion Theorem**:
    If `h* ∈ Ω_M`, `u* ∈ q h*`, and at most `k` items in `G` are false for `h*`
    (`violationCount S G h* ≤ k`), then `u* ∈ C_k(G)`. -/
theorem kFault_truth_inclusion
    {q : Ω → Set U} {modelSpace : Set Ω} {S : ι → Set Ω} {G : Finset ι} {k : Nat}
    {hStar : Ω} {uStar : U}
    (hmod : hStar ∈ modelSpace)
    (hviol : violationCount S G hStar ≤ k)
    (hu : uStar ∈ q hStar) :
    uStar ∈ kFaultOuterUnits q modelSpace S G k := by
  refine mem_proj.mpr ⟨hStar, ?_, hu⟩
  exact (kFaultHistories_iff_violation_count_le modelSpace S G k hStar).mpr ⟨hmod, hviol⟩

/-- [Footprint Extension] **Monotonicity in Fault Budget `k`**:
    Increasing the fault tolerance budget `k₁ ≤ k₂` monotonically enlarges `C_k(G)`
    (quantifying the safety vs. candidate-set-size trade-off). -/
theorem kFault_mono_k
    (q : Ω → Set U) (modelSpace : Set Ω) (S : ι → Set Ω) (G : Finset ι)
    {k₁ k₂ : Nat} (hle : k₁ ≤ k₂) :
    kFaultOuterUnits q modelSpace S G k₁ ⊆ kFaultOuterUnits q modelSpace S G k₂ := by
  apply proj_mono
  intro h hh
  rw [kFaultHistories_iff_violation_count_le] at hh ⊢
  exact ⟨hh.1, hh.2.trans hle⟩

/-- [Footprint Extension] **Exact `k + 1` Redundancy / Refutation Threshold**:
    A history `h ∈ Ω_M` is excluded from `H_k(G)` if and only if at least `k + 1`
    distinct evidence items in `G` falsify `h`. -/
theorem kFault_refutation_iff_k_plus_one
    (modelSpace : Set Ω) (S : ι → Set Ω) (G : Finset ι) (k : Nat)
    {h : Ω} (hmod : h ∈ modelSpace) :
    h ∉ kFaultHistories modelSpace S G k ↔ k + 1 ≤ violationCount S G h := by
  rw [kFaultHistories_iff_violation_count_le]
  constructor
  · intro hnot
    have : ¬ (violationCount S G h ≤ k) := fun hle => hnot ⟨hmod, hle⟩
    omega
  · intro hge ⟨_, hle⟩
    omega

end KFaultDefinitions

/-- [New Counterexample / Witness] **`k + 1` Faults Break `k`-Fault Tolerance**:
    For `k = 1`, when 2 items in `G = {0, 1}` are both false for `h* = 0`, `C_1(G)` excludes `u* = 0`. -/
theorem counterexample_k_plus_one_faults_excludes_truth :
    ∃ (G : Finset (Fin 2)) (S : Fin 2 → Set (Fin 2)) (q : Fin 2 → Set (Fin 2)),
      (0 : Fin 2) ∈ q 0 ∧
      (0 : Fin 2) ∉ kFaultOuterUnits q Set.univ S G 1 := by
  let G : Finset (Fin 2) := {0, 1}
  let S : Fin 2 → Set (Fin 2) := fun _ => {1}
  let q : Fin 2 → Set (Fin 2) := fun h => {h}
  refine ⟨G, S, q, Set.mem_singleton 0, ?_⟩
  intro hu
  rcases mem_proj.mp hu with ⟨h, hh, huq⟩
  rw [Set.mem_singleton_iff] at huq
  subst huq
  rw [kFaultHistories_iff_violation_count_le] at hh
  have hcount : violationCount S G (0 : Fin 2) = 2 := by
    unfold violationCount
    trans G.card
    · congr 1
      ext g
      simp only [Finset.mem_filter, and_iff_left_iff_imp, S, Set.mem_singleton_iff]
      intro _
      decide
    · decide
  have hle := hh.2
  rw [hcount] at hle
  exact absurd hle (by decide)

/-- [New Counterexample / Witness] **Correlated Common-Cause Failure (Person–Device Separation)**:
    Suppose 2 evidence items `g₀, g₁` come from two different sensors (e.g., BLE beacon &
    cell tower) that both observe the SAME `Device` left behind at unit `1` while the
    `Person` is at unit `0`.
    A single physical event (Person–Device separation) causes BOTH `g₀` and `g₁` to fail
    simultaneously for `h*`, violating `k = 1` fault tolerance even though only 1 root
    cause failed! -/
theorem counterexample_common_cause_correlated_failure :
    ∃ (G : Finset (Fin 2)) (sourceOf : Fin 2 → Nat) (S : Fin 2 → Set (Fin 2)),
      sourceOf 0 = sourceOf 1 ∧
      violationCount S G (0 : Fin 2) = 2 ∧
      (0 : Fin 2) ∉ kFaultHistories Set.univ S G 1 := by
  let G : Finset (Fin 2) := {0, 1}
  let sourceOf : Fin 2 → Nat := fun _ => 42 -- same physical Device / common cause
  let S : Fin 2 → Set (Fin 2) := fun _ => {1}
  have hcount : violationCount S G (0 : Fin 2) = 2 := by
    unfold violationCount
    trans G.card
    · congr 1
      ext g
      simp only [Finset.mem_filter, and_iff_left_iff_imp, S, Set.mem_singleton_iff]
      intro _
      decide
    · decide
  refine ⟨G, sourceOf, S, rfl, hcount, ?_⟩
  rw [kFaultHistories_iff_violation_count_le]
  intro ⟨_, hle⟩
  rw [hcount] at hle
  exact absurd hle (by decide)

end FootprintWeftMath.Advanced.ThemeE
