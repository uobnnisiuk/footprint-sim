import Mathlib.Data.Set.Basic
import Mathlib.Data.Finset.Basic
import Mathlib.Data.Finset.Card
import Mathlib.Algebra.Order.BigOperators.Group.Finset
import Mathlib.Tactic.FinCases
import FootprintWeftMath.Basic
import FootprintWeftMath.Phase2.Phase2_01_CompactProofCarrying
import FootprintWeftMath.Phase2.Phase2_02_CommonCauseFaultModels
import FootprintWeftMath.Phase2.Phase2_03_FaultTolerantProofCarrying

/-!
# Phase 3 / Research F: Compound Proof-Carrying Exclusion for Complementary & Global Refutations

Connects Phase 3 Research A–C (global consistency MUCs, higher-order complementary wefts,
multi-warp encounter chains) to Phase 2's Proof-Carrying Exclusion + Common-Cause Fault
Tolerance!

## Key Discovery & Motivation
1. **Incompleteness of Phase 2's Single-Evidence Atomic Verifier**
   (formalized as part of `witness_phase2_incomplete_and_phase3_compound_succeeds` below):
   Phase 2's `verifyFTCert` with `directUnitWitnesses` required each individual witness `w ∈ W`
   to satisfy `unitRefutedBy w u = true`. When unit `u` is excluded ONLY by a **complementary
   pair** `{e₀, e₁}` (neither `e₀` nor `e₁` alone refutes `u`!), NO single-evidence certificate
   can ever be accepted — even at `k = 0`! Note the formalized content is an existence
   statement (two single evidences each failing to refute the unit, via the soundness
   contract of any sound atomic checker); the conclusion about Phase 2's verifier is
   drawn from it in prose, not as a Lean statement about `verifyFTCert` itself.
2. **Generalized Compound Core-Packing Certificate (`CompoundFTCert`)**:
   A **Compound Core** `K : Finset ι` is a small set of admissible evidence items (e.g., a
   complementary pair/triple, a 3-cycle MUC, or a multi-warp encounter chain) whose joint
   conjunction refutes `(Ω_M, u)`:
   `coreRefutesUnit K u = true → ∀ h ∈ Ω_M, u ∈ q h → ∃ e ∈ K, h ∉ sat e`.
   Under a `CauseModel CM` with fault budget `k`, the solver submits a list/finset of
   `k + 1` compound cores `Cores : Finset (Finset ι)` that are **Pairwise Cause-Disjoint as
   Cores** (`PairwiseCoreCauseDisjoint CM Cores`): NO single cause `c ∈ CM.causes` intersects
   two distinct cores `K₁ ≠ K₂ ∈ Cores`!
3. **Generalized Core-Packing Pigeonhole Theorem (`compound_pigeonhole_cores_sound`)**:
   If `|Cores| ≥ k + 1` and `PairwiseCoreCauseDisjoint CM Cores`, then for ANY subset `F ⊆ CM.causes`
   of size `≤ k`, there exists an **entirely uncorrupted core** `K ∈ Cores` disjoint from
   `corruptedBy CM F`! Hence `u ∉ C_k^{cause}(E)`!

## Epistemic Classification
- **Known Theorem Application**: Hypergraph packing dual lower bound (generalizing element
  packing to core/clause packing).
- **Footprint Extension**: Generalizing Phase 2's `verifyFTCert` to `verifyCompoundFTCert`
  so complementary pairs, global MUCs, and multi-warp chains become first-class, machine-
  verifiable exclusion certificates under common-cause faults.
- **New Proposition / Theorem**:
  1. `compound_pigeonhole_cores_sound`: Generalized `(k+1)`-core-packing refutation theorem.
  2. `verifyCompoundFTCert_sound`: Soundness of the executable compound FT verifier over
     arbitrary (possibly infinite) `Ω`.
  3. `compound_ft_failsafe_retention`: Solver-independent fail-safe inclusion
     `C_k^{cause}(E) ⊆ C_verified_compound` for ANY untrusted solver. The
     guarantee does not depend on the solver's correctness, but it is NOT
     premise-free: it is conditional on the soundness of the given
     `CompoundCheckerContract` (its `coreRefutesUnit_sound` field), through
     `verifyCompoundFTCert_sound`. (Wording precision, Codex review 2026-12-18:
     an earlier version of this summary said "unconditional", which overstated
     the guarantee.)
- **New Counterexample / Witness**:
  1. `witness_phase2_incomplete_and_phase3_compound_succeeds` (single merged theorem):
     exhibits an instance where neither single evidence refutes the unit (so Phase 2's
     single-evidence verifier cannot express the complementary exclusion even at
     `k = 0`), yet `verifyCompoundFTCert` accepts the complementary core `{0, 1}`.
-/

namespace FootprintWeftMath.Phase3.CompoundPCE

open FootprintWeftMath
open FootprintWeftMath.Phase2.CompactPCE
open FootprintWeftMath.Phase2.CommonCauseFaults
open FootprintWeftMath.Phase2.FaultTolerantPCE

section CorePackingPigeonhole

variable {C ι : Type*} [DecidableEq C] [DecidableEq ι]

/-- Cause `c` touches (can corrupt at least one evidence item in) compound core `K`. -/
abbrev CauseTouchesCore (CM : CauseModel C ι) (c : C) (K : Finset ι) : Prop :=
  ∃ e ∈ K, e ∈ CM.affects c

/-- Pairwise cause-disjointness of a family of compound cores `Cores : Finset (Finset ι)`:
    no single cause `c ∈ CM.causes` can touch two distinct cores `K₁ ≠ K₂ ∈ Cores`. -/
abbrev PairwiseCoreCauseDisjoint (CM : CauseModel C ι) (Cores : Finset (Finset ι)) : Prop :=
  ∀ c ∈ CM.causes, ∀ K₁ ∈ Cores, ∀ K₂ ∈ Cores,
    CauseTouchesCore CM c K₁ → CauseTouchesCore CM c K₂ → K₁ = K₂

/-- Decidable boolean checker for `PairwiseCoreCauseDisjoint`. -/
def pairwiseCoreCauseDisjointB (CM : CauseModel C ι) (Cores : Finset (Finset ι)) : Bool :=
  decide (PairwiseCoreCauseDisjoint CM Cores)

/-- [New Proposition] **Generalized Core-Packing Pigeonhole Theorem**:
    If `Cores` contains at least `k + 1` pairwise cause-disjoint compound cores under `CM`,
    then for ANY subset `F ⊆ CM.causes` of size `≤ k`, there exists at least one core
    `K ∈ Cores` that is **completely untouched** by `corruptedBy CM F`
    (`∀ e ∈ K, e ∉ corruptedBy CM F`)! -/
theorem compound_pigeonhole_cores_sound
    (CM : CauseModel C ι) {Cores : Finset (Finset ι)} {k : Nat}
    (hcard : k + 1 ≤ Cores.card)
    (hdisj : PairwiseCoreCauseDisjoint CM Cores)
    {F : Finset C} (hFC : F ⊆ CM.causes) (hFcard : F.card ≤ k) :
    ∃ K ∈ Cores, ∀ e ∈ K, e ∉ corruptedBy CM F := by
  classical
  by_contra hno
  push_neg at hno
  -- Every K ∈ Cores has some e ∈ K ∩ corruptedBy CM F, hence some c ∈ F touching K.
  have hsub : Cores ⊆ F.biUnion (fun c => Cores.filter (fun K => CauseTouchesCore CM c K)) := by
    intro K hK
    rcases hno K hK with ⟨e, heK, heCor⟩
    rcases Finset.mem_biUnion.mp heCor with ⟨c, hcF, heAff⟩
    exact Finset.mem_biUnion.mpr ⟨c, hcF, Finset.mem_filter.mpr ⟨hK, ⟨e, heK, heAff⟩⟩⟩
  have hle1 : Cores.card ≤ (F.biUnion (fun c => Cores.filter (fun K => CauseTouchesCore CM c K))).card :=
    Finset.card_le_card hsub
  have hle2 : (F.biUnion (fun c => Cores.filter (fun K => CauseTouchesCore CM c K))).card ≤
      ∑ c ∈ F, (Cores.filter (fun K => CauseTouchesCore CM c K)).card :=
    Finset.card_biUnion_le
  have hle3 : ∑ c ∈ F, (Cores.filter (fun K => CauseTouchesCore CM c K)).card ≤ ∑ _c ∈ F, 1 := by
    apply Finset.sum_le_sum
    intro c hcF
    apply Finset.card_le_one.mpr
    intro K₁ hK₁ K₂ hK₂
    rw [Finset.mem_filter] at hK₁ hK₂
    exact hdisj c (hFC hcF) K₁ hK₁.1 K₂ hK₂.1 hK₁.2 hK₂.2
  have hsum1 : (∑ _c ∈ F, (1 : Nat)) = F.card := by simp
  have hCleF : Cores.card ≤ F.card := by
    calc Cores.card
        ≤ (F.biUnion (fun c => Cores.filter (fun K => CauseTouchesCore CM c K))).card := hle1
      _ ≤ ∑ c ∈ F, (Cores.filter (fun K => CauseTouchesCore CM c K)).card := hle2
      _ ≤ ∑ _c ∈ F, 1 := hle3
      _ = F.card := hsum1
  omega

end CorePackingPigeonhole

/-! ## Compound Fault-Tolerant Checker Contract & Executable Verifier -/

/-- Trusted semantic contract for a **Compound Core Checker** (e.g., complementary-pair
    checker, global MUC checker, or multi-warp prism chain checker):
    `coreRefutesUnit K u = true → ∀ h ∈ modelSpace, u ∈ q h → ∃ e ∈ K, h ∉ sat e`. -/
structure CompoundCheckerContract (Ω U ι : Type*) where
  modelSpace : Set Ω
  q : Ω → Set U
  sat : ι → Set Ω
  coreRefutesUnit : Finset ι → U → Bool
  coreRefutesUnit_sound : ∀ K u, coreRefutesUnit K u = true →
    ∀ h ∈ modelSpace, u ∈ q h → ∃ e ∈ K, h ∉ sat e

/-- Context-bound Compound Fault-Tolerant Exclusion Certificate carrying a family of
    `k + 1` pairwise cause-disjoint compound cores `cores`. -/
structure CompoundFTCert (U ι : Type*) where
  ctx : QueryContext U
  certBudget : Nat
  cores : Finset (Finset ι)

section CompoundVerifier

variable {Ω U C ι : Type*} [DecidableEq U] [DecidableEq C] [DecidableEq ι]

/-- **Executable Compound Fault-Tolerant Exclusion Verifier**:
    Checks context match, budget compatibility, `k + 1 ≤ cores.card`, pairwise core cause-
    disjointness, admissibility of every evidence ID in every core, and `coreRefutesUnit`
    for every core — without enumerating `Ω` and without solving Set Cover!
    Qualification (Phase 2 guarantee boundary, restored in independent verification
    2026-12-18): this concerns the verifier's STRUCTURAL checks only. The cost of the
    concrete checker `coreRefutesUnit` is not bounded by the contract; if a concrete
    checker enumerates histories internally, the end-to-end cost includes that
    enumeration. "No full-history search" holds only for checkers that do not
    enumerate histories. (The Phase 3 PoC's `core_refutes_unit` DOES scan all
    histories of the unit, so the PoC's end-to-end cost is checker-dominated.) -/
def verifyCompoundFTCert (CC : CompoundCheckerContract Ω U ι) (CM : CauseModel C ι)
    (E : List (VerifiableEvidenceMeta ι))
    (expectedCtx : QueryContext U) (requiredBudget : Nat)
    (cert : CompoundFTCert U ι) : Bool :=
  if (cert.ctx == expectedCtx) && decide (requiredBudget ≤ cert.certBudget) then
    decide (requiredBudget + 1 ≤ cert.cores.card) &&
    pairwiseCoreCauseDisjointB CM cert.cores &&
    decide (∀ K ∈ cert.cores,
      CC.coreRefutesUnit K expectedCtx.unit = true ∧
      ∀ e ∈ K, isAdmissibleIn E expectedCtx.cutoffTime expectedCtx.targetKind e = true)
  else
    false

/-- Ideal `k`-cause-fault-tolerant outer unit set for `CompoundCheckerContract`. -/
def idealCompoundFTOuter (CC : CompoundCheckerContract Ω U ι) (CM : CauseModel C ι)
    (E : List (VerifiableEvidenceMeta ι)) (τ : Time) (kind : EntityKind) (k : Nat) : Set U :=
  causeFaultOuterUnits CM CC.q CC.modelSpace CC.sat (admissibleIdFinset E τ kind) k

/-- [New Proposition] **Compound Fault-Tolerant Verifier Soundness Theorem**:
    If `verifyCompoundFTCert` returns `true`, then `expectedCtx.unit ∉ C_k^{cause}(E, τ, kind)`
    over arbitrary (possibly infinite) `Ω`! -/
theorem verifyCompoundFTCert_sound (CC : CompoundCheckerContract Ω U ι) (CM : CauseModel C ι)
    (E : List (VerifiableEvidenceMeta ι))
    (expectedCtx : QueryContext U) (k : Nat)
    (cert : CompoundFTCert U ι)
    (hver : verifyCompoundFTCert CC CM E expectedCtx k cert = true) :
    expectedCtx.unit ∉ idealCompoundFTOuter CC CM E expectedCtx.cutoffTime expectedCtx.targetKind k := by
  rcases cert with ⟨ctx, budget, cores⟩
  unfold verifyCompoundFTCert at hver
  dsimp only at hver
  by_cases hcond : ((ctx == expectedCtx) && decide (k ≤ budget)) = true
  · rw [if_pos hcond] at hver
    unfold pairwiseCoreCauseDisjointB at hver
    simp only [Bool.and_eq_true, decide_eq_true_eq] at hver
    rcases hver with ⟨⟨hcard, hdisj⟩, hallCores⟩
    rintro hu
    rcases mem_proj.mp hu with ⟨h, hh, huq⟩
    rw [cause_fault_iff_set_cover_causes] at hh
    rcases hh with ⟨hmod, F, hFC, hFcard, hcov⟩
    rcases compound_pigeonhole_cores_sound CM hcard hdisj hFC hFcard with ⟨K, hKmem, hKclean⟩
    rcases hallCores K hKmem with ⟨href, hadmK⟩
    rcases CC.coreRefutesUnit_sound K expectedCtx.unit href h hmod huq with ⟨e, heK, hnotSat⟩
    have heAdm : e ∈ admissibleIdFinset E expectedCtx.cutoffTime expectedCtx.targetKind :=
      mem_admissibleIdFinset.mpr (hadmK e heK)
    have heViol : e ∈ violatedEvidence CC.sat (admissibleIdFinset E expectedCtx.cutoffTime expectedCtx.targetKind) h := by
      rw [mem_violatedEvidence]
      exact ⟨heAdm, hnotSat⟩
    exact hKclean e heK (hcov heViol)
  · rw [if_neg hcond] at hver
    exact absurd hver (by decide)

/-- Fail-safe verified outer unit set for ANY untrusted compound-certificate solver,
    under a FIXED `CompoundCheckerContract CC`: the retention guarantee below is
    independent of the solver's correctness, but conditional on the contract's
    soundness field `CC.coreRefutesUnit_sound`. -/
def verifiedCompoundFTOuter (CC : CompoundCheckerContract Ω U ι) (CM : CauseModel C ι)
    (E : List (VerifiableEvidenceMeta ι))
    (modelId : Nat) (τ : Time) (kind : EntityKind) (t : Time) (k : Nat)
    (solver : U → Option (CompoundFTCert U ι)) : Set U :=
  {u | match solver u with
       | none => True
       | some cert =>
           verifyCompoundFTCert CC CM E ⟨modelId, τ, kind, t, u⟩ k cert = false}

/-- [New Proposition] **Compound Fault-Tolerant Fail-Safe Retention Theorem**:
    For ANY untrusted / buggy / timed-out solver,
    `C_k^{cause}(E, τ, kind) ⊆ verifiedCompoundFTOuter ... solver`.
    Precision (Codex review 2026-12-18): the quantification over solvers is
    unrestricted — no assumption on the solver is made — but the statement is
    about a FIXED `CompoundCheckerContract CC` and the proof routes through
    `verifyCompoundFTCert_sound`, hence through the soundness hypothesis
    `CC.coreRefutesUnit_sound`. The guarantee is solver-independent, NOT
    premise-free ("unconditional" in earlier prose was an overstatement). -/
theorem compound_ft_failsafe_retention (CC : CompoundCheckerContract Ω U ι) (CM : CauseModel C ι)
    (E : List (VerifiableEvidenceMeta ι))
    (modelId : Nat) (τ : Time) (kind : EntityKind) (t : Time) (k : Nat)
    (solver : U → Option (CompoundFTCert U ι)) :
    idealCompoundFTOuter CC CM E τ kind k ⊆
      verifiedCompoundFTOuter CC CM E modelId τ kind t k solver := by
  intro u hu
  simp only [verifiedCompoundFTOuter, Set.mem_ofPred_eq]
  cases hsol : solver u with
  | none => trivial
  | some cert =>
    cases hv : verifyCompoundFTCert CC CM E ⟨modelId, τ, kind, t, u⟩ k cert with
    | false => exact hv
    | true => exact absurd hu (verifyCompoundFTCert_sound CC CM E ⟨modelId, τ, kind, t, u⟩ k cert hv)

end CompoundVerifier

/-! ## Contrast: Phase 2 Single-Refuter Incompleteness vs Phase 3 Compound Witness -/

/-- [New Counterexample / Witness] **Phase 2 Single-Evidence Verifier Cannot Express
    Complementary Exclusion (Even at `k = 0`)**:
    On the 4-history / 2-unit complementarity instance (`f(0)=f(1)=0`, `f(2)=f(3)=1`,
    `S 0 = {0, 2}`, `S 1 = {0, 3}`):
    - Neither `e = 0` nor `e = 1` alone refutes unit `1` (since `2 ∈ S 0` and `3 ∈ S 1`),
    - Therefore ANY sound `AtomicCheckerContract` MUST have `unitRefutedBy 0 1 = false` and
      `unitRefutedBy 1 1 = false`, so NO Phase 2 `directUnitWitnesses` cert can succeed!
    - YET the compound core `K = {0, 1}` jointly refutes unit `1`, and `verifyCompoundFTCert`
      accepts `cores = {{0, 1}}` at `k = 0`! -/
theorem witness_phase2_incomplete_and_phase3_compound_succeeds :
    ∃ (CC : CompoundCheckerContract (Fin 4) (Fin 2) (Fin 2))
      (CM : CauseModel (Fin 2) (Fin 2))
      (E : List (VerifiableEvidenceMeta (Fin 2)))
      (ctx : QueryContext (Fin 2)),
      -- Neither single evidence refutes unit 1:
      (∃ h ∈ CC.modelSpace, (1 : Fin 2) ∈ CC.q h ∧ h ∈ CC.sat 0) ∧
      (∃ h ∈ CC.modelSpace, (1 : Fin 2) ∈ CC.q h ∧ h ∈ CC.sat 1) ∧
      -- Yet Phase 3's Compound FT Verifier accepts the complementary core {0, 1} at k = 0!
      verifyCompoundFTCert CC CM E ctx 0 ⟨ctx, 0, {{0, 1}}⟩ = true := by
  let CC : CompoundCheckerContract (Fin 4) (Fin 2) (Fin 2) :=
    { modelSpace := Set.univ
      q := fun h => {if h.val < 2 then 0 else 1}
      sat := fun e => if e = 0 then {0, 2} else {0, 3}
      coreRefutesUnit := fun K u => (u == 1) && decide ((0 : Fin 2) ∈ K ∧ (1 : Fin 2) ∈ K)
      coreRefutesUnit_sound := by
        intro K u href h _ huq
        simp only [Bool.and_eq_true, beq_iff_eq, decide_eq_true_eq] at href
        rcases href with ⟨rfl, h0K, h1K⟩
        rw [Set.mem_singleton_iff] at huq
        fin_cases h
        · simp at huq
        · simp at huq
        · exact ⟨1, h1K, by simp⟩
        · exact ⟨0, h0K, by simp⟩ }
  let CM : CauseModel (Fin 2) (Fin 2) := { causes := {0, 1}, affects := fun c => {c} }
  let m₀ : VerifiableEvidenceMeta (Fin 2) := ⟨0, 1, 2, .person, .public_, .confirmed⟩
  let m₁ : VerifiableEvidenceMeta (Fin 2) := ⟨1, 1, 2, .person, .public_, .confirmed⟩
  let ctx : QueryContext (Fin 2) := ⟨1, 5, .person, 10, 1⟩
  refine ⟨CC, CM, [m₀, m₁], ctx, ?_, ?_, ?_⟩
  · exact ⟨2, Set.mem_univ 2, by simp [CC], by simp [CC]⟩
  · exact ⟨3, Set.mem_univ 3, by simp [CC], by simp [CC]⟩
  · decide

end FootprintWeftMath.Phase3.CompoundPCE
