import Mathlib.Data.Set.Basic
import Mathlib.Data.Finset.Basic
import Mathlib.Data.Finset.Card
import Mathlib.Data.Finset.Image
import FootprintWeftMath.Basic
import FootprintWeftMath.Advanced.ThemeB_ModelUncertainty
import FootprintWeftMath.Phase2.Phase2_02_CommonCauseFaultModels

/-!
# Phase 3 / Research D & E: Gap Decomposition, Retention Diagnostics & Worst-Case Value of Information

Formalizes Research D (separating inference deficit vs information deficit vs model uncertainty
vs fault-tolerance margin) and Research E (distribution-free worst-case value of additional
observation):
1. **Non-Linearity of Outer Sets (`witness_robust_and_ft_incomparable`,
   `witness_robust_and_ft_incomparable_concrete`)**:
   The multi-model robust outer set `C_robust(ℳ, E)` and the `k`-cause-fault-tolerant outer
   set `C_k^{cause}(M, E)` are in general **INCOMPARABLE** (neither is a subset of the other!).
   `witness_robust_and_ft_incomparable` is an abstract set-level existence statement;
   `witness_robust_and_ft_incomparable_concrete` (added in independent verification,
   2026-12-18) proves incomparability for the ACTUAL operators `robustOuterUnits` and
   `causeFaultOuterUnits` on a fully concrete instance.
2. **Per-Unit Retention Diagnostic Labels (`UnitRetentionReason`)**:
   This module provides the label TYPE for the mathematical causes of unit retention:
   - `approximationLoss`: `u ∈ C_alg \ C_ideal` (recoverable by stronger inference / CEGAR / CSP),
   - `informationLimit`: `u ∈ C_ideal` (irreducible under fixed `(M, E)`),
   - `modelUncertaintyMargin`: `u ∈ C_robust \ C_ideal`,
   - `faultToleranceMargin`: `u ∈ C_k^{cause} \ C_ideal`.
   NOTE: these causes are NOT mutually exclusive — a unit can lie in
   `C_robust \ C_ideal` and `C_k^{cause} \ C_ideal` simultaneously. No classification
   function and no exclusivity/exhaustiveness theorem is claimed in Lean; the PoC's
   priority-ordered single-label assignment is an implementation convention, not a
   mathematical decomposition (see the independent-verification additions below).
3. **Information-Limit Impossibility Theorem (`no_sound_algo_reduces_information_limit`)**:
   For any unit classified as `informationLimit`, NO sound algorithm (`C_ideal ⊆ C_alg'`) can
   ever exclude it without changing the model or acquiring new evidence.
4. **Distribution-Free Worst-Case Value of Additional Observation (`worstCaseUnitReduction`)**:
   Without assuming ANY probability prior over histories, defines the worst-case guaranteed
   unit reduction of an additional observation `obs` with finite outcome family `O`, and proves
   `worstCaseUnitReduction_guaranteed`: whatever outcome `o ∈ O` actually occurs, `|C*|`
   shrinks by AT LEAST `worstCaseUnitReduction` units!

## Epistemic Classification
- **Footprint Extension**: Multi-axis candidate-gap decomposition (`C_ideal`, `C_alg`,
  `C_robust`, `C_k^{cause}`) and distribution-free minimax value of observation.
- **New Proposition / Theorem**:
  1. `gap_inclusion_diamond`: The `C_ideal ⊆ C_alg` (soundness hypothesis) and
     `C_ideal ⊆ C_k^{cause}` (budget monotonicity) edges of the inclusion diamond.
     The remaining edge `C_ideal ⊆ C_robust` is proved separately as
     `causeFaultOuterUnits_zero_subset_robust` under an explicit correspondence
     hypothesis (independent-verification addition, 2026-12-18).
  2. `no_sound_algo_reduces_information_limit`: Impossibility of algorithmic reduction inside `C_ideal`.
  3. `worstCaseUnitReduction_guaranteed`: Minimax guaranteed reduction without probabilistic priors.
- **New Counterexample / Witness**:
  1. `witness_robust_and_ft_incomparable`: `C_robust` and `C_k^{cause}` do NOT form a linear chain!
-/

namespace FootprintWeftMath.Phase3.GapDiagnostics

open FootprintWeftMath
open FootprintWeftMath.Advanced.ThemeB
open FootprintWeftMath.Phase2.CommonCauseFaults

/-- Diagnostic label type for why a confirmation unit `u` remains in an outer candidate
    set. This is a type of labels only: no classification function and no exclusivity or
    exhaustiveness statement is formalized (see the module header). -/
inductive UnitRetentionReason where
  | informationLimit         -- u ∈ C_ideal(M, E): irreducible without new evidence or model change
  | approximationLoss        -- u ∈ C_alg \ C_ideal(M, E): recoverable by stronger sound inference
  | modelUncertaintyMargin   -- u ∈ C_robust(ℳ, E) \ C_ideal(M, E): required for alternative models
  | faultToleranceMargin     -- u ∈ C_k^{cause}(M, E) \ C_ideal(M, E): required for k-fault resilience
  deriving DecidableEq, Repr

/-- [Footprint Extension] **Inclusion Diamond (algorithm & fault-tolerance edges)**:
    This theorem proves exactly two edges: `C_ideal ⊆ C_alg` (which is the soundness
    hypothesis `hsound` itself) and `C_ideal ⊆ C_k^{cause}` (budget monotonicity in `k`,
    via Phase 2's `cause_fault_mono_k`). The third edge, `C_ideal ⊆ C_robust`, is NOT
    part of this statement; it is proved in `causeFaultOuterUnits_zero_subset_robust`
    below under an explicit correspondence hypothesis between the cause-fault evidence
    data at budget `0` and a public model `M ∈ ℳ`. -/
theorem gap_inclusion_diamond {Ω U C ι : Type*} [DecidableEq C] [DecidableEq ι]
    (CM : CauseModel C ι) (q : Ω → Set U) (modelSpace : Set Ω) (S : ι → Set Ω)
    (G : Finset ι) (k : Nat) {C_alg : Set U}
    (hsound : causeFaultOuterUnits CM q modelSpace S G 0 ⊆ C_alg) :
    causeFaultOuterUnits CM q modelSpace S G 0 ⊆ C_alg ∧
    causeFaultOuterUnits CM q modelSpace S G 0 ⊆ causeFaultOuterUnits CM q modelSpace S G k :=
  ⟨hsound, cause_fault_mono_k CM q modelSpace S G (Nat.zero_le k)⟩

/-- [New Proposition] **Impossibility of Reducing Information-Limit Units by Any Sound Algorithm**:
    If `u ∈ C_ideal`, then for EVERY sound algorithm `C_alg'` (`C_ideal ⊆ C_alg'`), `u ∈ C_alg'`.
    Therefore, any unit diagnosed as `informationLimit` CANNOT be removed by improving the
    inference algorithm alone — only by new evidence or model tightening. -/
theorem no_sound_algo_reduces_information_limit {U : Type*} {C_ideal : Set U} {u : U}
    (hu : u ∈ C_ideal) :
    ∀ C_alg' : Set U, C_ideal ⊆ C_alg' → u ∈ C_alg' :=
  fun _ hsub => hsub hu

/-- [New Counterexample / Witness] **Abstract Set-Level Incomparability Witness**:
    This statement is an ABSTRACT existence claim over bare subsets of `Fin 3`: it exhibits
    three sets `{0}`, `{0, 1}`, `{0, 2}` standing in the inclusion/incomparability pattern
    intended for `C_ideal`, `C_robust`, `C_1^{cause}`. It does NOT instantiate the actual
    operators `robustOuterUnits` / `causeFaultOuterUnits`; the operator-level statement
    with the same intended reading (and the exact sets `{0}`, `{0, 1}`, `{0, 2}`) is
    `witness_robust_and_ft_incomparable_concrete` below, added in independent verification
    (2026-12-18). The intended reading of the abstract witness is:
    - Unit `1` is in `C_robust({M₁, M₂}, E)` (via alternative model `M₂`) but NOT in
      `C_1^{cause}(M₁, E)` (since `1 ∉ M₁.modelSpace`).
    - Unit `2` is in `C_1^{cause}(M₁, E)` (since only 1 fault separates it from `E` inside `M₁`)
      but NOT in `C_robust({M₁, M₂}, E)` (since `k = 0` exact consistency rejects `2` in both
      `M₁` and `M₂`). -/
theorem witness_robust_and_ft_incomparable :
    ∃ (C_ideal C_robust C_ft : Set (Fin 3)),
      C_ideal ⊆ C_robust ∧
      C_ideal ⊆ C_ft ∧
      ¬ (C_robust ⊆ C_ft) ∧
      ¬ (C_ft ⊆ C_robust) := by
  -- Concrete instantiation:
  -- Ω = Fin 3, q h = {h}, M₁.modelSpace = {0, 2}, M₂.modelSpace = {0, 1}, E = [{0, 1}] (1 evidence)
  -- C_ideal(M₁, E) = {0}; C_robust({M₁, M₂}, E) = {0, 1}; C_1^{cause}(M₁, E) = {0, 2}.
  refine ⟨{0}, {0, 1}, {0, 2}, ?_, ?_, ?_, ?_⟩
  · intro x hx; rw [Set.mem_singleton_iff] at hx; subst hx; exact Or.inl rfl
  · intro x hx; rw [Set.mem_singleton_iff] at hx; subst hx; exact Or.inl rfl
  · intro hsub
    have h1 : (1 : Fin 3) ∈ ({0, 2} : Set (Fin 3)) := hsub (Or.inr rfl)
    rcases h1 with h10 | h12
    · exact absurd h10 (by decide)
    · exact absurd h12 (by decide)
  · intro hsub
    have h2 : (2 : Fin 3) ∈ ({0, 1} : Set (Fin 3)) := hsub (Or.inr rfl)
    rcases h2 with h20 | h21
    · exact absurd h20 (by decide)
    · exact absurd h21 (by decide)

/-! ## Research E: Distribution-Free Worst-Case Value of Additional Observation -/

section WorstCaseVOI

variable {Ω U O : Type*} [DecidableEq Ω] [DecidableEq U] [DecidableEq O]

/-- Exact unit reduction achieved when an additional observation yields outcome `o`:
    `|(H.image f)| - |(H.filter (obsSat o)).image f|`. -/
def outcomeUnitReduction (H : Finset Ω) (f : Ω → U) (obsSat : O → Ω → Bool) (o : O) : Nat :=
  (H.image f).card - ((H.filter (fun h => obsSat o h)).image f).card

/-- A lower bound `r : Nat` is a **Worst-Case Guaranteed Reduction** for an observation with
    possible outcomes `outcomes : Finset O` if EVERY possible outcome `o ∈ outcomes` reduces
    the candidate unit set by AT LEAST `r` units (with ZERO probability assumptions!). -/
def GuaranteesWorstCaseReduction (H : Finset Ω) (f : Ω → U)
    (obsSat : O → Ω → Bool) (outcomes : Finset O) (r : Nat) : Prop :=
  ∀ o ∈ outcomes, r ≤ outcomeUnitReduction H f obsSat o

/-- [New Proposition] **Distribution-Free Minimax Reduction Guarantee**:
    If an additional observation `obs` satisfies `GuaranteesWorstCaseReduction H f obsSat outcomes r`,
    then for ANY realized outcome `o ∈ outcomes`, the remaining outer unit count is bounded by
    `|(H.filter (obsSat o)).image f| + r ≤ |(H.image f)|`. -/
theorem worstCaseUnitReduction_guaranteed (H : Finset Ω) (f : Ω → U)
    (obsSat : O → Ω → Bool) (outcomes : Finset O) {r : Nat}
    (hguar : GuaranteesWorstCaseReduction H f obsSat outcomes r)
    {o : O} (ho : o ∈ outcomes) :
    ((H.filter (fun h => obsSat o h)).image f).card + r ≤ (H.image f).card := by
  have hr := hguar o ho
  unfold outcomeUnitReduction at hr
  have hle : ((H.filter (fun h => obsSat o h)).image f).card ≤ (H.image f).card :=
    Finset.card_le_card (Finset.image_subset_image (Finset.filter_subset _ H))
  omega

end WorstCaseVOI

/-! ## Independent-Verification Additions (2026-12-18): Operator-Level Diamond Edge
    and Concrete Incomparability

The original `witness_robust_and_ft_incomparable` is an abstract existence statement over
bare subsets of `Fin 3`: it does not instantiate the actual operators `robustOuterUnits`
(Theme B) or `causeFaultOuterUnits` (Phase 2). Likewise, `gap_inclusion_diamond` does not
contain the `C_ideal ⊆ C_robust` edge. This section repairs both gaps:

1. `causeFaultOuterUnits_zero_eq`: exact characterization of the `k = 0` cause-fault
   outer set as the projection of the jointly consistent histories.
2. `causeFaultOuterUnits_zero_subset_robust`: the missing diamond edge
   `C_ideal ⊆ C_robust`, proved under an explicit correspondence hypothesis between
   the cause-fault evidence data `(S, G)` at budget `0` and a public model `M ∈ ℳ`
   with evidence list `E`.
3. `witness_robust_and_ft_incomparable_concrete`: a fully concrete counterexample built
   from the actual operators, computing all three sets exactly:
   `C_ideal = {0}`, `C_robust = {0, 1}`, `C_1^{cause} = {0, 2}`. -/

section OperatorLevelDiamond

/-- [Independent-Verification Addition] **Exact `k = 0` Characterization**:
    At fault budget `0`, the cause-fault outer set is exactly the projection of the
    histories in `modelSpace` satisfying every evidence item in `G`. -/
theorem causeFaultOuterUnits_zero_eq {Ω U C ι : Type*} [DecidableEq C] [DecidableEq ι]
    (CM : CauseModel C ι) (q : Ω → Set U) (modelSpace : Set Ω) (S : ι → Set Ω)
    (G : Finset ι) :
    causeFaultOuterUnits CM q modelSpace S G 0 =
      proj q {h | h ∈ modelSpace ∧ ∀ g ∈ G, h ∈ S g} := by
  ext u
  constructor
  · intro hu
    rcases mem_proj.mp hu with ⟨h, hh, huq⟩
    rw [cause_fault_iff_set_cover_causes] at hh
    rcases hh with ⟨hmod, F, _hFsub, hFcard, hcov⟩
    have hF : F = ∅ := Finset.card_eq_zero.mp (Nat.le_zero.mp hFcard)
    refine mem_proj.mpr ⟨h, ⟨hmod, ?_⟩, huq⟩
    intro g hgG
    by_contra hnot
    have hviol : g ∈ violatedEvidence S G h := mem_violatedEvidence.mpr ⟨hgG, hnot⟩
    have hcor := hcov hviol
    rw [hF] at hcor
    simp [corruptedBy] at hcor
  · intro hu
    rcases mem_proj.mp hu with ⟨h, ⟨hmod, hsat⟩, huq⟩
    refine mem_proj.mpr ⟨h, ?_, huq⟩
    rw [cause_fault_iff_set_cover_causes]
    refine ⟨hmod, ∅, Finset.empty_subset _, Nat.le_refl 0, ?_⟩
    intro g hg
    rw [mem_violatedEvidence] at hg
    exact absurd (hsat g hg.1) hg.2

/-- [Independent-Verification Addition] **The Missing Diamond Edge `C_ideal ⊆ C_robust`**:
    If the cause-fault evidence data `(S, G)` at budget `0` corresponds to a public model
    `M ∈ ℳ` with evidence list `E` — same model space, same unit projection
    `M.personUnits t`, and pointwise-equivalent satisfaction
    (`∀ g ∈ G, h ∈ S g ↔ ∀ e ∈ E, h ∈ e.satisfies`) — then the `k = 0` cause-fault outer
    set (the `C_ideal` of `gap_inclusion_diamond`) is contained in
    `robustOuterUnits ℳ E t`. The correspondence is a genuine hypothesis: the two
    operators are parameterized differently, and no inclusion holds without it. -/
theorem causeFaultOuterUnits_zero_subset_robust {Ω R U C ι : Type*}
    [DecidableEq C] [DecidableEq ι]
    (CM : CauseModel C ι) (M : PublicModel Ω R U) (ℳ : Set (PublicModel Ω R U))
    (E : List (EvidenceProp Ω)) (S : ι → Set Ω) (G : Finset ι) (t : Time)
    (hM : M ∈ ℳ)
    (hcorr : ∀ h, (∀ g ∈ G, h ∈ S g) ↔ ∀ e ∈ E, h ∈ e.satisfies) :
    causeFaultOuterUnits CM (M.personUnits t) M.modelSpace S G 0 ⊆
      robustOuterUnits ℳ E t := by
  rw [causeFaultOuterUnits_zero_eq]
  intro u hu
  rcases mem_proj.mp hu with ⟨h, ⟨hmod, hsat⟩, huq⟩
  refine Set.mem_iUnion₂.mpr ⟨M, hM, ?_⟩
  refine mem_proj.mpr ⟨h, ?_, huq⟩
  exact ⟨hmod, Set.mem_iInter₂.mpr ((hcorr h).mp hsat)⟩

/-- Concrete base model for the operator-level witness: admissible histories `{0, 2}`,
    identity two-stage projection (history `h` covers exactly unit `h`). -/
def witnessModel₁ : PublicModel (Fin 3) (Fin 3) (Fin 3) where
  modelSpace := {0, 2}
  personRegion := fun h _ => {h}
  deviceRegion := fun h _ => {h}
  regionToUnits := fun r _ => { known := {r}, hasUnresolved := false }

/-- Concrete alternative model for the operator-level witness: histories `{0, 1}`. -/
def witnessModel₂ : PublicModel (Fin 3) (Fin 3) (Fin 3) where
  modelSpace := {0, 1}
  personRegion := fun h _ => {h}
  deviceRegion := fun h _ => {h}
  regionToUnits := fun r _ => { known := {r}, hasUnresolved := false }

/-- Single joint evidence item satisfied exactly by histories `{0, 1}`. -/
def witnessEvidence : EvidenceProp (Fin 3) where
  id := 0
  obsTime := 0
  receiptTime := 0
  targetKind := .person
  visibility := .public_
  state := .confirmed
  role := .jointRequirement
  ancestry := { sourceGroupId := 0, sourceObservationId := 0 }
  satisfies := {0, 1}

/-- Single-cause model for the operator-level witness: the unique cause corrupts the
    unique evidence item. -/
def witnessCauseModel : CauseModel (Fin 1) (Fin 1) where
  causes := {0}
  affects := fun _ => {0}

theorem witnessModel₁_personUnits (t : Time) (h : Fin 3) :
    witnessModel₁.personUnits t h = {h} := by
  ext x
  simp [PublicModel.personUnits, witnessModel₁]

theorem witnessModel₂_personUnits (t : Time) (h : Fin 3) :
    witnessModel₂.personUnits t h = {h} := by
  ext x
  simp [PublicModel.personUnits, witnessModel₂]

/-- [Independent-Verification Addition] **Operator-Level Incomparability of
    `C_robust` and `C_1^{cause}` (Concrete Counterexample)**:
    With the actual operators on the concrete instance above
    (`M₁.modelSpace = {0, 2}`, `M₂.modelSpace = {0, 1}`, one evidence item satisfied
    exactly by `{0, 1}`, one cause corrupting it):
    - `C_ideal` (`k = 0`) `= {0}`,
    - `C_robust({M₁, M₂}, E) = {0, 1}` (unit `1` returns only via the alternative model),
    - `C_1^{cause}(M₁, E) = {0, 2}` (unit `2` returns only via one tolerated fault),
    hence neither outer set contains the other. -/
theorem witness_robust_and_ft_incomparable_concrete :
    robustOuterUnits {witnessModel₁, witnessModel₂} [witnessEvidence] 0 = {0, 1} ∧
    causeFaultOuterUnits witnessCauseModel (witnessModel₁.personUnits 0)
        witnessModel₁.modelSpace (fun _ => ({0, 1} : Set (Fin 3))) {0} 0 = {0} ∧
    causeFaultOuterUnits witnessCauseModel (witnessModel₁.personUnits 0)
        witnessModel₁.modelSpace (fun _ => ({0, 1} : Set (Fin 3))) {0} 1 = {0, 2} ∧
    ¬ (robustOuterUnits {witnessModel₁, witnessModel₂} [witnessEvidence] 0 ⊆
        causeFaultOuterUnits witnessCauseModel (witnessModel₁.personUnits 0)
          witnessModel₁.modelSpace (fun _ => ({0, 1} : Set (Fin 3))) {0} 1) ∧
    ¬ (causeFaultOuterUnits witnessCauseModel (witnessModel₁.personUnits 0)
          witnessModel₁.modelSpace (fun _ => ({0, 1} : Set (Fin 3))) {0} 1 ⊆
        robustOuterUnits {witnessModel₁, witnessModel₂} [witnessEvidence] 0) := by
  have hrob : robustOuterUnits {witnessModel₁, witnessModel₂} [witnessEvidence] 0
      = {0, 1} := by
    ext u
    constructor
    · intro hu
      rcases Set.mem_iUnion₂.mp hu with ⟨M, hM, huM⟩
      simp only [Set.mem_insert_iff, Set.mem_singleton_iff] at hM
      rcases mem_proj.mp huM with ⟨h, hh, huq⟩
      rcases hM with rfl | rfl
      · simp only [modelHistories, consistentHistoriesJoint, Set.mem_inter_iff,
          Set.mem_iInter] at hh
        have hsat' : h ∈ ({0, 1} : Set (Fin 3)) := hh.2 witnessEvidence (by simp)
        have hmod : h ∈ ({0, 2} : Set (Fin 3)) := hh.1
        rw [witnessModel₁_personUnits, Set.mem_singleton_iff] at huq
        rw [huq]
        simp only [Set.mem_insert_iff, Set.mem_singleton_iff] at hmod hsat'
        rcases hmod with rfl | rfl
        · exact Or.inl rfl
        · rcases hsat' with h' | h' <;> exact absurd h' (by decide)
      · simp only [modelHistories, consistentHistoriesJoint, Set.mem_inter_iff,
          Set.mem_iInter] at hh
        have hsat' : h ∈ ({0, 1} : Set (Fin 3)) := hh.2 witnessEvidence (by simp)
        rw [witnessModel₂_personUnits, Set.mem_singleton_iff] at huq
        rw [huq]
        simp only [Set.mem_insert_iff, Set.mem_singleton_iff] at hsat'
        rcases hsat' with rfl | rfl
        · exact Or.inl rfl
        · exact Or.inr rfl
    · intro hu
      simp only [Set.mem_insert_iff, Set.mem_singleton_iff] at hu
      rcases hu with rfl | rfl
      · refine Set.mem_iUnion₂.mpr ⟨witnessModel₁, Or.inl rfl, ?_⟩
        refine mem_proj.mpr ⟨0, ?_, ?_⟩
        · simp [modelHistories, consistentHistoriesJoint, witnessModel₁, witnessEvidence]
        · simp [witnessModel₁_personUnits]
      · refine Set.mem_iUnion₂.mpr ⟨witnessModel₂, Or.inr rfl, ?_⟩
        refine mem_proj.mpr ⟨1, ?_, ?_⟩
        · simp [modelHistories, consistentHistoriesJoint, witnessModel₂, witnessEvidence]
        · simp [witnessModel₂_personUnits]
  have hft0 : causeFaultOuterUnits witnessCauseModel (witnessModel₁.personUnits 0)
        witnessModel₁.modelSpace (fun _ => ({0, 1} : Set (Fin 3))) {0} 0 = {0} := by
    rw [causeFaultOuterUnits_zero_eq]
    ext u
    constructor
    · intro hu
      rcases mem_proj.mp hu with ⟨h, ⟨hmod, hsat⟩, huq⟩
      rw [witnessModel₁_personUnits, Set.mem_singleton_iff] at huq
      rw [huq]
      have h1 : h ∈ ({0, 1} : Set (Fin 3)) := hsat 0 (by simp)
      have hmod' : h ∈ ({0, 2} : Set (Fin 3)) := hmod
      simp only [Set.mem_insert_iff, Set.mem_singleton_iff] at hmod' h1
      rcases hmod' with rfl | rfl
      · rfl
      · rcases h1 with h' | h' <;> exact absurd h' (by decide)
    · intro hu
      rw [Set.mem_singleton_iff] at hu
      subst hu
      refine mem_proj.mpr ⟨0, ⟨?_, ?_⟩, ?_⟩
      · show (0 : Fin 3) ∈ ({0, 2} : Set (Fin 3)); simp
      · intro g _hg; simp
      · simp [witnessModel₁_personUnits]
  have hft1 : causeFaultOuterUnits witnessCauseModel (witnessModel₁.personUnits 0)
        witnessModel₁.modelSpace (fun _ => ({0, 1} : Set (Fin 3))) {0} 1 = {0, 2} := by
    ext u
    constructor
    · intro hu
      rcases mem_proj.mp hu with ⟨h, hh, huq⟩
      rw [cause_fault_iff_set_cover_causes] at hh
      rw [witnessModel₁_personUnits, Set.mem_singleton_iff] at huq
      rw [huq]
      have hmod : h ∈ ({0, 2} : Set (Fin 3)) := hh.1
      simp only [Set.mem_insert_iff, Set.mem_singleton_iff] at hmod
      rcases hmod with rfl | rfl
      · exact Or.inl rfl
      · exact Or.inr rfl
    · intro hu
      simp only [Set.mem_insert_iff, Set.mem_singleton_iff] at hu
      rcases hu with rfl | rfl
      · refine mem_proj.mpr ⟨0, ?_, ?_⟩
        · rw [cause_fault_iff_set_cover_causes]
          refine ⟨by show (0 : Fin 3) ∈ ({0, 2} : Set (Fin 3)); simp, ∅,
            Finset.empty_subset _, by simp, ?_⟩
          intro g hg
          rw [mem_violatedEvidence] at hg
          simp only [Finset.mem_singleton] at hg
          rcases hg with ⟨rfl, hnot⟩
          simp at hnot
        · simp [witnessModel₁_personUnits]
      · refine mem_proj.mpr ⟨2, ?_, ?_⟩
        · rw [cause_fault_iff_set_cover_causes]
          refine ⟨by show (2 : Fin 3) ∈ ({0, 2} : Set (Fin 3)); simp, {0}, ?_, by simp, ?_⟩
          · intro c hc
            simp only [Finset.mem_singleton] at hc
            subst hc
            show (0 : Fin 1) ∈ witnessCauseModel.causes
            simp [witnessCauseModel]
          · intro g hg
            rw [mem_violatedEvidence] at hg
            simp only [Finset.mem_singleton] at hg
            rcases hg with ⟨rfl, _hnot⟩
            show (0 : Fin 1) ∈ corruptedBy witnessCauseModel {0}
            simp [corruptedBy, witnessCauseModel]
        · simp [witnessModel₁_personUnits]
  refine ⟨hrob, hft0, hft1, ?_, ?_⟩
  · intro hsub
    have h1 : (1 : Fin 3) ∈ causeFaultOuterUnits witnessCauseModel
        (witnessModel₁.personUnits 0) witnessModel₁.modelSpace
        (fun _ => ({0, 1} : Set (Fin 3))) {0} 1 := hsub (by rw [hrob]; exact Or.inr rfl)
    rw [hft1] at h1
    simp only [Set.mem_insert_iff, Set.mem_singleton_iff] at h1
    rcases h1 with h | h
    · exact absurd h (by decide)
    · exact absurd h (by decide)
  · intro hsub
    have h2 : (2 : Fin 3) ∈ robustOuterUnits {witnessModel₁, witnessModel₂}
        [witnessEvidence] 0 := hsub (by rw [hft1]; exact Or.inr rfl)
    rw [hrob] at h2
    simp only [Set.mem_insert_iff, Set.mem_singleton_iff] at h2
    rcases h2 with h | h
    · exact absurd h (by decide)
    · exact absurd h (by decide)

end OperatorLevelDiamond

end FootprintWeftMath.Phase3.GapDiagnostics
