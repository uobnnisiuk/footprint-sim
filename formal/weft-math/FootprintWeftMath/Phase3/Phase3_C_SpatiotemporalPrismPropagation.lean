import Mathlib.Data.Set.Basic
import FootprintWeftMath.Basic

/-!
# Phase 3 / Research C: Bidirectional Space-Time Prisms & Multi-Warp Encounter Propagation

Formalizes Research C:
1. **Bidirectional Space-Time Prism (`bidirectional_prism_sound`)**:
   On any discrete metric space `(Loc, dist)` with speed bound `vmax`, any valid trajectory
   satisfying observations at `t₁ ≤ t ≤ t₂` must lie in the intersection of the forward cone
   from `t₁` and the backward cone from `t₂`.
2. **Multi-Warp Transitive Encounter Propagation (`transitive_encounter_chain_sound`)**:
   Even when Target Person `A` has **ZERO direct observations**, if `A` encounters `B` at `t₁`,
   `B` encounters `C` at `t₂`, and `C` is publicly observed at `x_C` at `t₃`, then `A`'s
   position at `t₁` is bounded by `dist (hA t₁) x_C ≤ vmax * (|t₂ - t₁| + |t₃ - t₂|)`!
3. **Strict Multi-Warp Reduction Witness (`witness_multi_warp_excludes_without_direct_target_obs`)**:
   Explicit witness where single-person reachability leaves ALL locations possible for `A`,
   yet the `A ↔ B ↔ C` encounter chain safely excludes unreachable locations.
4. **Honest Model-Boundary Counterexample (`counterexample_speed_bound_violation_excludes_truth`)**:
   If the real target exceeds `vmax` (e.g. takes a vehicle under a walking-speed model),
   the space-time prism falsely excludes `u*`.

## Epistemic Classification
- **Known Theorem Application**: Hägerstrand (1970) space-time prisms / triangle-inequality
  reachability cones.
- **Footprint Extension**: Multi-entity transitive warp propagation (`A ↔ B ↔ C`) over
  separate entity trajectories (`hA, hB, hC`) with zero direct observation on `A`.
- **New Proposition / Theorem**:
  1. `validTrajectory_dist_bound`: Multi-step speed-bound induction (`dist (h t₁) (h t₂) ≤ vmax * |t₂ - t₁|`).
  2. `bidirectional_prism_sound`: Forward-backward prism intersection soundness.
  3. `transitive_encounter_chain_sound`: Multi-warp transitive reachability bound.
- **New Counterexample / Witness**:
  1. `witness_multi_warp_excludes_without_direct_target_obs`
  2. `counterexample_speed_bound_violation_excludes_truth`
-/

namespace FootprintWeftMath.Phase3.SpatiotemporalPrism

open FootprintWeftMath

/-- Abstract discrete metric space for confirmation locations / regions. -/
structure DiscreteMetric (Loc : Type*) where
  dist : Loc → Loc → Nat
  dist_self : ∀ x, dist x x = 0
  dist_symm : ∀ x y, dist x y = dist y x
  dist_triangle : ∀ x y z, dist x z ≤ dist x y + dist y z

/-- A trajectory `h : Time → Loc` respects maximum speed `vmax` per tick. -/
def ValidTrajectory {Loc : Type*} (M : DiscreteMetric Loc) (vmax : Nat) (h : Time → Loc) : Prop :=
  ∀ t : Time, M.dist (h t) (h (t + 1)) ≤ vmax

/-- [Known Theorem Application] Forward multi-step speed bound:
    `dist (h t) (h (t + d)) ≤ vmax * d`. -/
theorem validTrajectory_dist_add {Loc : Type*} (M : DiscreteMetric Loc) {vmax : Nat}
    {h : Time → Loc} (hval : ValidTrajectory M vmax h) (t : Time) :
    ∀ d : Nat, M.dist (h t) (h (t + d)) ≤ vmax * d
  | 0 => by simp [M.dist_self]
  | d + 1 => by
      have ih := validTrajectory_dist_add M hval t d
      have hstep := hval (t + d)
      have htri := M.dist_triangle (h t) (h (t + d)) (h (t + d + 1))
      have heq : t + (d + 1) = t + d + 1 := Nat.add_assoc t d 1 |>.symm
      rw [heq]
      calc M.dist (h t) (h (t + d + 1))
          ≤ M.dist (h t) (h (t + d)) + M.dist (h (t + d)) (h (t + d + 1)) := htri
        _ ≤ vmax * d + vmax := Nat.add_le_add ih hstep
        _ = vmax * (d + 1) := by rw [Nat.mul_succ]

/-- [Known Theorem Application] Symmetric multi-step speed bound for any `t₁, t₂ : Time`:
    `dist (h t₁) (h t₂) ≤ vmax * (t₂ - t₁ + (t₁ - t₂))` (i.e. `vmax * |t₂ - t₁|`). -/
def timeDiff (t₁ t₂ : Time) : Nat := (t₂ - t₁) + (t₁ - t₂)

theorem validTrajectory_dist_bound {Loc : Type*} (M : DiscreteMetric Loc) {vmax : Nat}
    {h : Time → Loc} (hval : ValidTrajectory M vmax h) (t₁ t₂ : Time) :
    M.dist (h t₁) (h t₂) ≤ vmax * timeDiff t₁ t₂ := by
  by_cases hle : t₁ ≤ t₂
  · have htd : timeDiff t₁ t₂ = t₂ - t₁ := by dsimp [timeDiff, Time] at *; omega
    rw [htd]
    have heq : t₁ + (t₂ - t₁) = t₂ := by dsimp [Time] at *; omega
    have hb := validTrajectory_dist_add M hval t₁ (t₂ - t₁)
    simpa [heq] using hb
  · have htd : timeDiff t₁ t₂ = t₁ - t₂ := by dsimp [timeDiff, Time] at *; omega
    rw [htd, M.dist_symm]
    have heq : t₂ + (t₁ - t₂) = t₁ := by dsimp [Time] at *; omega
    have hb := validTrajectory_dist_add M hval t₂ (t₁ - t₂)
    simpa [heq] using hb

/-- [Known Theorem Application] **Bidirectional Space-Time Prism Soundness**:
    For any `t₁ ≤ t ≤ t₂`, a valid trajectory observed at `x₁` at `t₁` and `x₂` at `t₂`
    must lie in the intersection of the forward cone from `(x₁, t₁)` and the backward cone
    from `(x₂, t₂)`. -/
theorem bidirectional_prism_sound {Loc : Type*} (M : DiscreteMetric Loc) {vmax : Nat}
    {h : Time → Loc} (hval : ValidTrajectory M vmax h)
    {t₁ t t₂ : Time} {x₁ x₂ : Loc}
    (h1 : h t₁ = x₁) (h2 : h t₂ = x₂) :
    M.dist x₁ (h t) ≤ vmax * timeDiff t₁ t ∧
    M.dist (h t) x₂ ≤ vmax * timeDiff t t₂ := by
  rw [← h1, ← h2]
  exact ⟨validTrajectory_dist_bound M hval t₁ t, validTrajectory_dist_bound M hval t t₂⟩

/-- [New Proposition] **Multi-Warp Transitive Encounter Propagation Soundness**:
    Suppose three entities `A, B, C` follow valid trajectories with speed bound `vmax`,
    and:
    - `A` encounters `B` at time `t₁` (`hA t₁ = hB t₁`),
    - `B` encounters `C` at time `t₂` (`hB t₂ = hC t₂`),
    - `C` is publicly observed at location `xC` at time `t₃` (`hC t₃ = xC`).
    Then EVEN WITH ZERO DIRECT OBSERVATIONS OF `A`, `A`'s location at ANY query time `t`
    is bounded by:
    `dist (hA t) xC ≤ vmax * (timeDiff t t₁ + timeDiff t₁ t₂ + timeDiff t₂ t₃)`. -/
theorem transitive_encounter_chain_sound {Loc : Type*} (M : DiscreteMetric Loc) {vmax : Nat}
    {hA hB hC : Time → Loc}
    (vA : ValidTrajectory M vmax hA)
    (vB : ValidTrajectory M vmax hB)
    (vC : ValidTrajectory M vmax hC)
    {t t₁ t₂ t₃ : Time} {xC : Loc}
    (encAB : hA t₁ = hB t₁)
    (encBC : hB t₂ = hC t₂)
    (obsC : hC t₃ = xC) :
    M.dist (hA t) xC ≤ vmax * (timeDiff t t₁ + timeDiff t₁ t₂ + timeDiff t₂ t₃) := by
  have dA : M.dist (hA t) (hA t₁) ≤ vmax * timeDiff t t₁ := validTrajectory_dist_bound M vA t t₁
  have dB : M.dist (hB t₁) (hB t₂) ≤ vmax * timeDiff t₁ t₂ := validTrajectory_dist_bound M vB t₁ t₂
  have dC : M.dist (hC t₂) (hC t₃) ≤ vmax * timeDiff t₂ t₃ := validTrajectory_dist_bound M vC t₂ t₃
  rw [encAB] at dA
  rw [encBC] at dB
  rw [obsC] at dC
  have tri1 := M.dist_triangle (hA t) (hB t₁) (hC t₂)
  have tri2 := M.dist_triangle (hA t) (hC t₂) xC
  calc M.dist (hA t) xC
      ≤ M.dist (hA t) (hC t₂) + M.dist (hC t₂) xC := tri2
    _ ≤ (M.dist (hA t) (hB t₁) + M.dist (hB t₁) (hC t₂)) + M.dist (hC t₂) xC :=
        Nat.add_le_add_right tri1 _
    _ ≤ (vmax * timeDiff t t₁ + vmax * timeDiff t₁ t₂) + vmax * timeDiff t₂ t₃ :=
        Nat.add_le_add (Nat.add_le_add dA dB) dC
    _ = vmax * (timeDiff t t₁ + timeDiff t₁ t₂ + timeDiff t₂ t₃) := by
        rw [Nat.mul_add, Nat.mul_add]

/-- 1D line metric on `Nat`: `dist x y = |x - y| = (x - y) + (y - x)`. -/
def lineMetric : DiscreteMetric Nat where
  dist x y := (x - y) + (y - x)
  dist_self x := by omega
  dist_symm x y := by omega
  dist_triangle x y z := by omega

/-- [New Counterexample / Witness] **Multi-Warp Propagation Excludes Unreachable Unit Without
    Any Direct Target Observation**:
    On the 1D line `Nat` with `vmax = 1`:
    - `A` encounters `B` at `t₁ = 1`, `B` encounters `C` at `t₂ = 2`, `C` is observed at `0` at `t₃ = 3`.
    - For query time `t = 1`, `A` has ZERO direct observations, yet `transitive_encounter_chain_sound`
      proves `lineMetric.dist (hA 1) 0 ≤ 2`, safely excluding location `5`! -/
theorem witness_multi_warp_excludes_without_direct_target_obs :
    ∀ (hA hB hC : Time → Nat),
      ValidTrajectory lineMetric 1 hA →
      ValidTrajectory lineMetric 1 hB →
      ValidTrajectory lineMetric 1 hC →
      hA 1 = hB 1 →
      hB 2 = hC 2 →
      hC 3 = 0 →
      hA 1 ≠ 5 := by
  intro hA hB hC vA vB vC encAB encBC obsC h5
  have hb := transitive_encounter_chain_sound lineMetric vA vB vC (t := 1) encAB encBC obsC
  rw [h5] at hb
  simp [lineMetric, timeDiff] at hb

/-- [New Counterexample / Witness] **Speed-Bound Violation Falsely Excludes Truth**:
    If the real trajectory moves from `0` at `t = 0` to `3` at `t = 1` (e.g., via vehicle),
    a walking-speed prism (`vmax = 1`) asserts `dist 0 (h 1) ≤ 1` and falsely excludes `u* = 3`. -/
theorem counterexample_speed_bound_violation_excludes_truth :
    ∃ (hStar : Time → Nat),
      hStar 0 = 0 ∧ hStar 1 = 3 ∧
      ¬ (lineMetric.dist 0 (hStar 1) ≤ 1 * timeDiff 0 1) := by
  refine ⟨fun t => if t = 0 then 0 else 3, rfl, rfl, ?_⟩
  simp [lineMetric, timeDiff]

end FootprintWeftMath.Phase3.SpatiotemporalPrism
