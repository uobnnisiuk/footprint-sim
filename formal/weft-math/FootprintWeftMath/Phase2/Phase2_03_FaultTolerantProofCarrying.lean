import Mathlib.Data.Set.Basic
import Mathlib.Data.Finset.Basic
import Mathlib.Data.Finset.Card
import Mathlib.Algebra.Order.BigOperators.Group.Finset
import FootprintWeftMath.Basic
import FootprintWeftMath.Phase2.Phase2_01_CompactProofCarrying
import FootprintWeftMath.Phase2.Phase2_02_CommonCauseFaultModels

/-!
# Phase 2 / Research 3: Fault-Tolerant Proof-Carrying Exclusion

Integrates Research 1 (Compact Proof-Carrying Exclusion) and Research 2 (Common-Cause
Fault Tolerance) into a single, executable, machine-verified inference & verification theory.

## Core Insight: `(k + 1)`-Cause-Disjoint Witness Principle
Under a `CauseModel CM` with fault budget `k`, a single refuting evidence item `e` can be
invalidated by 1 fault. To **certify** that a confirmation unit `u` (or an abstract block
`a`) is impossible even under up to `k` arbitrary common-cause failures WITHOUT solving
Set Cover inside the verifier, the solver submits a **Cause-Disjoint Witness Set** `W ⊆ G`:
- `|W| ≥ k + 1`,
- every `w ∈ W` is admissible in `E` and refutes the unit / block, and
- **Pairwise Cause-Disjointness**: no single cause `c ∈ CM.causes` affects two distinct
  witnesses `w₁ ≠ w₂ ∈ W`.

By the Pigeonhole Refutation Theorem (`pigeonhole_cause_disjoint_not_covered`), NO subset
`F ⊆ CM.causes` of size `≤ k` can cover `W`, so `u ∉ C_k^{cause}(G)`!

## Epistemic Classification
- **Known Theorem Application**: Pigeonhole / packing dual lower bound for Set Cover
  (a packing of `k + 1` pairwise-disjoint witnesses certifies Set Cover number `≥ k + 1`).
- **Footprint Extension**: Connecting packing witnesses directly to Footprint's `CauseModel`,
  `AtomicCheckerContract`, `QueryContext`, and `DualProvenance.neg`.
- **New Proposition / Theorem**:
  1. `pigeonhole_cause_disjoint_not_covered`: General packing-dual refutation theorem.
  2. `verifyFTCert_sound`: Soundness of the executable `k`-fault-tolerant compact verifier
     over arbitrary (even infinite) `Ω`.
  3. `ft_proofCarrying_failsafe_retention`: Unconditional `C_k^{cause}(G) ⊆ C_verified_k`
     for ANY untrusted / buggy / timed-out solver.
  4. `ftCert_valid_under_budget_decrease`: Budget monotonicity (`k₁ ≤ k₂` preserves validity).
- **New Counterexample / Witness**:
  1. `counterexample_budget_increase_invalidates_cert`: A valid `k = 0` cert is rejected
     when the fault budget increases to `k = 1`.
  2. `counterexample_shared_cause_witness_rejected`: Two refuting evidence items sharing
     a common cause `c` fail pairwise cause-disjointness and are REJECTED by `verifyFTCert`,
     safely retaining `u*`!
-/

namespace FootprintWeftMath.Phase2.FaultTolerantPCE

open FootprintWeftMath
open FootprintWeftMath.Phase2.CompactPCE
open FootprintWeftMath.Phase2.CommonCauseFaults

section PigeonholeRefutation

variable {C ι : Type*} [DecidableEq C] [DecidableEq ι]

/-- Pairwise cause-disjointness of a witness set `W`:
    no single cause `c ∈ CM.causes` can corrupt two distinct elements `w₁ ≠ w₂` of `W`. -/
abbrev PairwiseCauseDisjoint (CM : CauseModel C ι) (W : Finset ι) : Prop :=
  ∀ c ∈ CM.causes, ∀ w₁ ∈ W, ∀ w₂ ∈ W,
    w₁ ∈ CM.affects c → w₂ ∈ CM.affects c → w₁ = w₂

/-- Decidable boolean check for `PairwiseCauseDisjoint`, running in `O(|Causes| · |W|²)`. -/
def pairwiseCauseDisjointB (CM : CauseModel C ι) (W : Finset ι) : Bool :=
  decide (PairwiseCauseDisjoint CM W)

/-- [New Proposition] **Pigeonhole Packing-Dual Refutation Theorem**:
    If `W` has cardinality `≥ k + 1` and is `PairwiseCauseDisjoint` under `CM`, then
    NO subset `F ⊆ CM.causes` of size `≤ k` can cover `W` (`¬ (W ⊆ corruptedBy CM F)`). -/
theorem pigeonhole_cause_disjoint_not_covered
    (CM : CauseModel C ι) {W : Finset ι} {k : Nat}
    (hcard : k + 1 ≤ W.card)
    (hdisj : PairwiseCauseDisjoint CM W)
    {F : Finset C} (hFC : F ⊆ CM.causes) (hFcard : F.card ≤ k) :
    ¬ (W ⊆ corruptedBy CM F) := by
  intro hcov
  have hsub : W ⊆ F.biUnion (fun c => W ∩ CM.affects c) := by
    intro w hw
    rcases Finset.mem_biUnion.mp (hcov hw) with ⟨c, hcF, hwc⟩
    exact Finset.mem_biUnion.mpr ⟨c, hcF, Finset.mem_inter.mpr ⟨hw, hwc⟩⟩
  have hle1 : W.card ≤ (F.biUnion (fun c => W ∩ CM.affects c)).card :=
    Finset.card_le_card hsub
  have hle2 : (F.biUnion (fun c => W ∩ CM.affects c)).card ≤
      ∑ c ∈ F, (W ∩ CM.affects c).card :=
    Finset.card_biUnion_le
  have hle3 : ∑ c ∈ F, (W ∩ CM.affects c).card ≤ ∑ _c ∈ F, 1 := by
    apply Finset.sum_le_sum
    intro c hcF
    apply Finset.card_le_one.mpr
    intro w₁ hw₁ w₂ hw₂
    rw [Finset.mem_inter] at hw₁ hw₂
    exact hdisj c (hFC hcF) w₁ hw₁.1 w₂ hw₂.1 hw₁.2 hw₂.2
  have hsum1 : (∑ _c ∈ F, (1 : Nat)) = F.card := by simp
  have hWleF : W.card ≤ F.card := by
    calc W.card
        ≤ (F.biUnion (fun c => W ∩ CM.affects c)).card := hle1
      _ ≤ ∑ c ∈ F, (W ∩ CM.affects c).card := hle2
      _ ≤ ∑ _c ∈ F, 1 := hle3
      _ = F.card := hsum1
  omega

end PigeonholeRefutation

/-! ## Fault-Tolerant Compact Exclusion Certificate & Executable Verifier -/

/-- A **Fault-Tolerant Compact Exclusion Certificate** body:
    - `directUnitWitnesses W`: a `(k+1)`-cause-disjoint witness set `W` whose every member
      directly refutes `ctx.unit`.
    - `abstractPartitionWitnesses pairs`: a finite abstract cover `blocks` of `q⁻¹(u) ∩ Ω_M`
      where EACH block `a` carries its own `(k+1)`-cause-disjoint witness set `W_a`. -/
inductive FTCertBody (A ι : Type*) where
  | directUnitWitnesses (W : Finset ι)
  | abstractPartitionWitnesses (blocks : List (A × Finset ι))

/-- Context-bound fault-tolerant exclusion certificate, also carrying the certified budget `k`. -/
structure FaultTolerantExclusionCert (U A ι : Type*) where
  ctx : QueryContext U
  certBudget : Nat
  body : FTCertBody A ι

section FTVerifier

variable {Ω U A C ι : Type*} [DecidableEq U] [DecidableEq C] [DecidableEq ι]

/-- Active admissible evidence IDs extracted from `E` at `(τ, kind)`. -/
def admissibleIdFinset (E : List (VerifiableEvidenceMeta ι))
    (τ : Time) (kind : EntityKind) : Finset ι :=
  (E.filter (fun m => m.isAdmissibleB τ kind)).map (fun m => m.id) |>.toFinset

lemma mem_admissibleIdFinset {E : List (VerifiableEvidenceMeta ι)} {τ : Time}
    {kind : EntityKind} {eId : ι} :
    eId ∈ admissibleIdFinset E τ kind ↔ isAdmissibleIn E τ kind eId = true := by
  simp only [admissibleIdFinset, List.mem_toFinset, List.mem_map, List.mem_filter,
    isAdmissibleIn_true_iff]
  constructor
  · rintro ⟨m, ⟨hmE, hmadm⟩, rfl⟩
    exact ⟨m, hmE, rfl, hmadm⟩
  · rintro ⟨m, hmE, rfl, hmadm⟩
    exact ⟨m, ⟨hmE, hmadm⟩, rfl⟩

/-- Decidable check that `W` is a valid `(k+1)`-cause-disjoint witness set for a direct unit
    refutation. -/
def checkDirectFTWitnesses (CK : AtomicCheckerContract Ω U A ι) (CM : CauseModel C ι)
    (E : List (VerifiableEvidenceMeta ι)) (ctx : QueryContext U) (k : Nat)
    (W : Finset ι) : Bool :=
  decide (k + 1 ≤ W.card) &&
  pairwiseCauseDisjointB CM W &&
  decide (∀ w ∈ W, isAdmissibleIn E ctx.cutoffTime ctx.targetKind w = true ∧
    CK.unitRefutedBy w ctx.unit = true)

/-- Decidable check that `W` is a valid `(k+1)`-cause-disjoint witness set for an abstract
    block `a`. -/
def checkBlockFTWitnesses (CK : AtomicCheckerContract Ω U A ι) (CM : CauseModel C ι)
    (E : List (VerifiableEvidenceMeta ι)) (ctx : QueryContext U) (k : Nat)
    (a : A) (W : Finset ι) : Bool :=
  decide (k + 1 ≤ W.card) &&
  pairwiseCauseDisjointB CM W &&
  decide (∀ w ∈ W, isAdmissibleIn E ctx.cutoffTime ctx.targetKind w = true ∧
    CK.blockRefutedBy a w = true)

/-- **Executable Fault-Tolerant Compact Exclusion Verifier**:
    Checks context match, budget compatibility (`k ≤ cert.certBudget`), and `(k+1)`-cause-
    disjointness of witnesses — without enumerating `Ω` and without solving Set Cover! -/
def verifyFTCert (CK : AtomicCheckerContract Ω U A ι) (CM : CauseModel C ι)
    (E : List (VerifiableEvidenceMeta ι))
    (expectedCtx : QueryContext U) (requiredBudget : Nat)
    (cert : FaultTolerantExclusionCert U A ι) : Bool :=
  if (cert.ctx == expectedCtx) && decide (requiredBudget ≤ cert.certBudget) then
    match cert.body with
    | .directUnitWitnesses W =>
        checkDirectFTWitnesses CK CM E expectedCtx requiredBudget W
    | .abstractPartitionWitnesses pairs =>
        CK.coversUnitFiber (pairs.map Prod.fst) expectedCtx.unit &&
        pairs.all (fun p =>
          checkBlockFTWitnesses CK CM E expectedCtx requiredBudget p.1 p.2)
  else
    false

/-- Ideal `k`-cause-fault-tolerant outer unit set for admissible evidence `E` at `(τ, kind)`. -/
def idealFTOuterUnits (CK : AtomicCheckerContract Ω U A ι) (CM : CauseModel C ι)
    (E : List (VerifiableEvidenceMeta ι)) (τ : Time) (kind : EntityKind) (k : Nat) : Set U :=
  causeFaultOuterUnits CM CK.q CK.modelSpace CK.sat (admissibleIdFinset E τ kind) k

/-- [New Proposition] **Fault-Tolerant Compact Verifier Soundness Theorem**:
    If `verifyFTCert` returns `true` for `(expectedCtx, k)`, then `expectedCtx.unit` is
    mathematically guaranteed NOT to belong to `C_k^{cause}(E, τ, kind)` — over arbitrary
    (even infinite) `Ω`! -/
theorem verifyFTCert_sound (CK : AtomicCheckerContract Ω U A ι) (CM : CauseModel C ι)
    (E : List (VerifiableEvidenceMeta ι))
    (expectedCtx : QueryContext U) (k : Nat)
    (cert : FaultTolerantExclusionCert U A ι)
    (hver : verifyFTCert CK CM E expectedCtx k cert = true) :
    expectedCtx.unit ∉ idealFTOuterUnits CK CM E expectedCtx.cutoffTime expectedCtx.targetKind k := by
  rcases cert with ⟨ctx, budget, body⟩
  unfold verifyFTCert at hver
  dsimp only at hver
  by_cases hcond : ((ctx == expectedCtx) && decide (k ≤ budget)) = true
  · rw [if_pos hcond] at hver
    cases body with
    | directUnitWitnesses W =>
      unfold checkDirectFTWitnesses pairwiseCauseDisjointB at hver
      simp only [Bool.and_eq_true, decide_eq_true_eq] at hver
      rcases hver with ⟨⟨hcard, hdisj⟩, hallW⟩
      rintro hu
      rcases mem_proj.mp hu with ⟨h, hh, huq⟩
      rw [cause_fault_iff_set_cover_causes] at hh
      rcases hh with ⟨hmod, F, hFC, hFcard, hcov⟩
      have hWsubV : W ⊆ violatedEvidence CK.sat (admissibleIdFinset E expectedCtx.cutoffTime expectedCtx.targetKind) h := by
        intro w hw
        rcases hallW w hw with ⟨hadm, href⟩
        rw [mem_violatedEvidence]
        exact ⟨mem_admissibleIdFinset.mpr hadm, CK.unitRefuted_sound w expectedCtx.unit href h hmod huq⟩
      exact pigeonhole_cause_disjoint_not_covered CM hcard hdisj hFC hFcard (hWsubV.trans hcov)
    | abstractPartitionWitnesses pairs =>
      simp only [Bool.and_eq_true, List.all_eq_true] at hver
      rcases hver with ⟨hcovFiber, hallPairs⟩
      rintro hu
      rcases mem_proj.mp hu with ⟨h, hh, huq⟩
      rw [cause_fault_iff_set_cover_causes] at hh
      rcases hh with ⟨hmod, F, hFC, hFcard, hcov⟩
      rcases CK.coversUnitFiber_sound (pairs.map Prod.fst) expectedCtx.unit hcovFiber h hmod huq with
        ⟨a, haMem, hha⟩
      rcases List.mem_map.mp haMem with ⟨p, hpMem, rfl⟩
      have hp := hallPairs p hpMem
      unfold checkBlockFTWitnesses pairwiseCauseDisjointB at hp
      simp only [Bool.and_eq_true, decide_eq_true_eq] at hp
      rcases hp with ⟨⟨hcard, hdisj⟩, hallW⟩
      have hWsubV : p.2 ⊆ violatedEvidence CK.sat (admissibleIdFinset E expectedCtx.cutoffTime expectedCtx.targetKind) h := by
        intro w hw
        rcases hallW w hw with ⟨hadm, href⟩
        rw [mem_violatedEvidence]
        exact ⟨mem_admissibleIdFinset.mpr hadm, CK.blockRefuted_sound p.1 w href h hha⟩
      exact pigeonhole_cause_disjoint_not_covered CM hcard hdisj hFC hFcard (hWsubV.trans hcov)
  · rw [if_neg hcond] at hver
    exact absurd hver (by decide)

/-- Fail-safe verified `k`-fault-tolerant outer unit set for ANY untrusted solver. -/
def verifiedFTOuterUnits (CK : AtomicCheckerContract Ω U A ι) (CM : CauseModel C ι)
    (E : List (VerifiableEvidenceMeta ι))
    (modelId : Nat) (τ : Time) (kind : EntityKind) (t : Time) (k : Nat)
    (solver : U → Option (FaultTolerantExclusionCert U A ι)) : Set U :=
  {u | match solver u with
       | none => True
       | some cert =>
           verifyFTCert CK CM E ⟨modelId, τ, kind, t, u⟩ k cert = false}

/-- [New Proposition] **Fault-Tolerant Fail-Safe Retention Theorem**:
    For ANY untrusted / buggy / timed-out solver `solver`,
    `C_k^{cause}(E, τ, kind) ⊆ verifiedFTOuterUnits ... solver`. -/
theorem ft_proofCarrying_failsafe_retention
    (CK : AtomicCheckerContract Ω U A ι) (CM : CauseModel C ι)
    (E : List (VerifiableEvidenceMeta ι))
    (modelId : Nat) (τ : Time) (kind : EntityKind) (t : Time) (k : Nat)
    (solver : U → Option (FaultTolerantExclusionCert U A ι)) :
    idealFTOuterUnits CK CM E τ kind k ⊆
      verifiedFTOuterUnits CK CM E modelId τ kind t k solver := by
  intro u hu
  simp only [verifiedFTOuterUnits, Set.mem_ofPred_eq]
  cases hsol : solver u with
  | none => trivial
  | some cert =>
    cases hv : verifyFTCert CK CM E ⟨modelId, τ, kind, t, u⟩ k cert with
    | false => exact hv
    | true => exact absurd hu (verifyFTCert_sound CK CM E ⟨modelId, τ, kind, t, u⟩ k cert hv)

/-- [New Proposition] **Budget Monotonicity of Certificates**:
    A certificate verified for fault budget `k₂` remains automatically valid for any
    smaller budget `k₁ ≤ k₂`. -/
theorem ftCert_valid_under_budget_decrease
    (CK : AtomicCheckerContract Ω U A ι) (CM : CauseModel C ι)
    (E : List (VerifiableEvidenceMeta ι))
    (expectedCtx : QueryContext U) {k₁ k₂ : Nat} (hle : k₁ ≤ k₂)
    (cert : FaultTolerantExclusionCert U A ι)
    (hver : verifyFTCert CK CM E expectedCtx k₂ cert = true) :
    verifyFTCert CK CM E expectedCtx k₁ cert = true := by
  rcases cert with ⟨ctx, budget, body⟩
  unfold verifyFTCert at hver ⊢
  dsimp only at hver ⊢
  by_cases hcond : ((ctx == expectedCtx) && decide (k₂ ≤ budget)) = true
  · rw [if_pos hcond] at hver
    simp only [Bool.and_eq_true, decide_eq_true_eq] at hcond
    have hcond1 : ((ctx == expectedCtx) && decide (k₁ ≤ budget)) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]
      exact ⟨hcond.1, hle.trans hcond.2⟩
    rw [if_pos hcond1]
    cases body with
    | directUnitWitnesses W =>
      unfold checkDirectFTWitnesses at hver ⊢
      simp only [Bool.and_eq_true, decide_eq_true_eq] at hver ⊢
      exact ⟨⟨by omega, hver.1.2⟩, hver.2⟩
    | abstractPartitionWitnesses pairs =>
      simp only [Bool.and_eq_true, List.all_eq_true] at hver ⊢
      refine ⟨hver.1, fun p hp => ?_⟩
      have hpv := hver.2 p hp
      unfold checkBlockFTWitnesses at hpv ⊢
      simp only [Bool.and_eq_true, decide_eq_true_eq] at hpv ⊢
      exact ⟨⟨by omega, hpv.1.2⟩, hpv.2⟩
  · rw [if_neg hcond] at hver
    exact absurd hver (by decide)

end FTVerifier

/-! ## Counterexamples for Budget Increase & Shared-Cause Rejection -/

/-- [New Counterexample / Witness] **Budget Increase Invalidates Certificate**:
    A valid `k = 0` certificate (with 1 witness) is rejected when budget increases to `k = 1`. -/
theorem counterexample_budget_increase_invalidates_cert :
    ∃ (CK : AtomicCheckerContract (Fin 2) (Fin 2) Unit (Fin 2))
      (CM : CauseModel (Fin 2) (Fin 2))
      (E : List (VerifiableEvidenceMeta (Fin 2)))
      (ctx : QueryContext (Fin 2))
      (cert : FaultTolerantExclusionCert (Fin 2) Unit (Fin 2)),
      verifyFTCert CK CM E ctx 0 cert = true ∧
      verifyFTCert CK CM E ctx 1 cert = false := by
  let CK : AtomicCheckerContract (Fin 2) (Fin 2) Unit (Fin 2) :=
    { modelSpace := Set.univ, q := fun h => {h}, sat := fun _ => {0}, γ := fun _ => Set.univ
      unitRefutedBy := fun _ u => u == 1, blockRefutedBy := fun _ _ => false,
      coversUnitFiber := fun _ _ => false
      unitRefuted_sound := by
        intro _ u href h _ huq hsat
        simp only [beq_iff_eq] at href; subst href
        rw [Set.mem_singleton_iff] at huq hsat; rw [hsat] at huq
        exact absurd huq (by decide)
      blockRefuted_sound := by intro _ _ h; simp at h
      coversUnitFiber_sound := by intro _ _ h; simp at h }
  let CM : CauseModel (Fin 2) (Fin 2) := { causes := {0, 1}, affects := fun c => {c} }
  let m₀ : VerifiableEvidenceMeta (Fin 2) := ⟨0, 1, 2, .person, .public_, .confirmed⟩
  let ctx : QueryContext (Fin 2) := ⟨1, 5, .person, 10, 1⟩
  let cert : FaultTolerantExclusionCert (Fin 2) Unit (Fin 2) :=
    ⟨ctx, 0, .directUnitWitnesses {0}⟩
  exact ⟨CK, CM, [m₀], ctx, cert, by decide, by decide⟩

/-- [New Counterexample / Witness] **Shared-Cause Witness Set Rejected**:
    Two refuting witnesses `{0, 1}` that share a SINGLE common cause `c = 0`
    (`affects 0 = {0, 1}`) fail `pairwiseCauseDisjointB` and are REJECTED by `verifyFTCert`
    for `k = 1`, safely preventing false exclusion under common-cause failure! -/
theorem counterexample_shared_cause_witness_rejected :
    ∃ (CK : AtomicCheckerContract (Fin 2) (Fin 2) Unit (Fin 2))
      (CM : CauseModel (Fin 1) (Fin 2))
      (E : List (VerifiableEvidenceMeta (Fin 2)))
      (ctx : QueryContext (Fin 2))
      (cert : FaultTolerantExclusionCert (Fin 2) Unit (Fin 2)),
      verifyFTCert CK CM E ctx 1 cert = false := by
  let CK : AtomicCheckerContract (Fin 2) (Fin 2) Unit (Fin 2) :=
    { modelSpace := Set.univ, q := fun h => {h}, sat := fun _ => {0}, γ := fun _ => Set.univ
      unitRefutedBy := fun _ u => u == 1, blockRefutedBy := fun _ _ => false,
      coversUnitFiber := fun _ _ => false
      unitRefuted_sound := by
        intro _ u href h _ huq hsat
        simp only [beq_iff_eq] at href; subst href
        rw [Set.mem_singleton_iff] at huq hsat; rw [hsat] at huq
        exact absurd huq (by decide)
      blockRefuted_sound := by intro _ _ h; simp at h
      coversUnitFiber_sound := by intro _ _ h; simp at h }
  let CM : CauseModel (Fin 1) (Fin 2) := { causes := {0}, affects := fun _ => {0, 1} }
  let m₀ : VerifiableEvidenceMeta (Fin 2) := ⟨0, 1, 2, .person, .public_, .confirmed⟩
  let m₁ : VerifiableEvidenceMeta (Fin 2) := ⟨1, 1, 2, .person, .public_, .confirmed⟩
  let ctx : QueryContext (Fin 2) := ⟨1, 5, .person, 10, 1⟩
  let cert : FaultTolerantExclusionCert (Fin 2) Unit (Fin 2) :=
    ⟨ctx, 1, .directUnitWitnesses {0, 1}⟩
  exact ⟨CK, CM, [m₀, m₁], ctx, cert, by decide⟩

end FootprintWeftMath.Phase2.FaultTolerantPCE
