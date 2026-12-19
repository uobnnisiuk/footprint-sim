import Mathlib.Data.Set.Basic
import Mathlib.Data.Finset.Basic
import Mathlib.Data.Finset.Card
import Mathlib.Data.Finset.Image
import FootprintWeftMath.Basic

/-!
# Phase 2 / Research 2: Generalized Common-Cause & Group Fault Models

Addresses Issue #190 (Comment 7807486798) critique of Phase 1 Theme E:
1. Explicitly distinguishes **per-history** violation counting (`O(|G|)`) from **full history
   space** search (`O(|Ω|·|G|)` for explicit enumeration).
2. Explicitly separates:
   - Record-level faults (`recordFault`)
   - Disjoint root-source / group faults (`groupFault` via `groupOf : ι → GId`)
   - **Overlapping Common-Cause / Hypergraph Faults** (`CauseModel`, where a single physical
     cause like `PersonDeviceSeparation` or `ClockDrift` can corrupt evidence across MULTIPLE
     distinct root sources, and one evidence item can be vulnerable to multiple causes!).
   - Unbounded / unknown faults (`k ≥ |Causes|`).
3. Proves:
   - `disjoint_group_fault_iff_group_count_le`: Exact `O(|G|)` per-history counting generalizes
     precisely to **disjoint** failure groups!
   - `cause_fault_iff_set_cover_causes`: Under overlapping common causes, membership is
     **exact Set Cover / Hitting Set** over causes (explaining mathematically why simple
     counting breaks when causes overlap!).
   - `counterexample_distinct_roots_same_cause_breaks_group_fault`: Even when two evidence
     records have **distinct root sources**, a single shared physical cause breaks `k = 1`
     root-group fault tolerance!
   - `counterexample_misspecified_dependency_excludes_truth`: Under-specifying `affects`
     causes false exclusion of `u*`.
   - `counterexample_unbounded_faults_trivializes_outer_set`: Without a fault budget bound,
     `H_k = Ω_M` (no exclusion is possible).

## Epistemic Classification
- **Known Theorem Application**: Hitting-Set / Set-Cover characterization of minimal diagnoses
  (Reiter 1987).
- **Footprint Extension**: Formalizing `CauseModel` (bipartite hypergraph between physical
  causes and evidence records) and separating disjoint-group vs overlapping-cause models.
- **New Proposition / Theorem**:
  1. `disjoint_group_fault_iff_group_count_le`: Exact group-violation counting equivalence.
  2. `cause_fault_iff_set_cover_causes`: Exact Set Cover equivalence for overlapping causes.
  3. `cause_fault_truth_inclusion` & `cause_fault_mono_k`.
- **New Counterexample / Witness**:
  1. `counterexample_distinct_roots_same_cause_breaks_group_fault`
  2. `counterexample_misspecified_dependency_excludes_truth`
  3. `counterexample_unbounded_faults_trivializes_outer_set`
-/

namespace FootprintWeftMath.Phase2.CommonCauseFaults

open FootprintWeftMath

/-! ## Part 1: Disjoint Group-Fault Model (Exact `O(|G|)` Counting Per Fixed History) -/

section DisjointGroupFault

variable {Ω U ι GId : Type*} [DecidableEq ι] [DecidableEq GId]

/-- Disjoint group-fault consistent history set:
    at most `k` distinct groups `F : Finset GId` may fail, invalidating all evidence `g ∈ G`
    whose `groupOf g ∈ F`. -/
def groupFaultHistories (modelSpace : Set Ω) (S : ι → Set Ω) (groupOf : ι → GId)
    (G : Finset ι) (k : Nat) : Set Ω :=
  {h ∈ modelSpace |
    ∃ F : Finset GId, F.card ≤ k ∧ ∀ g ∈ G, groupOf g ∉ F → h ∈ S g}

/-- Count of distinct groups in `G` containing at least one violated evidence item for `h`. -/
noncomputable def violatedGroupCount (S : ι → Set Ω) (groupOf : ι → GId)
    (G : Finset ι) (h : Ω) : Nat := by
  classical
  exact ((G.filter (fun g => h ∉ S g)).image groupOf).card

/-- [New Proposition] **Exact Disjoint-Group Counting Equivalence**:
    When failure groups are disjoint (each evidence item belongs to exactly one independent
    group `groupOf g`), `h ∈ H_k^{group}(G)` iff `h ∈ Ω_M` and the number of distinct
    violated groups is `≤ k`.
    - Complexity note: `O(|G|)` **per fixed history `h`** (not for searching all of `Ω`!). -/
theorem disjoint_group_fault_iff_group_count_le
    (modelSpace : Set Ω) (S : ι → Set Ω) (groupOf : ι → GId)
    (G : Finset ι) (k : Nat) (h : Ω) :
    h ∈ groupFaultHistories modelSpace S groupOf G k ↔
      h ∈ modelSpace ∧ violatedGroupCount S groupOf G h ≤ k := by
  classical
  simp only [groupFaultHistories, violatedGroupCount, Set.mem_ofPred_eq]
  constructor
  · rintro ⟨hm, F, hFcard, hsat⟩
    refine ⟨hm, ?_⟩
    have hsub : (G.filter (fun g => h ∉ S g)).image groupOf ⊆ F := by
      intro gid hgid
      rcases Finset.mem_image.mp hgid with ⟨g, hg, rfl⟩
      rw [Finset.mem_filter] at hg
      by_contra hnotF
      exact hg.2 (hsat g hg.1 hnotF)
    exact (Finset.card_le_card hsub).trans hFcard
  · rintro ⟨hm, hcard⟩
    refine ⟨hm, (G.filter (fun g => h ∉ S g)).image groupOf, hcard, ?_⟩
    intro g hg hnotImg
    by_contra hnotS
    apply hnotImg
    exact Finset.mem_image.mpr ⟨g, Finset.mem_filter.mpr ⟨hg, hnotS⟩, rfl⟩

end DisjointGroupFault

/-! ## Part 2: General Overlapping Common-Cause Model (`CauseModel`) -/

/-- A general **Common-Cause Fault Model** over evidence IDs `ι` and failure causes `C`:
    - `causes`: finite universe of modeled failure causes (e.g. `PersonDeviceSeparation`,
      `ClockDrift`, `SensorOutage`, `RelayBug`).
    - `affects c`: finite set of evidence items that cause `c` can corrupt when `c` occurs.
    Note: `affects c₁` and `affects c₂` may overlap arbitrarily, and a single `c` may span
    multiple distinct root sources! -/
structure CauseModel (C ι : Type*) where
  causes : Finset C
  affects : C → Finset ι

section GeneralCauseFault

variable {Ω U C ι : Type*} [DecidableEq C] [DecidableEq ι]

/-- Set of evidence items corrupted by a subset of active causes `F ⊆ M.causes`. -/
def corruptedBy (CM : CauseModel C ι) (F : Finset C) : Finset ι :=
  F.biUnion CM.affects

/-- `k`-cause-fault-tolerant consistent history set:
    `h ∈ H_k^{cause}(G)` iff `h ∈ Ω_M` and there exists a subset `F ⊆ CM.causes` of at most
    `k` active causes such that every evidence item `g ∈ G` NOT corrupted by `F` holds for `h`. -/
def causeFaultHistories (CM : CauseModel C ι) (modelSpace : Set Ω) (S : ι → Set Ω)
    (G : Finset ι) (k : Nat) : Set Ω :=
  {h ∈ modelSpace |
    ∃ F : Finset C, F ⊆ CM.causes ∧ F.card ≤ k ∧
      ∀ g ∈ G, g ∉ corruptedBy CM F → h ∈ S g}

/-- `k`-cause-fault-tolerant outer confirmation-unit set `C_k^{cause}(G)`. -/
def causeFaultOuterUnits (CM : CauseModel C ι) (q : Ω → Set U) (modelSpace : Set Ω)
    (S : ι → Set Ω) (G : Finset ι) (k : Nat) : Set U :=
  proj q (causeFaultHistories CM modelSpace S G k)

/-- Set of evidence items in `G` falsified by history `h`. -/
noncomputable def violatedEvidence (S : ι → Set Ω) (G : Finset ι) (h : Ω) : Finset ι := by
  classical
  exact G.filter (fun g => h ∉ S g)

lemma mem_violatedEvidence {S : ι → Set Ω} {G : Finset ι} {h : Ω} {g : ι} :
    g ∈ violatedEvidence S G h ↔ g ∈ G ∧ h ∉ S g := by
  classical
  simp [violatedEvidence]

/-- [New Proposition] **Exact Set-Cover / Hitting-Set Equivalence for Overlapping Causes**:
    `h ∈ H_k^{cause}(G)` iff `h ∈ Ω_M` and the violated evidence set `V(h) = {g ∈ G | h ∉ S g}`
    is covered by at most `k` causes `F ⊆ CM.causes` (`V(h) ⊆ ⋃_{c ∈ F} affects c`).
    Mathematical consequence: When causes overlap, per-history membership is an exact
    **Set Cover** problem of budget `k`, NOT a simple record or group count! -/
theorem cause_fault_iff_set_cover_causes
    (CM : CauseModel C ι) (modelSpace : Set Ω) (S : ι → Set Ω)
    (G : Finset ι) (k : Nat) (h : Ω) :
    h ∈ causeFaultHistories CM modelSpace S G k ↔
      h ∈ modelSpace ∧
      ∃ F : Finset C, F ⊆ CM.causes ∧ F.card ≤ k ∧
        violatedEvidence S G h ⊆ corruptedBy CM F := by
  classical
  simp only [causeFaultHistories, violatedEvidence, Set.mem_ofPred_eq]
  constructor
  · rintro ⟨hm, F, hFC, hcard, hsat⟩
    refine ⟨hm, F, hFC, hcard, ?_⟩
    intro g hg
    rw [Finset.mem_filter] at hg
    by_contra hnotCor
    exact hg.2 (hsat g hg.1 hnotCor)
  · rintro ⟨hm, F, hFC, hcard, hcov⟩
    refine ⟨hm, F, hFC, hcard, ?_⟩
    intro g hg hnotCor
    by_contra hnotS
    exact hnotCor (hcov (Finset.mem_filter.mpr ⟨hg, hnotS⟩))

/-- [Footprint Extension] **Cause-Fault Truth Inclusion**:
    If `h* ∈ Ω_M`, `u* ∈ q h*`, and all evidence items falsified for `h*` are explained by
    a set `F* ⊆ CM.causes` of at most `k` actual causes, then `u* ∈ C_k^{cause}(G)`. -/
theorem cause_fault_truth_inclusion
    {CM : CauseModel C ι} {q : Ω → Set U} {modelSpace : Set Ω} {S : ι → Set Ω}
    {G : Finset ι} {k : Nat} {hStar : Ω} {uStar : U}
    (hmod : hStar ∈ modelSpace)
    (hu : uStar ∈ q hStar)
    (hF : ∃ FStar : Finset C, FStar ⊆ CM.causes ∧ FStar.card ≤ k ∧
      violatedEvidence S G hStar ⊆ corruptedBy CM FStar) :
    uStar ∈ causeFaultOuterUnits CM q modelSpace S G k := by
  refine mem_proj.mpr ⟨hStar, ?_, hu⟩
  exact (cause_fault_iff_set_cover_causes CM modelSpace S G k hStar).mpr ⟨hmod, hF⟩

/-- [Footprint Extension] Monotonicity in cause budget `k`: `k₁ ≤ k₂ → C_{k₁}^{cause} ⊆ C_{k₂}^{cause}`. -/
theorem cause_fault_mono_k
    (CM : CauseModel C ι) (q : Ω → Set U) (modelSpace : Set Ω) (S : ι → Set Ω)
    (G : Finset ι) {k₁ k₂ : Nat} (hle : k₁ ≤ k₂) :
    causeFaultOuterUnits CM q modelSpace S G k₁ ⊆
      causeFaultOuterUnits CM q modelSpace S G k₂ := by
  apply proj_mono
  intro h hh
  rw [cause_fault_iff_set_cover_causes] at hh ⊢
  rcases hh with ⟨hm, F, hFC, hcard, hcov⟩
  exact ⟨hm, F, hFC, hcard.trans hle, hcov⟩

/-- [Footprint Extension] **Monotonicity in Cause-Dependency Expansion (Safe Over-Estimation)**:
    If `CM₁.affects c ⊆ CM₂.affects c` (every cause in `CM₂` conservatively covers at least
    as many evidence items as in `CM₁`), then `C_k(CM₁) ⊆ C_k(CM₂)`.
    Design rule: When uncertain whether a cause affects an evidence item, **including** the
    link is conservative (safe), while **omitting** it risks false exclusion! -/
theorem cause_fault_mono_affects
    {CM₁ CM₂ : CauseModel C ι} (hC : CM₁.causes ⊆ CM₂.causes)
    (hAff : ∀ c ∈ CM₁.causes, CM₁.affects c ⊆ CM₂.affects c)
    (q : Ω → Set U) (modelSpace : Set Ω) (S : ι → Set Ω) (G : Finset ι) (k : Nat) :
    causeFaultOuterUnits CM₁ q modelSpace S G k ⊆
      causeFaultOuterUnits CM₂ q modelSpace S G k := by
  apply proj_mono
  intro h hh
  rw [cause_fault_iff_set_cover_causes] at hh ⊢
  rcases hh with ⟨hm, F, hFC, hcard, hcov⟩
  refine ⟨hm, F, hFC.trans hC, hcard, hcov.trans ?_⟩
  intro g hg
  rcases Finset.mem_biUnion.mp hg with ⟨c, hcF, hga⟩
  exact Finset.mem_biUnion.mpr ⟨c, hcF, hAff c (hFC hcF) hga⟩

end GeneralCauseFault

/-! ## Part 3: Sharp Counterexamples & Negative Results -/

/-- [New Counterexample / Witness] **Distinct Root Sources Corrupted by One Common Cause**:
    Two evidence records `g₀, g₁` have **strictly distinct root sources** (`root 0 = 0 ≠ 1 = root 1`,
    e.g., BLE beacon log vs cell-tower log), yet BOTH are corrupted by a single common physical
    cause `c₀ = PersonDeviceSeparation` (`affects 0 = {0, 1}`).
    - Under disjoint root-group `k = 1` tolerance (`groupFaultHistories`), `h* = 0` is **falsely excluded**
      (2 distinct roots violated > 1)!
    - Under the overlapping `CauseModel` with `k = 1`, `h* = 0` is **safely retained** (1 cause covers both)!
    This directly proves that distinct root sources do NOT guarantee failure independence. -/
theorem counterexample_distinct_roots_same_cause_breaks_group_fault :
    ∃ (G : Finset (Fin 2)) (rootOf : Fin 2 → Fin 2)
      (CM : CauseModel (Fin 1) (Fin 2)) (S : Fin 2 → Set (Fin 2)),
      rootOf 0 ≠ rootOf 1 ∧
      (0 : Fin 2) ∉ groupFaultHistories Set.univ S rootOf G 1 ∧
      (0 : Fin 2) ∈ causeFaultHistories CM Set.univ S G 1 := by
  let G : Finset (Fin 2) := {0, 1}
  let rootOf : Fin 2 → Fin 2 := fun g => g
  let CM : CauseModel (Fin 1) (Fin 2) := { causes := {0}, affects := fun _ => {0, 1} }
  let S : Fin 2 → Set (Fin 2) := fun _ => {1}
  refine ⟨G, rootOf, CM, S, by decide, ?_, ?_⟩
  · intro hmem
    rw [disjoint_group_fault_iff_group_count_le] at hmem
    have hcount : violatedGroupCount S rootOf G (0 : Fin 2) = 2 := by
      unfold violatedGroupCount
      trans G.card
      · congr 1
        ext g
        simp only [Finset.mem_image, Finset.mem_filter, rootOf, exists_eq_right, S,
          Set.mem_singleton_iff]
        constructor
        · rintro ⟨hg, _⟩; exact hg
        · intro hg; exact ⟨hg, by decide⟩
      · decide
    have hle := hmem.2
    rw [hcount] at hle
    exact absurd hle (by decide)
  · rw [cause_fault_iff_set_cover_causes]
    refine ⟨Set.mem_univ 0, {0}, by decide, by decide, ?_⟩
    intro g hg
    rw [mem_violatedEvidence] at hg
    exact Finset.mem_biUnion.mpr ⟨0, Finset.mem_singleton_self 0, hg.1⟩

/-- [New Counterexample / Witness] **Misspecified Dependency Graph Excludes Truth**:
    If the true cause `c₀` corrupts `{0, 1}`, but the modeled `CM_wrong` omits `1` from
    `affects 0` (`affects 0 = {0}`), then `h* = 0` is falsely excluded even at `k = 1`. -/
theorem counterexample_misspecified_dependency_excludes_truth :
    ∃ (G : Finset (Fin 2)) (CM_wrong : CauseModel (Fin 1) (Fin 2)) (S : Fin 2 → Set (Fin 2)),
      (0 : Fin 2) ∉ causeFaultHistories CM_wrong Set.univ S G 1 := by
  let G : Finset (Fin 2) := {0, 1}
  let CM_wrong : CauseModel (Fin 1) (Fin 2) := { causes := {0}, affects := fun _ => {0} }
  let S : Fin 2 → Set (Fin 2) := fun _ => {1}
  refine ⟨G, CM_wrong, S, ?_⟩
  rw [cause_fault_iff_set_cover_causes]
  rintro ⟨_, F, hFC, _, hcov⟩
  have h1 : (1 : Fin 2) ∈ violatedEvidence S G (0 : Fin 2) := by
    rw [mem_violatedEvidence]
    exact ⟨by decide, by simp [S]⟩
  have hcor := hcov h1
  rcases Finset.mem_biUnion.mp hcor with ⟨c, _, hc1⟩
  simp [CM_wrong] at hc1

/-- [New Counterexample / Witness] **Unbounded Faults Trivialize the Outer Set**:
    If the fault budget `k` is at least `|CM.causes|` and every evidence item in `G` is
    covered by some cause in `CM.causes`, then `H_k^{cause}(G) = Ω_M` — proving that
    **no non-trivial exclusion is possible without an explicit fault bound `k`**. -/
theorem counterexample_unbounded_faults_trivializes_outer_set
    {Ω C ι : Type*} [DecidableEq C] [DecidableEq ι]
    (CM : CauseModel C ι) (modelSpace : Set Ω) (S : ι → Set Ω) (G : Finset ι)
    (hAllCovered : G ⊆ corruptedBy CM CM.causes) :
    causeFaultHistories CM modelSpace S G CM.causes.card = modelSpace := by
  ext h
  rw [cause_fault_iff_set_cover_causes]
  constructor
  · exact And.left
  · intro hm
    refine ⟨hm, CM.causes, Finset.Subset.rfl, le_rfl, ?_⟩
    intro g hg
    rw [mem_violatedEvidence] at hg
    exact hAllCovered hg.1

end FootprintWeftMath.Phase2.CommonCauseFaults
