import Mathlib.Data.Set.Basic
import Mathlib.Data.Finset.Basic
import FootprintWeftMath.Basic
import FootprintWeftMath.Phase3.Phase3_C_SpatiotemporalPrismPropagation

/-!
# Phase 4 / Research A: Spatiotemporal Warp–Weft Network Formalization

Formalizes Footprint's native **Typed Temporal Warp–Weft Network** combining:
- **Warps (経糸)**: Entity trajectories `h : Ent → Time → Loc` with heterogeneous per-entity
  speed bounds `vmax : Ent → Nat` and explicit `EntityKind` (`person` vs `device`).
- **Wefts (横糸)**: Uncertain time-windowed encounters `(u, v, t_lo, t_hi, eps_dist)` with
  separate event time vs receipt time (`receiptTime`), `Visibility`, `EvidenceStatus`, and
  common-cause tags (`causes`).
- **Public Observations**: Uncertain spatial-temporal sightings `(ent, t_lo, t_hi, center, radius)`.
- **Blank Taxonomy**: Explicit distinction among `unobserved`, `unreceived_post_cutoff`,
  `unidentifiable_symmetric`, and `device_separated`.

## Epistemic Classification
- **Footprint Extension**: Typed temporal warp–weft network separating cutoff admissibility
  (`receiptTime ≤ τ`) from bidirectional logical propagation across time.
- **New Proposition / Theorem**:
  1. `cutoff_monotonicity_candidates`: Increasing receipt cutoff `τ₁ ≤ τ₂` monotonically
     expands admissible observations and shrinks the consistent trajectory set.
- **New Counterexample / Witness**:
  1. `counterexample_connected_network_zero_reduction`: A connected warp–weft network where
     graph connectivity exists yet cumulative temporal/spatial slack exceeds the space diameter,
     producing ZERO candidate reduction.
-/

namespace FootprintWeftMath.Phase4.TemporalWeftNetwork

open FootprintWeftMath
open FootprintWeftMath.Phase3.SpatiotemporalPrism

/-- Explicit taxonomy of epistemic "Blank" states in Footprint. -/
inductive BlankKind
  | unobserved              -- No observation or encounter ever recorded
  | unreceived_post_cutoff  -- Recorded, but receiptTime > τ (must not leak)
  | unidentifiable_symmetric -- Admissible evidence exists, but histories remain symmetric
  | device_separated        -- Device observed, but person–device coupling is unverified
  deriving DecidableEq, Repr

/-- Uncertain time-windowed encounter weft between entities `e₁` and `e₂`:
    asserts there exists some encounter time `t ∈ [tLo, tHi]` where
    `dist (h e₁ t) (h e₂ t) ≤ epsDist`. -/
structure UncertainEncounter (Ent C : Type*) where
  id : Nat
  e1 : Ent
  e2 : Ent
  tLo : Time
  tHi : Time
  epsDist : Nat
  receiptTime : Time
  kind : EntityKind
  vis : Visibility
  status : EvidenceState
  causes : Finset C

/-- Uncertain public observation constraining entity `ent` to be within `radius` of `center`
    at some time `t ∈ [tLo, tHi]`. -/
structure UncertainObs (Ent Loc C : Type*) where
  id : Nat
  ent : Ent
  tLo : Time
  tHi : Time
  center : Loc
  radius : Nat
  receiptTime : Time
  kind : EntityKind
  vis : Visibility
  status : EvidenceState
  causes : Finset C

/-- Admissibility of an encounter weft at receipt cutoff `τ` for `targetKind`. -/
def encounterAdmissible {Ent C : Type*} (τ : Time) (targetKind : EntityKind)
    (enc : UncertainEncounter Ent C) : Prop :=
  enc.receiptTime ≤ τ ∧
  enc.vis = .public_ ∧
  enc.status = .confirmed ∧
  enc.kind = targetKind

/-- Admissibility of a public observation at receipt cutoff `τ` for `targetKind`. -/
def obsAdmissible {Ent Loc C : Type*} (τ : Time) (targetKind : EntityKind)
    (obs : UncertainObs Ent Loc C) : Prop :=
  obs.receiptTime ≤ τ ∧
  obs.vis = .public_ ∧
  obs.status = .confirmed ∧
  obs.kind = targetKind

/-- Multi-entity world history `h : Ent → Time → Loc` respecting heterogeneous speed bounds
    `vmax : Ent → Nat`. -/
def ValidWorld {Ent Loc : Type*} (M : DiscreteMetric Loc) (vmax : Ent → Nat)
    (h : Ent → Time → Loc) : Prop :=
  ∀ e : Ent, ValidTrajectory M (vmax e) (h e)

/-- World history `h` satisfies an uncertain encounter `enc`. -/
def SatisfiesEncounter {Ent Loc C : Type*} (M : DiscreteMetric Loc)
    (h : Ent → Time → Loc) (enc : UncertainEncounter Ent C) : Prop :=
  ∃ t : Time, enc.tLo ≤ t ∧ t ≤ enc.tHi ∧ M.dist (h enc.e1 t) (h enc.e2 t) ≤ enc.epsDist

/-- World history `h` satisfies an uncertain public observation `obs`. -/
def SatisfiesObs {Ent Loc C : Type*} (M : DiscreteMetric Loc)
    (h : Ent → Time → Loc) (obs : UncertainObs Ent Loc C) : Prop :=
  ∃ t : Time, obs.tLo ≤ t ∧ t ≤ obs.tHi ∧ M.dist (h obs.ent t) obs.center ≤ obs.radius

/-- Full consistent world set at receipt cutoff `τ` for `targetKind`. -/
def ConsistentWorlds {Ent Loc C : Type*} (M : DiscreteMetric Loc) (vmax : Ent → Nat)
    (encs : List (UncertainEncounter Ent C)) (obsList : List (UncertainObs Ent Loc C))
    (τ : Time) (targetKind : EntityKind) : Set (Ent → Time → Loc) :=
  {h | ValidWorld M vmax h ∧
       (∀ enc ∈ encs, encounterAdmissible τ targetKind enc → SatisfiesEncounter M h enc) ∧
       (∀ obs ∈ obsList, obsAdmissible τ targetKind obs → SatisfiesObs M h obs)}

/-- Projected candidate locations for target entity `target` at query time `tQuery`
    (note: `tQuery` may be earlier OR later than `obs.tLo` — logical propagation is
    bidirectional in event time while strictly respecting receipt cutoff `τ`!). -/
def networkCandidateUnits {Ent Loc C : Type*} (M : DiscreteMetric Loc) (vmax : Ent → Nat)
    (encs : List (UncertainEncounter Ent C)) (obsList : List (UncertainObs Ent Loc C))
    (τ : Time) (targetKind : EntityKind) (target : Ent) (tQuery : Time) : Set Loc :=
  {x | ∃ h ∈ ConsistentWorlds M vmax encs obsList τ targetKind, h target tQuery = x}

/-- [Footprint Extension] **Receipt Cutoff Monotonicity**:
    Advancing the receipt cutoff `τ₁ ≤ τ₂` only adds admissible evidence, so the consistent
    world set (and hence projected candidate units) shrinks monotonically. -/
theorem cutoff_monotonicity_candidates {Ent Loc C : Type*} (M : DiscreteMetric Loc)
    (vmax : Ent → Nat) (encs : List (UncertainEncounter Ent C))
    (obsList : List (UncertainObs Ent Loc C)) {τ₁ τ₂ : Time} (hle : τ₁ ≤ τ₂)
    (targetKind : EntityKind) (target : Ent) (tQuery : Time) :
    networkCandidateUnits M vmax encs obsList τ₂ targetKind target tQuery ⊆
      networkCandidateUnits M vmax encs obsList τ₁ targetKind target tQuery := by
  rintro x ⟨h, ⟨hval, henc, hobs⟩, hxt⟩
  refine ⟨h, ⟨hval, ?_, ?_⟩, hxt⟩
  · intro enc hmem hadm
    exact henc enc hmem ⟨le_trans hadm.1 hle, hadm.2.1, hadm.2.2.1, hadm.2.2.2⟩
  · intro obs hmem hadm
    exact hobs obs hmem ⟨le_trans hadm.1 hle, hadm.2.1, hadm.2.2.1, hadm.2.2.2⟩

/-- [New Counterexample / Witness] **Graph Connectivity Does NOT Imply Candidate Reduction**:
    Two entities `0` (Target A) and `1` (Person B) on a 4-location space `Fin 4` (diameter 3)
    are directly connected by an admissible encounter at `t = 0`, and `B` is publicly observed
    at `0` at `t = 0`. However, with encounter distance slack `epsDist = 3`, EVERY location
    `x : Fin 4` remains a consistent candidate for `A` at `t = 0` (`networkCandidateUnits = univ`),
    yielding ZERO candidate reduction despite 100% network connectivity! -/
def fin4LineMetric : DiscreteMetric (Fin 4) where
  dist x y := (x.val - y.val) + (y.val - x.val)
  dist_self x := by omega
  dist_symm x y := by omega
  dist_triangle x y z := by omega

theorem counterexample_connected_network_zero_reduction :
    ∃ (encs : List (UncertainEncounter (Fin 2) (Fin 2)))
      (obsList : List (UncertainObs (Fin 2) (Fin 4) (Fin 2))),
      -- There exists an admissible encounter connecting target 0 and observed entity 1:
      (∃ enc ∈ encs, enc.e1 = 0 ∧ enc.e2 = 1 ∧ encounterAdmissible 5 .person enc) ∧
      -- Yet EVERY location in Fin 4 remains a candidate for target 0 (0% reduction!):
      ∀ x : Fin 4,
        x ∈ networkCandidateUnits fin4LineMetric (fun _ => 1) encs obsList 5 .person 0 0 := by
  let enc0 : UncertainEncounter (Fin 2) (Fin 2) :=
    ⟨0, 0, 1, 0, 0, 3, 1, .person, .public_, .confirmed, {0}⟩
  let obs0 : UncertainObs (Fin 2) (Fin 4) (Fin 2) :=
    ⟨1, 1, 0, 0, 0, 0, 1, .person, .public_, .confirmed, {1}⟩
  refine ⟨[enc0], [obs0], ?_, ?_⟩
  · exact ⟨enc0, by simp, rfl, rfl, by decide, rfl, rfl, rfl⟩
  · intro x
    -- Constant trajectory: entity 0 stays at x, entity 1 stays at 0
    refine ⟨fun e _ => if e = 0 then x else 0, ⟨?_, ?_, ?_⟩, by simp⟩
    · intro e t
      simp [fin4LineMetric]
    · intro enc hmem _
      simp at hmem
      subst hmem
      refine ⟨0, le_rfl, le_rfl, ?_⟩
      simp [enc0, fin4LineMetric]
      omega
    · intro obs hmem _
      simp at hmem
      subst hmem
      refine ⟨0, le_rfl, le_rfl, ?_⟩
      simp [obs0, fin4LineMetric]

end FootprintWeftMath.Phase4.TemporalWeftNetwork
