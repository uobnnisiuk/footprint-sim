import Mathlib.Data.Set.Basic
import Mathlib.Data.Finset.Basic
import Mathlib.Data.Finset.Card
import Mathlib.Data.Fintype.Fin
import FootprintWeftMath.Basic
import FootprintWeftMath.Phase2.Phase2_02_CommonCauseFaultModels
import FootprintWeftMath.Phase3.Phase3_F_CompoundProofCarrying
import FootprintWeftMath.Phase4.Phase4_A_TemporalWeftNetwork
import FootprintWeftMath.Phase4.Phase4_B_GeneralPropagationLimits
import FootprintWeftMath.Phase4.Phase4_C_PercolationAndLimits

/-!
# Phase 4 / Research G (verification addendum): Path Cores → Compound Certificate Connection

Added during independent verification of Phase 4 (2026-12-18). The original
Phase 4 module F stated `network_cause_disjoint_paths_sound` as a one-line
application of Phase 3's `verifyCompoundFTCert_sound`, but the *connection*
itself — how a propagation path's evidence dependencies become a compound
core, and what must hold of the cause sets — was not formalized. This module
formalizes the evidence-set level of that connection:

* (a) `evidenceCauses`: the cause set of a path core is *constructed* as the
  set of ALL registered causes touching the core's evidence — including the
  origin public observation, which the path-core discipline requires to be a
  member of the evidence set (`cause_of_origin_mem`).
* (b) The construction cannot under-count *within the model*: enlarging the
  evidence set never shrinks the computed cause set (`evidenceCauses_mono`),
  and every cause touching any member is included by definition.
* (c) `pairwiseCoreCauseDisjoint_iff_evidenceCauses`: pairwise
  cause-disjointness of a family of cores is decidable on the FULL cause
  sets `evidenceCauses`, and the two formulations coincide.
* (d) `path_cores_connection_accepted` / `path_cores_connection_sound`: if a
  family of FULL dependency evidence sets satisfies the cardinality,
  full-cause-set disjointness, per-core refutation, and admissibility
  hypotheses, then the assembled `CompoundFTCert` is accepted by
  `verifyCompoundFTCert` and the Phase 3 guarantee applies — conditional on
  the `CompoundCheckerContract`'s soundness field, exactly as in Phase 3.

## What is deliberately NOT formalized here (explicit boundary)

* The extraction of an evidence set from a geometric `WeftChain`
  (`Phase4_B`): chain hops carry no evidence IDs, so "this `Finset ι` IS the
  full dependency set of that chain" is a modeling/implementation obligation
  of the PoC and of any deployment, not a Lean theorem.
* The soundness of any concrete checker's `coreRefutesUnit` for propagation
  balls: that is the contract hypothesis `coreRefutesUnit_sound`, unchanged
  from Phase 3.
* The completeness of the cause model `CM` with respect to the real world:
  `evidenceCauses` is complete only *relative to the registered causes and
  `affects` relation of `CM`*. An unregistered common cause (e.g. a clock
  synchronization failure shared by many wefts but absent from `CM`) is
  outside every guarantee in this development.
* `counterexample_truncated_cores_fake_disjointness` shows the dual failure:
  computing cause-disjointness on TRUNCATED cores (dropping shared evidence)
  can fake disjointness that the full dependency sets do not have.

## Epistemic Classification
- **Footprint Extension**: evidence-set-level connection between network
  propagation path cores and Phase 3 compound certificates.
- **New Proposition / Theorem**:
  1. `pairwiseCoreCauseDisjoint_iff_evidenceCauses`
  2. `path_cores_connection_accepted`, `path_cores_connection_sound`
- **New Counterexample / Witness**:
  1. `counterexample_truncated_cores_fake_disjointness`
  2. `counterexample_device_separation_breaks_chain_strengthened`
     (an actual `WeftChain` version of the Phase 4 B arithmetic witness)
  3. `witness_bridge_weft_multi_entity_jump_strengthened`
     (an actual `WeftChain` version of the Phase 4 C cardinality witness)
-/

namespace FootprintWeftMath.Phase4.PathCoreConnection

open FootprintWeftMath
open FootprintWeftMath.Phase2.CompactPCE
open FootprintWeftMath.Phase2.CommonCauseFaults
open FootprintWeftMath.Phase3.SpatiotemporalPrism
open FootprintWeftMath.Phase3.CompoundPCE
open FootprintWeftMath.Phase4.TemporalWeftNetwork
open FootprintWeftMath.Phase4.GeneralPropagation
open FootprintWeftMath.Phase4.PercolationLimits

section CauseSets

variable {C ι : Type*} [DecidableEq C] [DecidableEq ι]

/-- (a)+(b) **Full cause set of an evidence set**: every registered cause of
    `CM` that touches at least one evidence item of `K`. When `K` is a path's
    FULL dependency evidence set — including its origin public observation —
    this is the complete cause set *within the model*: it is defined by
    filtering ALL registered causes, so no modeled cause can be omitted.
    Completeness with respect to the real world is NOT claimed: causes absent
    from `CM.causes` / `CM.affects` are invisible to this construction. -/
def evidenceCauses (CM : CauseModel C ι) (K : Finset ι) : Finset C :=
  CM.causes.filter (fun c => ∃ e ∈ K, e ∈ CM.affects c)

theorem mem_evidenceCauses {CM : CauseModel C ι} {K : Finset ι} {c : C} :
    c ∈ evidenceCauses CM K ↔ c ∈ CM.causes ∧ ∃ e ∈ K, e ∈ CM.affects c := by
  simp [evidenceCauses]

/-- The origin public observation's causes are included whenever the origin
    belongs to the core — as the path-core discipline requires. A core that
    "forgot" its origin observation would silently drop those causes. -/
theorem cause_of_origin_mem {CM : CauseModel C ι} {K : Finset ι} {origin : ι}
    (horigin : origin ∈ K) {c : C} (hc : c ∈ CM.causes)
    (htouch : origin ∈ CM.affects c) :
    c ∈ evidenceCauses CM K :=
  mem_evidenceCauses.mpr ⟨hc, origin, horigin, htouch⟩

/-- Enlarging the evidence set never shrinks the computed cause set.
    Contrapositively: dropping evidence is exactly how cause sets come to be
    under-counted (see the truncation counterexample below). -/
theorem evidenceCauses_mono {CM : CauseModel C ι} {K₁ K₂ : Finset ι}
    (h : K₁ ⊆ K₂) :
    evidenceCauses CM K₁ ⊆ evidenceCauses CM K₂ := by
  intro c hc
  rw [mem_evidenceCauses] at hc ⊢
  obtain ⟨hcC, e, he, hea⟩ := hc
  exact ⟨hcC, e, h he, hea⟩

/-- (c) **Characterization of pairwise cause-disjointness on full cause sets**:
    a family of cores is pairwise cause-disjoint (`PairwiseCoreCauseDisjoint`)
    if and only if the FULL cause sets of any two distinct members are
    disjoint. Cause-disjointness may therefore be decided on `evidenceCauses`
    — but only on the full sets. -/
theorem pairwiseCoreCauseDisjoint_iff_evidenceCauses
    (CM : CauseModel C ι) (Cores : Finset (Finset ι)) :
    PairwiseCoreCauseDisjoint CM Cores ↔
      ∀ K₁ ∈ Cores, ∀ K₂ ∈ Cores, K₁ ≠ K₂ →
        Disjoint (evidenceCauses CM K₁) (evidenceCauses CM K₂) := by
  constructor
  · intro hdisj K₁ hK₁ K₂ hK₂ hne
    rw [Finset.disjoint_left]
    intro c hc₁ hc₂
    rw [mem_evidenceCauses] at hc₁ hc₂
    exact hne (hdisj c hc₁.1 K₁ hK₁ K₂ hK₂ hc₁.2 hc₂.2)
  · intro hdisj c hc K₁ hK₁ K₂ hK₂ ht₁ ht₂
    by_contra hne
    have hcm₁ : c ∈ evidenceCauses CM K₁ := mem_evidenceCauses.mpr ⟨hc, ht₁⟩
    have hcm₂ : c ∈ evidenceCauses CM K₂ := mem_evidenceCauses.mpr ⟨hc, ht₂⟩
    exact (Finset.disjoint_left.mp (hdisj K₁ hK₁ K₂ hK₂ hne)) hcm₁ hcm₂

/-- [New Counterexample] **Truncated cores fake cause-disjointness**:
    Two paths whose FULL dependency sets `K₁ = {0, 2}` and `K₂ = {1, 2}` share
    evidence `2`, touched by the single registered cause `0`. If a packer
    silently drops the shared evidence and tests the truncated cores
    `K₁' = {0}`, `K₂' = {1}`, the truncated family LOOKS pairwise
    cause-disjoint and both truncated cause sets are empty — yet the full
    family is NOT cause-disjoint, and cause `0` sits in both full cause sets.
    Cause-disjointness computed on anything less than the full dependency
    evidence sets is unsound. -/
theorem counterexample_truncated_cores_fake_disjointness :
    let CM : CauseModel (Fin 1) (Fin 3) :=
      { causes := {0}, affects := fun _ => {2} }
    let K₁ : Finset (Fin 3) := {0, 2}
    let K₂ : Finset (Fin 3) := {1, 2}
    let K₁' : Finset (Fin 3) := {0}
    let K₂' : Finset (Fin 3) := {1}
    PairwiseCoreCauseDisjoint CM {K₁', K₂'} ∧
    ¬ PairwiseCoreCauseDisjoint CM {K₁, K₂} ∧
    (0 : Fin 1) ∈ evidenceCauses CM K₁ ∧
    (0 : Fin 1) ∈ evidenceCauses CM K₂ ∧
    evidenceCauses CM K₁' = ∅ ∧
    evidenceCauses CM K₂' = ∅ := by
  refine ⟨by decide, by decide, by decide, by decide, by decide, by decide⟩

end CauseSets

section Connection

variable {Ω U C ι : Type*} [DecidableEq U] [DecidableEq C] [DecidableEq ι]

/-- The compound certificate assembled from a family of path cores. -/
def pathCoreCert (expectedCtx : QueryContext U) (k : Nat)
    (Cores : Finset (Finset ι)) : CompoundFTCert U ι :=
  ⟨expectedCtx, k, Cores⟩

/-- (d) **Sound connection: path cores → compound certificate acceptance**.
    Let `Cores` be a family of FULL dependency evidence sets of propagation
    paths (each including its origin public observation). If there are at
    least `k + 1` cores, the FULL cause sets of any two distinct cores are
    disjoint, the checker refutes the unit by every core, and every evidence
    item of every core is admissible at the query context, then the assembled
    certificate is accepted by `verifyCompoundFTCert`.
    Note what the hypotheses are: the refutation hypothesis is about the
    checker's `coreRefutesUnit` (whose soundness is the contract's, not
    proved here), and the disjointness hypothesis is about the FULL cause
    sets — by `pairwiseCoreCauseDisjoint_iff_evidenceCauses` the two
    formulations coincide, and by the truncation counterexample, using
    truncated sets would invalidate the conclusion. -/
theorem path_cores_connection_accepted
    (CC : CompoundCheckerContract Ω U ι) (CM : CauseModel C ι)
    (E : List (VerifiableEvidenceMeta ι))
    (expectedCtx : QueryContext U) (k : Nat)
    (Cores : Finset (Finset ι))
    (hcard : k + 1 ≤ Cores.card)
    (hdisj : ∀ K₁ ∈ Cores, ∀ K₂ ∈ Cores, K₁ ≠ K₂ →
      Disjoint (evidenceCauses CM K₁) (evidenceCauses CM K₂))
    (hrefute : ∀ K ∈ Cores, CC.coreRefutesUnit K expectedCtx.unit = true)
    (hadm : ∀ K ∈ Cores, ∀ e ∈ K,
      isAdmissibleIn E expectedCtx.cutoffTime expectedCtx.targetKind e = true) :
    verifyCompoundFTCert CC CM E expectedCtx k
      (pathCoreCert expectedCtx k Cores) = true := by
  have hdisj' : PairwiseCoreCauseDisjoint CM Cores :=
    (pairwiseCoreCauseDisjoint_iff_evidenceCauses CM Cores).mpr hdisj
  unfold verifyCompoundFTCert pathCoreCert
  dsimp only
  have hcond : ((expectedCtx == expectedCtx) && decide (k ≤ k)) = true := by
    rw [Bool.and_eq_true]
    exact ⟨ReflBEq.rfl, by simp⟩
  rw [if_pos hcond]
  simp only [Bool.and_eq_true, decide_eq_true_eq, pairwiseCoreCauseDisjointB]
  exact ⟨⟨hcard, hdisj'⟩, fun K hK => ⟨hrefute K hK, hadm K hK⟩⟩

/-- (d) **Sound connection: path cores → Phase 3 compound guarantee**.
    Under the hypotheses of `path_cores_connection_accepted`, the unit is
    excluded from `C_k^{cause}` with zero false exclusions under up to `k`
    common-cause faults — conditional on the `CompoundCheckerContract`'s
    soundness field `coreRefutesUnit_sound` (via `verifyCompoundFTCert_sound`),
    on the cause model `CM` not under-counting the real common causes, and on
    `Cores` being the paths' FULL dependency evidence sets. This theorem is
    the formal content of the claim "network propagation paths inherit the
    compound fault tolerance of Phase 3"; the steps from a geometric
    `WeftChain` to its dependency evidence set, and from a concrete checker
    to the contract, remain outside Lean (see the module header). -/
theorem path_cores_connection_sound
    (CC : CompoundCheckerContract Ω U ι) (CM : CauseModel C ι)
    (E : List (VerifiableEvidenceMeta ι))
    (expectedCtx : QueryContext U) (k : Nat)
    (Cores : Finset (Finset ι))
    (hcard : k + 1 ≤ Cores.card)
    (hdisj : ∀ K₁ ∈ Cores, ∀ K₂ ∈ Cores, K₁ ≠ K₂ →
      Disjoint (evidenceCauses CM K₁) (evidenceCauses CM K₂))
    (hrefute : ∀ K ∈ Cores, CC.coreRefutesUnit K expectedCtx.unit = true)
    (hadm : ∀ K ∈ Cores, ∀ e ∈ K,
      isAdmissibleIn E expectedCtx.cutoffTime expectedCtx.targetKind e = true) :
    expectedCtx.unit ∉
      idealCompoundFTOuter CC CM E expectedCtx.cutoffTime expectedCtx.targetKind k :=
  verifyCompoundFTCert_sound CC CM E expectedCtx k _
    (path_cores_connection_accepted CC CM E expectedCtx k Cores
      hcard hdisj hrefute hadm)

end Connection

section StrengthenedWitnesses

/-- [New Counterexample / Witness] **Person–Device Separation Breaks Chain
    Propagation (strengthened, with an actual `WeftChain`)**:
    The Phase 4 B witness `counterexample_device_separation_breaks_chain`
    states only the arithmetic fact `¬ (dist 5 0 ≤ 0)`. Here the same point is
    made with the chain machinery itself: entity `1` (the device) is chained
    to a terminal observation at `0` with radius `0`, and the chain IS
    realized by a valid world in which entity `0` (the person) is at `5`.
    The chain's conclusion constrains entity `1` only; applying it to
    entity `0` would falsely exclude the person's true location `5`. -/
theorem counterexample_device_separation_breaks_chain_strengthened :
    ∃ (h : Fin 2 → Time → Nat) (vmax : Fin 2 → Nat),
      ValidWorld lineMetric vmax h ∧
      (∃ ch : WeftChain lineMetric vmax 1 0 0 (0 : Nat) 0,
        ChainRealized lineMetric vmax h ch) ∧
      h 0 0 = 5 ∧
      ¬ (lineMetric.dist (h 0 0) 0 ≤ 0) := by
  refine ⟨fun e _ => if e = 0 then 5 else 0, fun _ => 1, ?_, ?_, rfl, ?_⟩
  · intro e t
    simp [DiscreteMetric.dist_self]
  · exact ⟨.terminal 1 0 0 0 0 0 0, 0, le_rfl, le_rfl, by simp [lineMetric]⟩
  · simp [lineMetric]

/-- [New Counterexample / Witness] **Bridge-Weft Multi-Entity Reduction Jump
    (strengthened, with actual `WeftChain`s)**:
    The Phase 4 C witness `witness_bridge_weft_multi_entity_jump` computes
    only the cardinalities of two balls. Here the balls are exhibited as the
    radii of actual chains: entity `1` is chained to a terminal observation
    of entity `2`'s cluster at center `0` (radius `0` at `t = 0`, so its
    candidate ball has `1` unit), and entity `0` is chained through the
    encounter with entity `1` at `t = 1` (accumulated radius `1`, so its
    candidate ball has `2` units). The excluded-unit counts of the two
    balls therefore sum to `(7 - 1) + (7 - 2) = 11`, and both chains are
    realized by a valid world. NOTE: this is a statement about the two
    balls in this single world; it does NOT by itself formalize a
    before/after comparison against a network without the bridge weft,
    so it should not be read as a proof of the marginal effect of adding
    one weft. -/
theorem witness_bridge_weft_multi_entity_jump_strengthened :
    ∃ (h : Fin 7 → Time → Fin 7) (vmax : Fin 7 → Nat),
      ValidWorld fin7LineMetric vmax h ∧
      (∃ chB : WeftChain fin7LineMetric vmax 1 0 0 (0 : Fin 7) 0,
        ChainRealized fin7LineMetric vmax h chB) ∧
      (∃ chA : WeftChain fin7LineMetric vmax 0 1 1 (0 : Fin 7) 1,
        ChainRealized fin7LineMetric vmax h chA) ∧
      (Finset.univ.filter (fun x => fin7LineMetric.dist x 0 ≤ 0)).card = 1 ∧
      (Finset.univ.filter (fun x => fin7LineMetric.dist x 0 ≤ 1)).card = 2 ∧
      (7 - 1) + (7 - 2) = 11 := by
  refine ⟨fun _ _ => 0, fun _ => 1, ?_, ?_, ?_, by decide, by decide, rfl⟩
  · intro e t
    simp [DiscreteMetric.dist_self]
  · exact ⟨.terminal 1 0 0 0 0 0 0, 0, le_rfl, le_rfl, by simp [fin7LineMetric]⟩
  · refine ⟨.cons ⟨0, 1, 1, 1, 0⟩ 1 1 0 1 (.terminal 1 1 1 0 0 0 0), ?_⟩
    show SatisfiesHop fin7LineMetric (fun _ _ => (0 : Fin 7)) ⟨0, 1, 1, 1, 0⟩ ∧
      ChainRealized fin7LineMetric (fun _ => 1) (fun _ _ => (0 : Fin 7))
        (.terminal 1 1 1 0 0 0 0)
    refine ⟨?_, ?_⟩
    · exact ⟨1, le_rfl, le_rfl, by simp [fin7LineMetric]⟩
    · exact ⟨0, le_rfl, le_rfl, by simp [fin7LineMetric]⟩

end StrengthenedWitnesses

end FootprintWeftMath.Phase4.PathCoreConnection
