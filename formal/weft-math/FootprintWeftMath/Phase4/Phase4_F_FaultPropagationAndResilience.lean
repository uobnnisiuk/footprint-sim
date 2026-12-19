import Mathlib.Data.Set.Basic
import Mathlib.Data.Finset.Basic
import Mathlib.Data.Finset.Card
import Mathlib.Data.Fintype.Fin
import FootprintWeftMath.Basic
import FootprintWeftMath.Phase2.Phase2_02_CommonCauseFaultModels
import FootprintWeftMath.Phase3.Phase3_C_SpatiotemporalPrismPropagation
import FootprintWeftMath.Phase3.Phase3_F_CompoundProofCarrying
import FootprintWeftMath.Phase4.Phase4_A_TemporalWeftNetwork
import FootprintWeftMath.Phase4.Phase4_B_GeneralPropagationLimits

/-!
# Phase 4 / Research F: Fault Propagation, Edge-Disjoint ≠ Cause-Disjoint, and Network Resilience

Formalizes the safety hazards and resilience conditions of network-wide weft propagation:
1. **Single-Fault Network Amplification (`counterexample_single_fault_propagates_to_distant_target`)**:
   A single faulty public observation on entity `C` propagates along valid encounters
   `A ↔ B ↔ C` and falsely excludes `A`'s true location at `k = 0`!
2. **Edge-Disjoint Paths Can Still Share a Common Fault Cause (`counterexample_edge_disjoint_paths_share_cause`)**:
   Two completely edge-disjoint propagation paths `P₁ = {0, 1}` and `P₂ = {2, 3}` (`P₁ ∩ P₂ = ∅`)
   nevertheless fail `PairwiseCoreCauseDisjoint` under a common-cause model `CM` where a single
   cause `c = 0` (e.g., a shared corrupted BLE gateway / clock server / upstream sighting) affects
   both `1 ∈ P₁` and `3 ∈ P₂`. Thus 1 single cause fault (`k = 1`) corrupts BOTH paths simultaneously!
   This proves: **Graph Edge-Disjointness (Menger's Theorem) ≠ Common-Cause Resilience**!
3. **Network Cause-Disjoint Path Packing Theorem (`network_cause_disjoint_paths_sound`)**:
   Connects multi-path network propagation to Phase 3's `verifyCompoundFTCert_sound`:
   treating each refuting propagation path `P_j` as a compound core `K_j`, IF the assembled
   certificate is accepted by `verifyCompoundFTCert` (which presupposes the soundness of the
   concrete checker under `CompoundCheckerContract`), THEN `u ∉ C_k^{cause}` follows.
   This is a CONDITIONAL guarantee inside the formal model: it presupposes that the cause
   model `CM` registers every actual fault cause, that dependency tags are complete (no
   under-estimation), that the number of active fault causes is at most `k`, and that the
   world model (`ValidWorld`) holds. It is NOT an unconditional safety claim about any
   concrete implementation or the real world.
   NOTE (stage-2 addition): the path-to-core connection itself is now formalized in
   `Phase4_G_PathCoreConnection.lean` (dependency evidence sets, the `evidenceCauses`
   construction containing every registered cause of every admissible evidence item
   including the origin observation, an iff characterization of pairwise core cause
   disjointness, and a counterexample showing that TRUNCATED cores can fake
   disjointness). What remains UNFORMALIZED is also stated there: `WeftChain` hops carry
   no evidence IDs, so extracting an evidence set from a geometric chain stays outside
   Lean, and the soundness of any concrete checker remains a contract assumption.

## Epistemic Classification
- **Footprint Extension**: Lifting network propagation paths into Phase 3's `CompoundFTCert`
  so network-level inference inherits machine-verified common-cause fault tolerance.
- **New Proposition / Theorem**:
  1. `network_cause_disjoint_paths_sound`: `k + 1` cause-disjoint propagation paths soundly
     exclude `u` from `C_k^{cause}` (solver-independent but NOT premise-free: conditional on
     the soundness of `CompoundCheckerContract`; see item 3 above and the theorem docstring).
- **New Counterexample / Witness**:
  1. `counterexample_single_fault_propagates_to_distant_target`
  2. `counterexample_edge_disjoint_paths_share_cause`
-/

namespace FootprintWeftMath.Phase4.FaultResilience

open FootprintWeftMath
open FootprintWeftMath.Phase2.CompactPCE
open FootprintWeftMath.Phase2.CommonCauseFaults
open FootprintWeftMath.Phase3.SpatiotemporalPrism
open FootprintWeftMath.Phase3.CompoundPCE
open FootprintWeftMath.Phase4.TemporalWeftNetwork
open FootprintWeftMath.Phase4.GeneralPropagation

/-- [New Counterexample / Witness] **Single Faulty Observation Propagates to Distant Target**:
    True world: `A, B, C` are all stationary at location `5` (`h e t = 5`).
    Encounters `A↔B` at `t=0` and `B↔C` at `t=1` are 100% TRUE!
    Only ONE observation is faulty: `C` is falsely reported at `0` at `t=2` (instead of `5`).
    Under `k = 0` propagation with `vmax = 1`, the chain deduces `dist (h A 0) 0 ≤ 2`,
    which **falsely excludes `A`'s true location `5`**! -/
theorem counterexample_single_fault_propagates_to_distant_target :
    let hTrue : Fin 3 → Time → Nat := fun _ _ => 5
    let vmax : Fin 3 → Nat := fun _ => 1
    let hopAB : ChainHop (Fin 3) := ⟨0, 1, 0, 0, 0⟩
    let hopBC : ChainHop (Fin 3) := ⟨1, 2, 1, 1, 0⟩
    -- True world is valid and satisfies BOTH encounters:
    ValidWorld lineMetric vmax hTrue ∧
    SatisfiesHop lineMetric hTrue hopAB ∧
    SatisfiesHop lineMetric hTrue hopBC ∧
    -- Yet the propagated radius from the single faulty obs `C at 0 (t=2)` is `2`,
    -- which falsely excludes `hTrue 0 0 = 5`!
    ¬ (lineMetric.dist (hTrue 0 0) 0 ≤
        vmax 0 * maxWindowGap 0 0 0 0 + 0 +
          (vmax 1 * maxWindowGap 0 0 1 1 + 0 +
            (vmax 2 * maxWindowGap 1 1 2 2 + 0))) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro e t; simp [lineMetric]
  · exact ⟨0, le_rfl, le_rfl, by simp [lineMetric]⟩
  · exact ⟨1, le_rfl, le_rfl, by simp [lineMetric]⟩
  · simp [lineMetric, maxWindowGap]

/-- [New Counterexample / Witness] **Edge-Disjoint Paths Can Share a Single Common Cause**:
    Two propagation paths `P₁ = {0, 1}` and `P₂ = {2, 3}` share ZERO evidence items
    (`Disjoint P₁ P₂`, i.e., edge-disjoint in the network graph!).
    Yet under `CM` where cause `c = 0` (e.g., a shared clock-desynced relay or shared upstream
    feed) affects `{1, 3}`, `P₁` and `P₂` are NOT cause-disjoint (`¬ PairwiseCoreCauseDisjoint`),
    and the single-cause fault `F = {0}` corrupts BOTH `P₁` and `P₂` simultaneously! -/
theorem counterexample_edge_disjoint_paths_share_cause :
    let P1 : Finset (Fin 4) := {0, 1}
    let P2 : Finset (Fin 4) := {2, 3}
    let CM : CauseModel (Fin 3) (Fin 4) :=
      { causes := {0, 1, 2}
        affects := fun c =>
          match c.val with
          | 0 => {1, 3}  -- Shared common cause touching BOTH paths!
          | 1 => {0}
          | _ => {2} }
    -- Edge-disjoint:
    Disjoint P1 P2 ∧
    -- Yet NOT cause-disjoint:
    ¬ PairwiseCoreCauseDisjoint CM {P1, P2} ∧
    -- And 1 single fault `F = {0}` corrupts BOTH paths simultaneously!
    ((∃ e ∈ P1, e ∈ corruptedBy CM ({0} : Finset (Fin 3))) ∧
     (∃ e ∈ P2, e ∈ corruptedBy CM ({0} : Finset (Fin 3)))) := by
  refine ⟨by decide, ?_, ?_, ?_⟩
  · intro hdisj
    have heq : ({0, 1} : Finset (Fin 4)) = ({2, 3} : Finset (Fin 4)) :=
      hdisj 0 (by decide) {0, 1} (by decide) {2, 3} (by decide)
        ⟨1, by decide, by decide⟩ ⟨3, by decide, by decide⟩
    exact absurd heq (by decide)
  · exact ⟨1, by decide, by decide⟩
  · exact ⟨3, by decide, by decide⟩

/-- [Footprint Extension / New Proposition] **Network Cause-Disjoint Path Packing Soundness**:
    Given a network propagation checker `CC` and common-cause model `CM`, if a solver provides
    a `CompoundFTCert` whose cores are `k + 1` pairwise cause-disjoint propagation paths
    accepted by `verifyCompoundFTCert`, then `expectedCtx.unit ∉ C_k^{cause}`.
    Precision (wording unified with Phase 3, 2026-12-18): the quantification over solvers is
    unrestricted -- the guarantee does not depend on the solver's correctness -- but it is NOT
    premise-free ("unconditional" would overstate it): the statement is about a FIXED
    `CompoundCheckerContract CC` and the proof routes through `verifyCompoundFTCert_sound`,
    hence through the soundness hypothesis `CC.coreRefutesUnit_sound`. It also presupposes
    that the cause model `CM` registers every actual fault cause, that dependency tags are
    complete (no under-estimation), and that at most `k` fault causes are active. "Zero false
    exclusions under up to `k` common-cause faults" is a statement inside this formal model,
    not an unconditional safety claim about any concrete implementation or the real world. -/
theorem network_cause_disjoint_paths_sound
    {Ω U C ι : Type*} [DecidableEq U] [DecidableEq C] [DecidableEq ι]
    (CC : CompoundCheckerContract Ω U ι) (CM : CauseModel C ι)
    (E : List (VerifiableEvidenceMeta ι))
    (expectedCtx : QueryContext U) (k : Nat)
    (pathCert : CompoundFTCert U ι)
    (hver : verifyCompoundFTCert CC CM E expectedCtx k pathCert = true) :
    expectedCtx.unit ∉ idealCompoundFTOuter CC CM E expectedCtx.cutoffTime expectedCtx.targetKind k :=
  verifyCompoundFTCert_sound CC CM E expectedCtx k pathCert hver

end FootprintWeftMath.Phase4.FaultResilience
