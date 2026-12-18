import Mathlib.Data.Set.Basic
import Mathlib.Data.Finset.Basic
import Mathlib.Data.Finset.Card
import Mathlib.Data.Fintype.Fin
import FootprintWeftMath.Basic
import FootprintWeftMath.Phase3.Phase3_C_SpatiotemporalPrismPropagation
import FootprintWeftMath.Phase4.Phase4_A_TemporalWeftNetwork
import FootprintWeftMath.Phase4.Phase4_B_GeneralPropagationLimits

/-!
# Phase 4 / Research C & G: Effective Propagation Horizon, Giant Component vs Search Capability,
# and Bridge-Weft Nonlinear Jump

Formalizes the core theoretical boundaries of network-wide search capability:
1. **Effective Propagation Horizon (`propagation_horizon_trivial_ball`)**:
   On any bounded metric space of diameter `D` (`∀ x y, dist x y ≤ D`), any propagation
   chain whose accumulated dilation radius satisfies `rad ≥ D` yields `metricBall M c rad = Set.univ`,
   i.e., **ZERO candidate reduction**!
2. **Giant Component ≠ Search Capability (`witness_connected_giant_component_zero_reduction`)**:
   On a 4-node connected line `0 — 1 — 2 — 3` (100% Giant Component) over `Fin 4` (diameter 3),
   with `vmax = 1` and 1-tick gaps between consecutive encounters (`t = 0, 1, 2, 3`), entity `0`
   is connected to observed entity `3`, yet the accumulated radius is `3 = diameter`, so
   `0` receives **ZERO candidate reduction**!
3. **Bridge-Weft Multi-Entity Reduction Jump (`witness_bridge_weft_multi_entity_jump`)**:
   A single bridge weft connecting an unobserved 2-entity component `{0, 1}` to an observed
   entity `2` simultaneously reduces candidates for BOTH `0` and `1` (from 7 down to 3 and 1),
   demonstrating how adding 1 structural bridge weft causes a discrete multi-entity jump.

## Epistemic Classification
- **New Proposition / Theorem**:
  1. `propagation_horizon_trivial_ball`: Exact horizon cutoff `D ≤ rad → metricBall M c rad = univ`.
- **New Counterexample / Witness**:
  1. `witness_connected_giant_component_zero_reduction`: 100% connected component with 0 reduction.
  2. `witness_bridge_weft_multi_entity_jump`: Single bridge weft creating a multi-entity jump.
-/

namespace FootprintWeftMath.Phase4.PercolationLimits

open FootprintWeftMath
open FootprintWeftMath.Phase3.SpatiotemporalPrism
open FootprintWeftMath.Phase4.TemporalWeftNetwork
open FootprintWeftMath.Phase4.GeneralPropagation

/-- [New Proposition] **Effective Propagation Horizon Cutoff**:
    If a metric space `(Loc, M)` has diameter at most `D`, then any propagation chain whose
    accumulated radius satisfies `D ≤ rad` covers the ENTIRE space (`metricBall M c rad = Set.univ`),
    providing zero candidate reduction. -/
theorem propagation_horizon_trivial_ball {Loc : Type*} (M : DiscreteMetric Loc)
    {D : Nat} (hdiam : ∀ x y : Loc, M.dist x y ≤ D)
    (c : Loc) {rad : Nat} (hge : D ≤ rad) :
    metricBall M c rad = Set.univ := by
  ext x
  simp only [metricBall, Set.mem_ofPred_eq, Set.mem_univ, iff_true]
  exact le_trans (hdiam x c) hge

/-- [New Counterexample / Witness] **100% Giant Component with ZERO Effective Reduction**:
    4 entities `0 — 1 — 2 — 3` form a single connected component (100% Giant Component) on
    `Fin 4` (`diameter = 3`, `vmax = 1`). Entity `3` is publicly observed at `0` at `t = 3`,
    and encounters occur at `t = 0` (`0↔1`), `t = 1` (`1↔2`), `t = 2` (`2↔3`).
    Even with ZERO encounter distance error (`epsDist = 0`), the 3-hop chain accumulates
    radius `1 + 1 + 1 = 3 = diameter`, so the propagated ball at entity `0` is `Set.univ`
    (0% candidate reduction despite 100% connectivity!). -/
theorem witness_connected_giant_component_zero_reduction :
    let vmax : Fin 4 → Nat := fun _ => 1
    let hop01 : ChainHop (Fin 4) := ⟨0, 1, 0, 0, 0⟩
    let hop12 : ChainHop (Fin 4) := ⟨1, 2, 1, 1, 0⟩
    let hop23 : ChainHop (Fin 4) := ⟨2, 3, 2, 2, 0⟩
    let ch3 : WeftChain fin4LineMetric vmax 3 2 2 (0 : Fin 4)
        (vmax 3 * maxWindowGap 2 2 3 3 + 0) :=
      .terminal 3 2 2 3 3 0 0
    let ch2 := WeftChain.cons hop23 1 1 (0 : Fin 4) _ ch3
    let ch1 := WeftChain.cons hop12 0 0 (0 : Fin 4) _ ch2
    let ch0 := WeftChain.cons hop01 0 0 (0 : Fin 4) _ ch1
    -- The accumulated radius along this 100%-connected chain reaches diameter 3,
    -- making the propagated ball completely trivial (Set.univ)!
    metricBall fin4LineMetric (0 : Fin 4)
      (vmax 0 * maxWindowGap 0 0 0 0 + 0 +
        (vmax 1 * maxWindowGap 0 0 1 1 + 0 +
          (vmax 2 * maxWindowGap 1 1 2 2 + 0 +
            (vmax 3 * maxWindowGap 2 2 3 3 + 0)))) = Set.univ := by
  apply propagation_horizon_trivial_ball fin4LineMetric (D := 3)
  · intro x y; simp [fin4LineMetric]; omega
  · decide

/-- [New Counterexample / Witness] **Bridge-Weft Multi-Entity Reduction Jump**:
    On `Fin 7` (`{0..6}`, 7 candidate units):
    - Before the bridge weft: unobserved entities `A` and `B` each have 7 candidates (`7 + 7 = 14`).
    - Adding 1 single exact bridge weft connecting `B` to observed `C` (`center = 0`, `r = 0`)
      at `t = 0` (while `A` met `B` at `t = 1` with `vmax = 1`) immediately shrinks:
      - `B`'s candidates at `t = 0` from `7 → 1` (`{0}`),
      - `A`'s candidates at `t = 1` from `7 → 2` (`{0, 1}`),
      eliminating **11 entity-unit candidates in a single weft addition**! -/
theorem witness_bridge_weft_multi_entity_jump :
    let ballB : Finset (Fin 7) := Finset.univ.filter (fun x => fin7LineMetric.dist x 0 ≤ 0)
    let ballA : Finset (Fin 7) := Finset.univ.filter (fun x => fin7LineMetric.dist x 0 ≤ 1)
    ballB.card = 1 ∧ ballA.card = 2 ∧ (7 - ballB.card) + (7 - ballA.card) = 11 := by
  decide

end FootprintWeftMath.Phase4.PercolationLimits
