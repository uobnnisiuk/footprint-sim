import FootprintWeftMath.Phase3.Phase3_A_GlobalConsistencySheaf
import FootprintWeftMath.Phase3.Phase3_B_HigherOrderComplementarity
import FootprintWeftMath.Phase3.Phase3_C_SpatiotemporalPrismPropagation
import FootprintWeftMath.Phase3.Phase3_D_GapDecompositionAndDiagnostics
import FootprintWeftMath.Phase3.Phase3_F_CompoundProofCarrying

/-!
# Axiom Audit for Phase 3 Research Formalizations (Inference Power, Information Value & Limits)

Runs `#print axioms` on every general theorem, witness, and counterexample in
`FootprintWeftMath.Phase3.*` to mechanically verify zero `sorryAx` and zero custom axioms.
-/

-- Research A: Global Consistency, Cellular Sheaves & MUCs
#print axioms FootprintWeftMath.Phase3.GlobalSheaf.globalUnitOuter_subset_localUnitOuter
#print axioms FootprintWeftMath.Phase3.GlobalSheaf.unsatCore_excludes_unit
#print axioms FootprintWeftMath.Phase3.GlobalSheaf.witness_global_cycle_excludes_locally_valid_unit
#print axioms FootprintWeftMath.Phase3.GlobalSheaf.counterexample_single_global_muc_unsafe_under_1fault

-- Research B: Higher-Order Complementarity & Fiber Multiplicity
#print axioms FootprintWeftMath.Phase3.HigherOrderComp.strict_order_m_requires_fiber_size_ge_m
#print axioms FootprintWeftMath.Phase3.HigherOrderComp.strict_order_m_fiber_card_ge_m
#print axioms FootprintWeftMath.Phase3.HigherOrderComp.witness_order3_strict_complementarity

-- Research C: Bidirectional Space-Time Prisms & Multi-Warp Propagation
#print axioms FootprintWeftMath.Phase3.SpatiotemporalPrism.validTrajectory_dist_add
#print axioms FootprintWeftMath.Phase3.SpatiotemporalPrism.validTrajectory_dist_bound
#print axioms FootprintWeftMath.Phase3.SpatiotemporalPrism.bidirectional_prism_sound
#print axioms FootprintWeftMath.Phase3.SpatiotemporalPrism.transitive_encounter_chain_sound
#print axioms FootprintWeftMath.Phase3.SpatiotemporalPrism.witness_multi_warp_excludes_without_direct_target_obs
#print axioms FootprintWeftMath.Phase3.SpatiotemporalPrism.counterexample_speed_bound_violation_excludes_truth

-- Research D & E: Gap Decomposition, Retention Diagnostics & Worst-Case VOI
#print axioms FootprintWeftMath.Phase3.GapDiagnostics.gap_inclusion_diamond
#print axioms FootprintWeftMath.Phase3.GapDiagnostics.no_sound_algo_reduces_information_limit
#print axioms FootprintWeftMath.Phase3.GapDiagnostics.witness_robust_and_ft_incomparable
#print axioms FootprintWeftMath.Phase3.GapDiagnostics.worstCaseUnitReduction_guaranteed
-- Independent-verification additions (2026-12-18): operator-level diamond edge & concrete incomparability
#print axioms FootprintWeftMath.Phase3.GapDiagnostics.causeFaultOuterUnits_zero_eq
#print axioms FootprintWeftMath.Phase3.GapDiagnostics.causeFaultOuterUnits_zero_subset_robust
#print axioms FootprintWeftMath.Phase3.GapDiagnostics.witnessModel₁_personUnits
#print axioms FootprintWeftMath.Phase3.GapDiagnostics.witnessModel₂_personUnits
#print axioms FootprintWeftMath.Phase3.GapDiagnostics.witness_robust_and_ft_incomparable_concrete

-- Research F: Compound Fault-Tolerant Proof-Carrying Exclusion
#print axioms FootprintWeftMath.Phase3.CompoundPCE.compound_pigeonhole_cores_sound
#print axioms FootprintWeftMath.Phase3.CompoundPCE.verifyCompoundFTCert_sound
#print axioms FootprintWeftMath.Phase3.CompoundPCE.compound_ft_failsafe_retention
#print axioms FootprintWeftMath.Phase3.CompoundPCE.witness_phase2_incomplete_and_phase3_compound_succeeds
