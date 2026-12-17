import Mathlib.Data.Set.Basic
import Mathlib.Data.Set.Lattice.Indexed
import Mathlib.Data.Finset.Basic
import Mathlib.Data.Finset.Card
import Mathlib.Data.Finset.Union

/-!
# Footprint Weft Mathematical Foundations: Core Definitions

Formalization of Section 1 ("定義と仮定（実装・真値との境界）") of
`docs/weft-mathematical-foundations.md` (Issue #142 / PR #144 / Linear UOB-96).

## Design Principles & Strict Distinctions
1. **Person vs Device**: Modeled via `EntityKind` (`person | device`) with separate
   projections (`personRegion`, `deviceRegion`, `personUnits`, `deviceUnits`) so a
   `Device` unit set can never be silently treated as a `Person` unit set.
2. **Observation time vs Receipt time**: Every `EvidenceRecord` carries both `obsTime`
   and `receiptTime`, and rescuer availability at cutoff `τ` filters strictly on
   `receiptTime ≤ τ` (and `visibility = .public_`), never on `obsTime ≤ τ`.
3. **History set vs Region set vs Unit set**: Distinct types `Ω`, `R`, `U`, linked by
   two-stage projection `regionMap : Ω → Time → Set R` and
   `regionToUnits : R → Time → PartialUnitImage U`.
4. **Logical roles (`F14`)**: `JointRequirement`, `Alternative`, `EquivalentSupport`,
   and `NonRestricting` are explicit, separate from `SourceAncestry` (`sourceGroupId`,
   `sourceObservationId`).
5. **Unknown vs Contradiction**: `NonRestricting` / `Unknown` yields `Set.univ` (no
   restriction) or `hasUnresolved = true`; contradiction is `H_M = ∅`, explicitly
   distinguished via `ConsistencyStatus`.
6. **Complete vs Partial unit mapping (`F20`)**: `PartialUnitImage U` pairs
   `known : Set U` with `hasUnresolved : Bool`; `C*` is only certified as a complete
   outer bound when `hasUnresolved = false`.
7. **In-model safety vs Real-world safety**: Model closure (`h* ∈ modelSpace`) and
   evidence soundness (`h* ∈ S_M(e)`) are explicit hypotheses, never baked into axioms.
8. **Ideal outer set `C*` vs Implementation approximation `C_alg`**: Strictly distinct
   objects; `C* ⊆ C_alg` is an explicit soundness hypothesis, not an identity.
-/

namespace FootprintWeftMath

/-- Discrete time index (ticks). -/
abbrev Time := Nat

/-- Physical entity kind: `Person` and `Device` are strictly distinct. -/
inductive EntityKind where
  | person
  | device
  deriving DecidableEq, Repr

/-- Visibility of an observation or proposition. Private records are excluded from `E_τ`. -/
inductive Visibility where
  | public_
  | private_
  deriving DecidableEq, Repr

/-- Epistemic / confirmation state of a public record (cf. F14). -/
inductive EvidenceState where
  | confirmed
  | unconfirmed
  | unknown
  deriving DecidableEq, Repr

/-- Logical composition role (cf. F14 `CandidateConstraintLogicalRole`),
    strictly independent of source ancestry. -/
inductive LogicalRole where
  | jointRequirement
  | alternative
  | equivalentSupport
  | nonRestricting
  deriving DecidableEq, Repr

/-- Source provenance metadata, audited independently of logical role. -/
structure SourceAncestry where
  sourceGroupId : Nat
  sourceObservationId : Nat
  deriving DecidableEq, Repr

/-- A single evidence proposition over possible histories `Ω`, carrying full metadata
    (observation time vs receipt time, visibility, entity kind, state, logical role, ancestry). -/
structure EvidenceProp (Ω : Type*) where
  id : Nat
  obsTime : Time
  receiptTime : Time
  targetKind : EntityKind
  visibility : Visibility
  state : EvidenceState
  role : LogicalRole
  ancestry : SourceAncestry
  /-- Satisfaction set `S_M(e) = {h ∈ Ω_M : h satisfies e}` within the ambient type `Ω`. -/
  satisfies : Set Ω

/-- Admissibility of a proposition for a rescuer query at receipt cutoff `τ` targeting `kind`:
    must be public, confirmed, matching `targetKind`, and received by cutoff `receiptTime ≤ τ`
    (NOT merely observed by `τ`). -/
def EvidenceProp.isAdmissible {Ω : Type*} (e : EvidenceProp Ω)
    (τ : Time) (kind : EntityKind) : Prop :=
  e.visibility = .public_ ∧
  e.state = .confirmed ∧
  e.targetKind = kind ∧
  e.receiptTime ≤ τ

/-- Admissibility specifically as a `JointRequirement` constraint. -/
def EvidenceProp.isAdmissibleJoint {Ω : Type*} (e : EvidenceProp Ω)
    (τ : Time) (kind : EntityKind) : Prop :=
  e.isAdmissible τ kind ∧ e.role = .jointRequirement

/-- Partial region-to-unit mapping image (F20): pairs known units with an explicit flag
    indicating whether any unmapped/incomplete alternatives remain. -/
structure PartialUnitImage (U : Type*) where
  known : Set U
  hasUnresolved : Bool

/-- A `PartialUnitImage` is complete iff no unresolved alternatives remain. -/
def PartialUnitImage.isComplete {U : Type*} (img : PartialUnitImage U) : Prop :=
  img.hasUnresolved = false

/-- Union of partial unit images over a set of regions `rs`:
    known units are unioned, and `hasUnresolved` is true if any region has unresolved alternatives. -/
noncomputable def unionPartialUnits {R U : Type*}
    (regionToUnits : R → PartialUnitImage U) (rs : Set R) : PartialUnitImage U where
  known := ⋃ r ∈ rs, (regionToUnits r).known
  hasUnresolved := by
    classical
    exact decide (∃ r ∈ rs, (regionToUnits r).hasUnresolved = true)

/-- A fixed public/movement model `M` with explicit separation between:
    - ambient history type `Ω` and model-admissible subset `modelSpace : Set Ω` (`Ω_M`)
    - `Person` vs `Device` region maps (`personRegion`, `deviceRegion`)
    - region-to-unit mapping `regionToUnits` (potentially partial)
    - derived unit projection `q_t(h)` for `Person` (complete when `regionMap` & `regionToUnits` are complete). -/
structure PublicModel (Ω R U : Type*) where
  /-- Set `Ω_M` of histories permitted by the fixed model `M`. -/
  modelSpace : Set Ω
  /-- `R_t(h)` for the target `Person`: regions the Person may occupy at time `t`. -/
  personRegion : Ω → Time → Set R
  /-- `R_t^dev(h)` for the `Device`: strictly separated from `personRegion`. -/
  deviceRegion : Ω → Time → Set R
  /-- Public mapping from `(region, time)` to `(known units, hasUnresolved)` (F20). -/
  regionToUnits : R → Time → PartialUnitImage U

/-- Two-stage projection from a history `h` at time `t` to known `Person` confirmation units:
    `q_t(h) = ⋃_{r ∈ R_t(h)} (regionToUnits r t).known`. -/
def PublicModel.personUnits {Ω R U : Type*} (M : PublicModel Ω R U) (t : Time) (h : Ω) : Set U :=
  ⋃ r ∈ M.personRegion h t, (M.regionToUnits r t).known

/-- Two-stage projection for `Device` (distinct from `personUnits`). -/
def PublicModel.deviceUnits {Ω R U : Type*} (M : PublicModel Ω R U) (t : Time) (h : Ω) : Set U :=
  ⋃ r ∈ M.deviceRegion h t, (M.regionToUnits r t).known

/-- Two-stage completeness condition for a history `h` and realized true unit `u*`:
    there exists a true region `r* ∈ R_t(h)` whose unit mapping is complete and contains `u*`. -/
def PublicModel.twoStageCoversTruth {Ω R U : Type*} (M : PublicModel Ω R U)
    (t : Time) (h : Ω) (uStar : U) : Prop :=
  ∃ rStar : R, rStar ∈ M.personRegion h t ∧
    (M.regionToUnits rStar t).isComplete ∧
    uStar ∈ (M.regionToUnits rStar t).known

/-- General set-valued projection `proj q H = ⋃_{h ∈ H} q h`. -/
def proj {Ω U : Type*} (q : Ω → Set U) (H : Set Ω) : Set U :=
  ⋃ h ∈ H, q h

/-- Ideal outer confirmation-unit set `C*_t(H) = ⋃_{h ∈ H} q_t(h)` for a consistent history set `H`
    and a unit map `q_t : Ω → Set U` (meaningful as a complete outer bound only when `q_t` is complete). -/
abbrev idealOuterUnits {Ω U : Type*} (q : Ω → Set U) (H : Set Ω) : Set U :=
  proj q H

/-- Consistent history set `H_M(E)` for a finite list of jointly required evidence propositions
    within `Ω_M`: `{h ∈ Ω_M : ∀ e ∈ E, h ∈ S_M(e)}`. -/
def consistentHistoriesJoint {Ω : Type*} (modelSpace : Set Ω)
    (E : List (EvidenceProp Ω)) : Set Ω :=
  modelSpace ∩ ⋂ e ∈ E, e.satisfies

/-- Filter an evidence stream to only those propositions admissible at cutoff `τ` for `kind`. -/
def filterAdmissible {Ω : Type*} (E : List (EvidenceProp Ω))
    (τ : Time) (kind : EntityKind) [DecidablePred (fun e : EvidenceProp Ω => e.isAdmissible τ kind)] :
    List (EvidenceProp Ω) :=
  E.filter (fun e => decide (e.isAdmissible τ kind))

/-- Explicit logical group (cf. F14): distinguishes `JointRequirement`, `Alternative` (with
    explicit completeness flag for branches), `EquivalentSupport`, and `NonRestricting`. -/
inductive LogicalGroup (Ω : Type*) where
  | joint (members : List (Set Ω))
  | alternative (branches : List (Set Ω)) (hasUnknownBranch : Bool)
  | equivalentSupport (canonical : Set Ω) (copies : List (Set Ω))
  | nonRestricting

/-- Semantics of a `LogicalGroup` as a subset of histories `Ω`:
    - `joint`: intersection of all member satisfaction sets (`⋂ S ∈ members, S`).
    - `alternative`: if `hasUnknownBranch = true`, conservatively `Set.univ` (no unsafe partial
      union, per F14); otherwise union of branches (`⋃ S ∈ branches, S`).
    - `equivalentSupport`: `canonical` (idempotent; duplicate copies do not shrink further).
    - `nonRestricting`: `Set.univ` (unknown/unrestricted is NOT `∅`). -/
def LogicalGroup.eval {Ω : Type*} : LogicalGroup Ω → Set Ω
  | .joint members => ⋂ S ∈ members, S
  | .alternative branches false => ⋃ S ∈ branches, S
  | .alternative _ true => Set.univ
  | .equivalentSupport canonical _ => canonical
  | .nonRestricting => Set.univ

/-- Consistency / epistemic status of a query result, distinguishing:
    - `consistent`: `H_M` is nonempty and mapping is complete
    - `inconsistentEmpty`: `H_M = ∅` (contradiction / model mismatch — NEVER "zero search needed")
    - `unresolvedPartial`: `H_M` is nonempty but partial mapping leaves unresolved alternatives. -/
inductive ConsistencyStatus where
  | consistent
  | inconsistentEmpty
  | unresolvedPartial
  deriving DecidableEq, Repr

/-- Basic monotonicity of `proj`: `H₁ ⊆ H₂ → proj q H₁ ⊆ proj q H₂`. -/
theorem proj_mono {Ω U : Type*} {q : Ω → Set U} {H₁ H₂ : Set Ω} (hsub : H₁ ⊆ H₂) :
    proj q H₁ ⊆ proj q H₂ := by
  intro u hu
  rcases Set.mem_iUnion₂.mp hu with ⟨h, hh, huq⟩
  exact Set.mem_iUnion₂.mpr ⟨h, hsub hh, huq⟩

/-- Membership characterization for `proj`. -/
theorem mem_proj {Ω U : Type*} {q : Ω → Set U} {H : Set Ω} {u : U} :
    u ∈ proj q H ↔ ∃ h ∈ H, u ∈ q h := by
  simp [proj]

/-- `proj` of the empty history set is empty. -/
theorem proj_empty {Ω U : Type*} (q : Ω → Set U) : proj q ∅ = ∅ := by
  ext u
  simp [proj]

/-- Two-stage completeness implies `uStar ∈ M.personUnits t h`. -/
theorem PublicModel.mem_personUnits_of_twoStageCoversTruth {Ω R U : Type*}
    (M : PublicModel Ω R U) {t : Time} {h : Ω} {uStar : U}
    (hc : M.twoStageCoversTruth t h uStar) :
    uStar ∈ M.personUnits t h := by
  rcases hc with ⟨rStar, hr, _, hu⟩
  exact Set.mem_iUnion₂.mpr ⟨rStar, hr, hu⟩

/-- Empty evidence list imposes no extra constraints beyond `modelSpace`. -/
theorem consistentHistoriesJoint_nil {Ω : Type*} (modelSpace : Set Ω) :
    consistentHistoriesJoint modelSpace [] = modelSpace := by
  ext h
  simp [consistentHistoriesJoint]

/-- Conjoining one `JointRequirement` proposition `e` onto `E` intersects `consistentHistoriesJoint`
    with `e.satisfies`. -/
theorem consistentHistoriesJoint_cons {Ω : Type*} (modelSpace : Set Ω)
    (e : EvidenceProp Ω) (E : List (EvidenceProp Ω)) :
    consistentHistoriesJoint modelSpace (e :: E) =
      consistentHistoriesJoint modelSpace E ∩ e.satisfies := by
  ext h
  simp only [consistentHistoriesJoint, Set.mem_inter_iff, Set.mem_iInter, List.mem_cons]
  constructor
  · rintro ⟨hm, hall⟩
    exact ⟨⟨hm, fun e' he' => hall e' (Or.inr he')⟩, hall e (Or.inl rfl)⟩
  · rintro ⟨⟨hm, hall⟩, he⟩
    refine ⟨hm, ?_⟩
    intro e' he'
    rcases he' with rfl | hmem
    · exact he
    · exact hall e' hmem

end FootprintWeftMath
