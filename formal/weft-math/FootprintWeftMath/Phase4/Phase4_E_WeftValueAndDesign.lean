import Mathlib.Data.Set.Basic
import Mathlib.Data.Finset.Basic
import Mathlib.Data.Finset.Card
import Mathlib.Data.Fintype.Fin
import FootprintWeftMath.Basic
import FootprintWeftMath.Phase4.Phase4_B_GeneralPropagationLimits

/-!
# Phase 4 / Research E: Weft Information Value vs Graph Centrality & Superadditive Weft Pairs

Formalizes why Footprint's weft information value cannot be reduced to standard static graph
centrality metrics (degree, betweenness, or raw edge count):
1. **High-Centrality / Redundant Edge Has Zero Marginal Value vs Peripheral Bridge (`witness_centrality_fails_to_explain_weft_value`)**:
   Constructive witness showing a redundant internal edge inside an already-observed cluster
   contributes `0` marginal candidate reduction, while a single peripheral bridge weft linking
   an unobserved entity to an observed boundary contributes `5` units of reduction.
2. **Superadditive Complementary Weft Pair (`witness_superadditive_weft_pair_intersection`)**:
   - The witness uses the Phase 3/4 fiber-splitting (projection) mechanism on
     `Fin 3 -> Fin 2`: two evidence sets `sat1 = {0, 2}` and `sat2 = {0, 1}` each
     project onto the full unit set (elimination `0` individually), while their
     intersection `sat1 n sat2 = {0}` projects onto a single unit, eliminating
     `1` unit jointly: `elim12 = 1 > 0 + 0 = elim1 + elim2` (strict
     superadditivity of unit elimination).

## Epistemic Classification
- **New Counterexample / Witness**:
  1. `witness_centrality_fails_to_explain_weft_value`
  2. `witness_superadditive_weft_pair_intersection`
-/

namespace FootprintWeftMath.Phase4.WeftValue

open FootprintWeftMath
open FootprintWeftMath.Phase4.GeneralPropagation

/-- [New Counterexample / Witness] **Redundant Central Edge (0 Value) vs Peripheral Bridge (5 Value)**:
    On `Fin 7`:
    - Existing constraint already restricts observed cluster to `B(0, 1) = {0, 1}`.
      Adding a redundant high-centrality internal edge yielding `B(0, 2) = {0, 1, 2}` gives
      marginal reduction `|B(0,1)| - |B(0,1) ∩ B(0,2)| = 2 - 2 = 0`.
    - Adding a peripheral bridge weft to an unobserved entity (`univ`, size 7) yielding
      `B(0, 1) = {0, 1}` gives marginal reduction `7 - 2 = 5 > 0`. -/
theorem witness_centrality_fails_to_explain_weft_value :
    let B_obs : Finset (Fin 7) := Finset.univ.filter (fun x => fin7LineMetric.dist x 0 ≤ 1)
    let B_red : Finset (Fin 7) := Finset.univ.filter (fun x => fin7LineMetric.dist x 0 ≤ 2)
    let B_unobs : Finset (Fin 7) := Finset.univ
    (B_obs.card - (B_obs ∩ B_red).card = 0) ∧
    (B_unobs.card - (B_unobs ∩ B_obs).card = 5) := by
  decide

/-- [New Counterexample / Witness] **Superadditive Weft Pair Beyond Individual Marginal Value**:
    Consider 3 world histories `Fin 3` (`0, 1, 2`) projecting to 2 confirmation units `Fin 2`:
    `proj(0) = 0`, `proj(1) = 1`, `proj(2) = 1` (unit `1` has 2 possible trajectories: route 1 and route 2).
    - Weft `w₁` blocks route 1 (`sat₁ = {0, 2}`): alone eliminates `0` units (unit `1` still has route 2).
    - Weft `w₂` blocks route 2 (`sat₂ = {0, 1}`): alone eliminates `0` units (unit `1` still has route 1).
    - Together `{w₁, w₂}` eliminate `1` unit (`1 > 0 + 0` strict superadditivity)! -/
theorem witness_superadditive_weft_pair_intersection :
    let projU : Fin 3 → Fin 2 := fun h => if h = 0 then 0 else 1
    let sat1 : Finset (Fin 3) := {0, 2}
    let sat2 : Finset (Fin 3) := {0, 1}
    let allU : Finset (Fin 2) := Finset.univ
    let elim1 := allU.card - (sat1.image projU).card
    let elim2 := allU.card - (sat2.image projU).card
    let elim12 := allU.card - ((sat1 ∩ sat2).image projU).card
    elim1 = 0 ∧ elim2 = 0 ∧ elim12 = 1 ∧ elim1 + elim2 < elim12 := by
  decide

end FootprintWeftMath.Phase4.WeftValue
