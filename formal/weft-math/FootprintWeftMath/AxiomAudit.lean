import FootprintWeftMath.Basic
import FootprintWeftMath.PropositionI
import FootprintWeftMath.PropositionII
import FootprintWeftMath.PropositionIII

/-!
# Axiom Audit for All Formalized Propositions & Counterexamples

This module runs `#print axioms` on every theorem and counterexample across
Basic (6 helper theorems) and Propositions I, II, and III (37 theorems/counterexamples),
totalling 43 core declarations (aligned with merged PR #192), to mechanically verify:
- Zero `sorryAx`
- Zero custom axioms
- Only Lean's standard foundational axioms (`propext`, `Classical.choice`, `Quot.sound`)
  or zero axioms (purely constructive/decidable proofs).
-/

-- Core Basic Helper Theorems (6 declarations, aligned with merged PR #192)
#print axioms FootprintWeftMath.proj_mono
#print axioms FootprintWeftMath.mem_proj
#print axioms FootprintWeftMath.proj_empty
#print axioms FootprintWeftMath.PublicModel.mem_personUnits_of_twoStageCoversTruth
#print axioms FootprintWeftMath.consistentHistoriesJoint_nil
#print axioms FootprintWeftMath.consistentHistoriesJoint_cons

-- Priority 1: Proposition II-1 (General Theorems)
#print axioms FootprintWeftMath.PropositionII.propII_1_history_eq
#print axioms FootprintWeftMath.PropositionII.propII_1_history_inclusion
#print axioms FootprintWeftMath.PropositionII.propII_1_unit_projection_inclusion
#print axioms FootprintWeftMath.PropositionII.propII_1_nonvacuous_history
#print axioms FootprintWeftMath.PropositionII.propII_1_conditional_truth_inclusion
#print axioms FootprintWeftMath.PropositionII.propII_1_two_stage_truth_inclusion
#print axioms FootprintWeftMath.PropositionII.propII_1_conservative_approx_truth_inclusion
#print axioms FootprintWeftMath.PropositionII.propII_1_empty_history_gives_empty_outer

-- Priority 1: Proposition II-1 (Counterexamples)
#print axioms FootprintWeftMath.PropositionII.counterexample_false_evidence_excludes_truth
#print axioms FootprintWeftMath.PropositionII.counterexample_model_expansion_breaks_monotonicity
#print axioms FootprintWeftMath.PropositionII.counterexample_conservative_approx_not_shrinking
#print axioms FootprintWeftMath.PropositionII.counterexample_unsafe_approx_excludes_truth
#print axioms FootprintWeftMath.PropositionII.counterexample_partial_mapping_empty_known_not_zero_search
#print axioms FootprintWeftMath.PropositionII.counterexample_history_and_region_shrink_unit_unchanged

-- Priority 2: Proposition I-1 (General Theorems)
#print axioms FootprintWeftMath.PropositionI.propI_1_deterministic_single_unit_impossible
#print axioms FootprintWeftMath.PropositionI.propI_1_safe_outer_must_contain_both
#print axioms FootprintWeftMath.PropositionI.propI_1_safe_outer_finset_card_ge_two
#print axioms FootprintWeftMath.PropositionI.propI_1_ideal_outer_contains_both
#print axioms FootprintWeftMath.PropositionI.propI_1_future_receipt_inadmissible
#print axioms FootprintWeftMath.PropositionI.propI_1_private_inadmissible

-- Priority 2: Proposition I-1 (Witnesses & Contrasts)
#print axioms FootprintWeftMath.PropositionI.witness_person_device_separation
#print axioms FootprintWeftMath.PropositionI.contrast_public_received_person_obs_breaks_premise
#print axioms FootprintWeftMath.PropositionI.contrast_future_or_private_inadmissible
#print axioms FootprintWeftMath.PropositionI.contrast_distinct_histories_same_unit_identifiable
#print axioms FootprintWeftMath.PropositionI.contrast_set_valued_single_history_ambiguity

-- Priority 3: Proposition III (General Theorems)
#print axioms FootprintWeftMath.PropositionIII.propIII_projection_inter_subset
#print axioms FootprintWeftMath.PropositionIII.propIII_idempotent_history
#print axioms FootprintWeftMath.PropositionIII.propIII_idempotent_units
#print axioms FootprintWeftMath.PropositionIII.propIII_joint_subset_alternative
#print axioms FootprintWeftMath.PropositionIII.propIII_unknown_branch_alternative_nonrestricting

-- Priority 3: Proposition III (Witnesses & Counterexamples)
#print axioms FootprintWeftMath.PropositionIII.witness_complementarity_4hist_2unit
#print axioms FootprintWeftMath.PropositionIII.witness_projection_order_strict_subset
#print axioms FootprintWeftMath.PropositionIII.counterexample_value_not_submodular
#print axioms FootprintWeftMath.PropositionIII.counterexample_value_not_supermodular
#print axioms FootprintWeftMath.PropositionIII.counterexample_alternative_role_no_reduction
#print axioms FootprintWeftMath.PropositionIII.counterexample_alternative_unknown_branch_unsafe_drop
#print axioms FootprintWeftMath.PropositionIII.witness_same_source_distinct_joint_valid
