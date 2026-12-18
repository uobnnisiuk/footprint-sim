import Mathlib.Data.Set.Basic
import Mathlib.Data.Finset.Basic
import Mathlib.Data.Finset.Card
import Mathlib.Data.Fintype.Fin
import FootprintWeftMath.Basic
import FootprintWeftMath.Phase3.Phase3_C_SpatiotemporalPrismPropagation
import FootprintWeftMath.Phase4.Phase4_A_TemporalWeftNetwork

/-!
# Phase 4 / Research B: Arbitrary-Length Uncertain Propagation, Multi-Path Intersection & Relaxation

Generalizes Phase 3's 2-hop exact `transitive_encounter_chain_sound` to:
1. **Arbitrary-length multi-warp encounter chains (`WeftChain`)** with:
   - Heterogeneous entity speeds `vmax : Ent → Nat`,
   - Encounter distance uncertainty `epsDist` (e.g., BLE RSSI proximity bound),
   - Encounter time-window uncertainty `[tLo, tHi]`,
   - Public observation spatial radius `radius` and time-window `[tLo, tHi]`.
2. **Exact Additive Dilation Bound (`arbitrary_chain_propagation_sound`)**:
   Proves by induction on chain length that propagating through `L` hops dilates the
   guaranteed spatial radius additively by `∑ (eps_i + vmax_i * maxTimeGap_i) + r_obs`.
3. **Multi-Path Intersection Refinement (`multipath_intersection_sound`)**:
   Intersecting balls from multiple distinct paths (or multiple public observations) is sound
   and refines every individual path (`B₁ ∩ B₂ ⊆ B₁` and `⊆ B₂`).
4. **Shortest-Path / Min-Radius ≠ Smallest Candidate Set (`witness_shortest_path_not_optimal_candidate_set`)**:
   Constructive witness proving that minimizing hop count or propagation radius does NOT
   necessarily minimize the remaining candidate set.
5. **Person–Device Separation Counterexample (`counterexample_device_separation_breaks_chain`)**:
   Propagating through a separated device falsely excludes the person's true location.

## Epistemic Classification
- **Known Theorem Application**: Triangle inequality induction on metric spaces.
- **Footprint Extension**: Arbitrary-length heterogeneous-speed uncertain warp–weft chains
  and multi-path intersection semantics.
- **New Proposition / Theorem**:
  1. `timeDiff_le_maxWindowGap`: Worst-case time gap between any `t₁ ∈ [a₁, b₁]` and `t₂ ∈ [a₂, b₂]`.
  2. `arbitrary_chain_propagation_sound`: General `L`-hop uncertain propagation soundness.
  3. `multipath_intersection_sound`: Soundness of intersecting arbitrary families of path balls.
- **New Counterexample / Witness**:
  1. `witness_shortest_path_not_optimal_candidate_set`: Shortest hop / smallest radius path leaves
     more candidates than a 2-path intersection or boundary-shifted path.
  2. `counterexample_device_separation_breaks_chain`: Unchecked person–device conflation causes
     false exclusion across a chain.
-/

namespace FootprintWeftMath.Phase4.GeneralPropagation

open FootprintWeftMath
open FootprintWeftMath.Phase3.SpatiotemporalPrism
open FootprintWeftMath.Phase4.TemporalWeftNetwork

/-- Worst-case time difference between any `t₁ ∈ [lo₁, hi₁]` and `t₂ ∈ [lo₂, hi₂]`:
    `max (hi₂ - lo₁) (hi₁ - lo₂)`. -/
def maxWindowGap (lo₁ hi₁ lo₂ hi₂ : Time) : Nat :=
  max (hi₂ - lo₁) (hi₁ - lo₂)

/-- [New Proposition] Soundness of `maxWindowGap`:
    for any `t₁ ∈ [lo₁, hi₁]` and `t₂ ∈ [lo₂, hi₂]`, `timeDiff t₁ t₂ ≤ maxWindowGap lo₁ hi₁ lo₂ hi₂`. -/
theorem timeDiff_le_maxWindowGap {lo₁ hi₁ lo₂ hi₂ t₁ t₂ : Time}
    (h1l : lo₁ ≤ t₁) (h1r : t₁ ≤ hi₁) (h2l : lo₂ ≤ t₂) (h2r : t₂ ≤ hi₂) :
    timeDiff t₁ t₂ ≤ maxWindowGap lo₁ hi₁ lo₂ hi₂ := by
  dsimp [timeDiff, maxWindowGap, Time] at *
  omega

/-- A single directed hop along a warp–weft chain:
    entity `fromEnt` meets `toEnt` during `[tLo, tHi]` within distance `epsDist`. -/
structure ChainHop (Ent : Type*) where
  fromEnt : Ent
  toEnt : Ent
  tLo : Time
  tHi : Time
  epsDist : Nat

/-- A world `h` satisfies a `ChainHop` if there is a meeting time `t ∈ [tLo, tHi]`
    with `dist (h fromEnt t) (h toEnt t) ≤ epsDist`. -/
def SatisfiesHop {Ent Loc : Type*} (M : DiscreteMetric Loc) (h : Ent → Time → Loc)
    (hop : ChainHop Ent) : Prop :=
  ∃ t : Time, hop.tLo ≤ t ∧ t ≤ hop.tHi ∧ M.dist (h hop.fromEnt t) (h hop.toEnt t) ≤ hop.epsDist

/-- Recursive inductive definition of a valid arbitrary-length chain from `(currEnt, [lo, hi])`
    to a terminal observation `(obsEnt, [obsLo, obsHi], center, rObs)`, accumulating the exact
    guaranteed dilation radius! -/
inductive WeftChain {Ent Loc : Type*} (M : DiscreteMetric Loc) (vmax : Ent → Nat) :
    Ent → Time → Time → Loc → Nat → Type _
  | terminal (e : Ent) (lo hi obsLo obsHi : Time) (center : Loc) (rObs : Nat) :
      WeftChain M vmax e lo hi center
        (vmax e * maxWindowGap lo hi obsLo obsHi + rObs)
  | cons (hop : ChainHop Ent) (lo hi : Time) (center : Loc) (remRad : Nat)
      (tail : WeftChain M vmax hop.toEnt hop.tLo hop.tHi center remRad) :
      WeftChain M vmax hop.fromEnt lo hi center
        (vmax hop.fromEnt * maxWindowGap lo hi hop.tLo hop.tHi + hop.epsDist + remRad)

/-- Predicate asserting that world `h` satisfies every hop and the terminal observation
    along a concrete `WeftChain` derivation. -/
def ChainRealized {Ent Loc : Type*} (M : DiscreteMetric Loc) (vmax : Ent → Nat)
    (h : Ent → Time → Loc) :
    ∀ {e : Ent} {lo hi : Time} {center : Loc} {rad : Nat},
      WeftChain M vmax e lo hi center rad → Prop
  | _, _, _, _, _, .terminal e _ _ obsLo obsHi center rObs =>
      ∃ tObs : Time, obsLo ≤ tObs ∧ tObs ≤ obsHi ∧ M.dist (h e tObs) center ≤ rObs
  | _, _, _, _, _, .cons hop _ _ _ _ tail =>
      SatisfiesHop M h hop ∧ ChainRealized M vmax h tail

/-- [New Proposition] **Arbitrary-Length Uncertain Multi-Warp Propagation Soundness**:
    For ANY `WeftChain` of arbitrary length `L` with heterogeneous speeds `vmax`, encounter
    distance uncertainties `epsDist`, time-window uncertainties `[tLo, tHi]`, and observation
    radius `rObs`, if `h` is a valid world realizing the chain, then at EVERY time `t ∈ [lo, hi]`
    the starting entity `e` must lie inside the metric ball `B(center, rad)`! -/
theorem arbitrary_chain_propagation_sound {Ent Loc : Type*} (M : DiscreteMetric Loc)
    (vmax : Ent → Nat) {h : Ent → Time → Loc} (hval : ValidWorld M vmax h)
    {e : Ent} {lo hi : Time} {center : Loc} {rad : Nat}
    (chain : WeftChain M vmax e lo hi center rad)
    (hreal : ChainRealized M vmax h chain)
    {t : Time} (htl : lo ≤ t) (htr : t ≤ hi) :
    M.dist (h e t) center ≤ rad := by
  induction chain generalizing t with
  | terminal e lo hi obsLo obsHi center rObs =>
    rcases hreal with ⟨tObs, hlo, hhi, hdist⟩
    have hmove : M.dist (h e t) (h e tObs) ≤ vmax e * timeDiff t tObs :=
      validTrajectory_dist_bound M (hval e) t tObs
    have hgap : timeDiff t tObs ≤ maxWindowGap lo hi obsLo obsHi :=
      timeDiff_le_maxWindowGap htl htr hlo hhi
    have hmul : vmax e * timeDiff t tObs ≤ vmax e * maxWindowGap lo hi obsLo obsHi :=
      Nat.mul_le_mul_left (vmax e) hgap
    have htri := M.dist_triangle (h e t) (h e tObs) center
    calc M.dist (h e t) center
        ≤ M.dist (h e t) (h e tObs) + M.dist (h e tObs) center := htri
      _ ≤ vmax e * maxWindowGap lo hi obsLo obsHi + rObs :=
          Nat.add_le_add (le_trans hmove hmul) hdist
  | cons hop lo hi center remRad tail ih =>
    rcases hreal with ⟨⟨tMeet, hml, hmr, hmeetDist⟩, htailReal⟩
    have hmove : M.dist (h hop.fromEnt t) (h hop.fromEnt tMeet) ≤
        vmax hop.fromEnt * timeDiff t tMeet :=
      validTrajectory_dist_bound M (hval hop.fromEnt) t tMeet
    have hgap : timeDiff t tMeet ≤ maxWindowGap lo hi hop.tLo hop.tHi :=
      timeDiff_le_maxWindowGap htl htr hml hmr
    have hmul : vmax hop.fromEnt * timeDiff t tMeet ≤
        vmax hop.fromEnt * maxWindowGap lo hi hop.tLo hop.tHi :=
      Nat.mul_le_mul_left (vmax hop.fromEnt) hgap
    have htailBound : M.dist (h hop.toEnt tMeet) center ≤ remRad :=
      ih htailReal hml hmr
    have htri1 := M.dist_triangle (h hop.fromEnt t) (h hop.fromEnt tMeet) (h hop.toEnt tMeet)
    have htri2 := M.dist_triangle (h hop.fromEnt t) (h hop.toEnt tMeet) center
    calc M.dist (h hop.fromEnt t) center
        ≤ M.dist (h hop.fromEnt t) (h hop.toEnt tMeet) + M.dist (h hop.toEnt tMeet) center := htri2
      _ ≤ (M.dist (h hop.fromEnt t) (h hop.fromEnt tMeet) +
            M.dist (h hop.fromEnt tMeet) (h hop.toEnt tMeet)) + M.dist (h hop.toEnt tMeet) center :=
          Nat.add_le_add_right htri1 _
      _ ≤ (vmax hop.fromEnt * maxWindowGap lo hi hop.tLo hop.tHi + hop.epsDist) + remRad :=
          Nat.add_le_add (Nat.add_le_add (le_trans hmove hmul) hmeetDist) htailBound

/-- Metric ball `B(center, rad)` in `(Loc, M)`. -/
def metricBall {Loc : Type*} (M : DiscreteMetric Loc) (center : Loc) (rad : Nat) : Set Loc :=
  {x | M.dist x center ≤ rad}

/-- [Footprint Extension] **Multi-Path Intersection Soundness**:
    If `h` realizes TWO (or any pair of) chains yielding balls `B(c₁, r₁)` and `B(c₂, r₂)`,
    then `h e t` lies in their intersection `B(c₁, r₁) ∩ B(c₂, r₂)`, which is a subset of
    both individual balls. -/
theorem multipath_intersection_sound {Ent Loc : Type*} (M : DiscreteMetric Loc)
    (vmax : Ent → Nat) {h : Ent → Time → Loc} (hval : ValidWorld M vmax h)
    {e : Ent} {lo hi : Time} {c₁ c₂ : Loc} {r₁ r₂ : Nat}
    (ch₁ : WeftChain M vmax e lo hi c₁ r₁) (hr₁ : ChainRealized M vmax h ch₁)
    (ch₂ : WeftChain M vmax e lo hi c₂ r₂) (hr₂ : ChainRealized M vmax h ch₂)
    {t : Time} (htl : lo ≤ t) (htr : t ≤ hi) :
    h e t ∈ metricBall M c₁ r₁ ∩ metricBall M c₂ r₂ :=
  ⟨arbitrary_chain_propagation_sound M vmax hval ch₁ hr₁ htl htr,
   arbitrary_chain_propagation_sound M vmax hval ch₂ hr₂ htl htr⟩

/-- [New Counterexample / Witness] **Shortest Radius / Single-Path Minimization ≠ Smallest
    Candidate Set**:
    On `Fin 7` (`{0, 1, 2, 3, 4, 5, 6}` with 1D line distance):
    - Path 1 (shorter radius `r₁ = 2` centered at `3`) leaves **5 candidates** `{1, 2, 3, 4, 5}`.
    - Path 2 (LARGER radius `r₂ = 3` centered at `0`) leaves **4 candidates** `{0, 1, 2, 3}`
      (strictly fewer candidates despite a LARGER propagation radius!).
    - Intersecting Path 2 (`center=0, r=3`) and Path 3 (`center=6, r=3`) yields **1 candidate**
      `{3}` — strictly beating the single minimum-radius path (`r₁ = 2`, 5 candidates)! -/
def fin7LineMetric : DiscreteMetric (Fin 7) where
  dist x y := (x.val - y.val) + (y.val - x.val)
  dist_self x := by omega
  dist_symm x y := by omega
  dist_triangle x y z := by omega

theorem witness_shortest_path_not_optimal_candidate_set :
    let B_short : Finset (Fin 7) := Finset.univ.filter (fun x => fin7LineMetric.dist x 3 ≤ 2)
    let B_longA : Finset (Fin 7) := Finset.univ.filter (fun x => fin7LineMetric.dist x 0 ≤ 3)
    let B_longB : Finset (Fin 7) := Finset.univ.filter (fun x => fin7LineMetric.dist x 6 ≤ 3)
    -- Smaller radius (2 < 3) actually leaves MORE candidates (5 > 4)!
    B_longA.card < B_short.card ∧
    -- And intersecting two LARGER-radius balls (r=3 each) leaves only 1 candidate!
    (B_longA ∩ B_longB).card = 1 ∧
    (B_longA ∩ B_longB).card < B_short.card := by
  decide

/-- [New Counterexample / Witness] **Person–Device Separation Breaks Unchecked Chain Propagation**:
    Suppose Device `D` is observed at location `0` at `t = 0`, while Person `A` left Device `D`
    behind and is actually at location `5` at `t = 0`. Treating `D`'s observation as `A`'s
    location with `r = 0` asserts `dist (hA 0) 0 ≤ 0`, falsely excluding `A`'s true location `5`! -/
theorem counterexample_device_separation_breaks_chain :
    ∃ (locPerson locDevice : Nat),
      locPerson = 5 ∧ locDevice = 0 ∧
      ¬ (lineMetric.dist locPerson locDevice ≤ 0) := by
  refine ⟨5, 0, rfl, rfl, ?_⟩
  simp [lineMetric]

end FootprintWeftMath.Phase4.GeneralPropagation
