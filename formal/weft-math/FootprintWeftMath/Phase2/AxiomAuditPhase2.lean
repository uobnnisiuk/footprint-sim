import FootprintWeftMath.Phase2.Phase2_01_CompactProofCarrying
import FootprintWeftMath.Phase2.Phase2_02_CommonCauseFaultModels
import FootprintWeftMath.Phase2.Phase2_03_FaultTolerantProofCarrying
import FootprintWeftMath.Phase2.Phase2_04_SoundAbstractAcceleration

/-!
# Axiom Audit for Phase 2 Research Formalizations (Proof-Carrying + Fault-Tolerant + Sound Acceleration)

Runs `#print axioms` on every general theorem, witness, and counterexample in
`FootprintWeftMath.Phase2.*` to mechanically verify zero `sorryAx` and zero custom axioms.
-/

-- Phase 2 / Research 1: Compact Proof-Carrying Exclusion
#print axioms FootprintWeftMath.Phase2.CompactPCE.isAdmissibleIn_true_iff
#print axioms FootprintWeftMath.Phase2.CompactPCE.verifyCompactCert_sound
#print axioms FootprintWeftMath.Phase2.CompactPCE.compact_failsafe_retention
#print axioms FootprintWeftMath.Phase2.CompactPCE.compactCert_reusable_under_addition
#print axioms FootprintWeftMath.Phase2.CompactPCE.counterexample_retraction_invalidates_cert
#print axioms FootprintWeftMath.Phase2.CompactPCE.counterexample_device_or_future_cert_rejected

-- Phase 2 / Research 2: Generalized Common-Cause & Group Fault Models
#print axioms FootprintWeftMath.Phase2.CommonCauseFaults.disjoint_group_fault_iff_group_count_le
#print axioms FootprintWeftMath.Phase2.CommonCauseFaults.mem_violatedEvidence
#print axioms FootprintWeftMath.Phase2.CommonCauseFaults.cause_fault_iff_set_cover_causes
#print axioms FootprintWeftMath.Phase2.CommonCauseFaults.cause_fault_truth_inclusion
#print axioms FootprintWeftMath.Phase2.CommonCauseFaults.cause_fault_mono_k
#print axioms FootprintWeftMath.Phase2.CommonCauseFaults.cause_fault_mono_affects
#print axioms FootprintWeftMath.Phase2.CommonCauseFaults.counterexample_distinct_roots_same_cause_breaks_group_fault
#print axioms FootprintWeftMath.Phase2.CommonCauseFaults.counterexample_misspecified_dependency_excludes_truth
#print axioms FootprintWeftMath.Phase2.CommonCauseFaults.counterexample_unbounded_faults_trivializes_outer_set

-- Phase 2 / Research 3: Fault-Tolerant Proof-Carrying Exclusion
#print axioms FootprintWeftMath.Phase2.FaultTolerantPCE.pigeonhole_cause_disjoint_not_covered
#print axioms FootprintWeftMath.Phase2.FaultTolerantPCE.mem_admissibleIdFinset
#print axioms FootprintWeftMath.Phase2.FaultTolerantPCE.verifyFTCert_sound
#print axioms FootprintWeftMath.Phase2.FaultTolerantPCE.ft_proofCarrying_failsafe_retention
#print axioms FootprintWeftMath.Phase2.FaultTolerantPCE.ftCert_valid_under_budget_decrease
#print axioms FootprintWeftMath.Phase2.FaultTolerantPCE.counterexample_budget_increase_invalidates_cert
#print axioms FootprintWeftMath.Phase2.FaultTolerantPCE.counterexample_shared_cause_witness_rejected

-- Phase 2 / Research 4: Sound Abstract Acceleration & CEGAR
#print axioms FootprintWeftMath.Phase2.SoundAcceleration.nested_refinement_monotone_and_bounded_below
#print axioms FootprintWeftMath.Phase2.SoundAcceleration.counterexample_sound_without_nesting_not_monotone
#print axioms FootprintWeftMath.Phase2.SoundAcceleration.abstract_kFault_block_disjoint_of_witnesses
#print axioms FootprintWeftMath.Phase2.SoundAcceleration.abstract_kFault_pruning_sound
#print axioms FootprintWeftMath.Phase2.SoundAcceleration.counterexample_coarse_abstraction_blocks_ft_pruning
