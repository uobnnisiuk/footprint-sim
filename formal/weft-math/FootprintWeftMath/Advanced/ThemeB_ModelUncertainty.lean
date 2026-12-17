import Mathlib.Data.Set.Basic
import Mathlib.Data.Set.Lattice.Indexed
import FootprintWeftMath.Basic

/-!
# Theme B: Safety Under Incomplete & Uncertain World Models (Partial Identification)

Formalizes Research Question B from Issue #190:
"Current mathematical notes assume a fixed public model `M`. If multiple candidate world
models `ℳ` are permitted (unknown transportation modes, unmapped routes, environmental
changes), what outer candidate set prevents false exclusion due to model selection?"

## Epistemic Classification
- **Known Theorem Application**: Manski's (2004) Partial Identification / identification-region
  union principle over an ambiguity set of models `ℳ`.
- **Footprint Extension**: Lifting Footprint's two-stage `PublicModel` and `consistentHistoriesJoint`
  to a model family `ℳ`, defining `robustOuterUnits ℳ E t` and `evidenceConsistentModels`.
- **New Proposition / Theorem**:
  1. `robustOuterUnits_truth_inclusion`: Even when arbitrarily many models in `ℳ` are wrong
     or empty, `M* ∈ ℳ` suffices for `u* ∈ robustOuterUnits ℳ E t`.
  2. `robustOuterUnits_eq_consistent_union`: Discarding models `M ∈ ℳ` whose consistent
     history set `H_M(E)` is empty is **exact** (does not change `robustOuterUnits`) —
     formalizing safe model falsification.
- **New Counterexample / Witness**:
  1. `counterexample_single_model_selection_excludes_truth`: Picking a single "best" model
     `M₁ ∈ ℳ` can falsely exclude `u*` even when `M₁` is non-empty and consistent with `E`.
  2. `counterexample_false_evidence_falsifies_true_model`: Under a single false evidence item,
     model falsification eliminates the true model `M*`, yielding an empty or wrong robust set.
  3. `counterexample_open_world_outside_family`: If the true reality lies outside `ℳ`
     (`M* ∉ ℳ`), even `robustOuterUnits ℳ` fails — proving the sharp open-world boundary.
-/

namespace FootprintWeftMath.Advanced.ThemeB

open FootprintWeftMath

/-- Consistent history set under a specific `PublicModel M` for joint evidence `E`. -/
def modelHistories {Ω R U : Type*} (M : PublicModel Ω R U) (E : List (EvidenceProp Ω)) : Set Ω :=
  consistentHistoriesJoint M.modelSpace E

/-- Ideal outer `Person` confirmation-unit set under a single model `M` at time `t`. -/
def modelOuterUnits {Ω R U : Type*} (M : PublicModel Ω R U)
    (E : List (EvidenceProp Ω)) (t : Time) : Set U :=
  idealOuterUnits (M.personUnits t) (modelHistories M E)

/-- Model-robust outer confirmation-unit set over a family of candidate models `ℳ`:
    `C_robust(ℳ, E, t) = ⋃_{M ∈ ℳ} C*_M(E, t)`. -/
def robustOuterUnits {Ω R U : Type*} (ℳ : Set (PublicModel Ω R U))
    (E : List (EvidenceProp Ω)) (t : Time) : Set U :=
  ⋃ M ∈ ℳ, modelOuterUnits M E t

/-- Subset of models in `ℳ` that remain consistent with evidence `E` (`H_M(E) ≠ ∅`). -/
def consistentModels {Ω R U : Type*} (ℳ : Set (PublicModel Ω R U))
    (E : List (EvidenceProp Ω)) : Set (PublicModel Ω R U) :=
  {M ∈ ℳ | (modelHistories M E).Nonempty}

/-- [Footprint Extension] **Multi-Model Truth Inclusion**:
    If the true model `M*` belongs to `ℳ`, the true history `h*` belongs to `M*.modelSpace`,
    every evidence item in `E` holds for `h*`, and `M*` covers the true unit `u*` at time `t`,
    then `u* ∈ robustOuterUnits ℳ E t` — regardless of how wrong other models in `ℳ` are. -/
theorem robustOuterUnits_truth_inclusion {Ω R U : Type*}
    {ℳ : Set (PublicModel Ω R U)} {MStar : PublicModel Ω R U}
    {E : List (EvidenceProp Ω)} {t : Time} {hStar : Ω} {uStar : U}
    (hM : MStar ∈ ℳ)
    (hmod : hStar ∈ MStar.modelSpace)
    (hev : ∀ e ∈ E, hStar ∈ e.satisfies)
    (hcov : MStar.twoStageCoversTruth t hStar uStar) :
    uStar ∈ robustOuterUnits ℳ E t := by
  refine Set.mem_iUnion₂.mpr ⟨MStar, hM, ?_⟩
  refine mem_proj.mpr ⟨hStar, ?_, MStar.mem_personUnits_of_twoStageCoversTruth hcov⟩
  exact ⟨hmod, Set.mem_iInter₂.mpr hev⟩

/-- [Footprint Extension] Monotonicity in the model family `ℳ`:
    expanding `ℳ₁ ⊆ ℳ₂` (adding more plausible world models / unknown transport modes)
    can only enlarge `robustOuterUnits`, never shrink it. -/
theorem robustOuterUnits_mono_models {Ω R U : Type*}
    {ℳ₁ ℳ₂ : Set (PublicModel Ω R U)} (hsub : ℳ₁ ⊆ ℳ₂)
    (E : List (EvidenceProp Ω)) (t : Time) :
    robustOuterUnits ℳ₁ E t ⊆ robustOuterUnits ℳ₂ E t := by
  intro u hu
  rcases Set.mem_iUnion₂.mp hu with ⟨M, hM, huM⟩
  exact Set.mem_iUnion₂.mpr ⟨M, hsub hM, huM⟩

/-- [Footprint Extension] Antitonicity in evidence `E` for a FIXED model family `ℳ`:
    adding a new joint evidence proposition `e` monotonically shrinks `robustOuterUnits`. -/
theorem robustOuterUnits_anti_evidence {Ω R U : Type*}
    (ℳ : Set (PublicModel Ω R U)) (e : EvidenceProp Ω)
    (E : List (EvidenceProp Ω)) (t : Time) :
    robustOuterUnits ℳ (e :: E) t ⊆ robustOuterUnits ℳ E t := by
  intro u hu
  rcases Set.mem_iUnion₂.mp hu with ⟨M, hM, huM⟩
  refine Set.mem_iUnion₂.mpr ⟨M, hM, ?_⟩
  apply proj_mono _ huM
  rw [modelHistories, consistentHistoriesJoint_cons]
  exact Set.inter_subset_left

/-- [New Proposition] **Exact Safe Model Falsification**:
    Filtering `ℳ` to `consistentModels ℳ E` (discarding models with `H_M(E) = ∅`)
    leaves `robustOuterUnits` completely unchanged. Thus, falsifying contradictory models
    never loses any candidate unit — provided all evidence in `E` is sound. -/
theorem robustOuterUnits_eq_consistent_union {Ω R U : Type*}
    (ℳ : Set (PublicModel Ω R U)) (E : List (EvidenceProp Ω)) (t : Time) :
    robustOuterUnits (consistentModels ℳ E) E t = robustOuterUnits ℳ E t := by
  ext u
  constructor
  · intro hu
    rcases Set.mem_iUnion₂.mp hu with ⟨M, ⟨hM, _⟩, huM⟩
    exact Set.mem_iUnion₂.mpr ⟨M, hM, huM⟩
  · intro hu
    rcases Set.mem_iUnion₂.mp hu with ⟨M, hM, huM⟩
    rcases mem_proj.mp huM with ⟨h, hh, huq⟩
    exact Set.mem_iUnion₂.mpr ⟨M, ⟨hM, ⟨h, hh⟩⟩, mem_proj.mpr ⟨h, hh, huq⟩⟩

/-- [New Counterexample / Witness] **Single Model Selection Excludes Truth**:
    Even when a selected model `M₁ ∈ ℳ` is completely consistent with `E` (`H_{M₁}(E) ≠ ∅`),
    committing to `M₁` instead of `robustOuterUnits {M₁, M₂}` excludes the true unit `u*`
    generated by the unmodeled transport mode in `M₂`. -/
theorem counterexample_single_model_selection_excludes_truth :
    ∃ (M₁ M₂ : PublicModel (Fin 2) (Fin 2) (Fin 2)) (E : List (EvidenceProp (Fin 2)))
      (hStar uStar : Fin 2),
      (modelHistories M₁ E).Nonempty ∧
      M₂.twoStageCoversTruth 0 hStar uStar ∧
      hStar ∈ modelHistories M₂ E ∧
      uStar ∉ modelOuterUnits M₁ E 0 ∧
      uStar ∈ robustOuterUnits ({M₁, M₂} : Set _) E 0 := by
  let r2u : Fin 2 → Time → PartialUnitImage (Fin 2) := fun r _ =>
    { known := {r}, hasUnresolved := false }
  -- M₁ models only walking (history 0 -> unit 0); M₂ models vehicle/unknown route (history 1 -> unit 1).
  let M₁ : PublicModel (Fin 2) (Fin 2) (Fin 2) :=
    { modelSpace := {0}, personRegion := fun h _ => {h}, deviceRegion := fun h _ => {h},
      regionToUnits := r2u }
  let M₂ : PublicModel (Fin 2) (Fin 2) (Fin 2) :=
    { modelSpace := {1}, personRegion := fun h _ => {h}, deviceRegion := fun h _ => {h},
      regionToUnits := r2u }
  refine ⟨M₁, M₂, [], 1, 1, ?_, ?_, ?_, ?_, ?_⟩
  · exact ⟨0, by simp [modelHistories, consistentHistoriesJoint_nil, M₁]⟩
  · exact ⟨1, Set.mem_singleton 1, rfl, Set.mem_singleton 1⟩
  · simp [modelHistories, consistentHistoriesJoint_nil, M₂]
  · intro hu
    rcases mem_proj.mp hu with ⟨h, hh, huq⟩
    simp only [modelHistories, consistentHistoriesJoint_nil, M₁, Set.mem_singleton_iff] at hh
    subst hh
    simp only [PublicModel.personUnits, M₁, r2u, Set.mem_iUnion, Set.mem_singleton_iff,
      exists_prop, exists_eq_left] at huq
    exact absurd huq (by decide)
  · exact robustOuterUnits_truth_inclusion (MStar := M₂) (Or.inr rfl)
      (Set.mem_singleton 1) (by simp) ⟨1, Set.mem_singleton 1, rfl, Set.mem_singleton 1⟩

/-- [New Counterexample / Witness] **False Evidence Destroys Model Falsification**:
    When a single evidence item `eBad` is false for `h*`, `consistentModels ℳ [eBad]`
    falsely eliminates the true model `M*` and leaves `robustOuterUnits` missing `u*`. -/
theorem counterexample_false_evidence_falsifies_true_model :
    ∃ (MStar : PublicModel (Fin 2) (Fin 2) (Fin 2)) (eBad : EvidenceProp (Fin 2))
      (hStar uStar : Fin 2),
      hStar ∈ MStar.modelSpace ∧
      MStar.twoStageCoversTruth 0 hStar uStar ∧
      MStar ∉ consistentModels ({MStar} : Set _) [eBad] ∧
      uStar ∉ robustOuterUnits ({MStar} : Set _) [eBad] 0 := by
  let r2u : Fin 2 → Time → PartialUnitImage (Fin 2) := fun r _ =>
    { known := {r}, hasUnresolved := false }
  let MStar : PublicModel (Fin 2) (Fin 2) (Fin 2) :=
    { modelSpace := {0}, personRegion := fun h _ => {h}, deviceRegion := fun h _ => {h},
      regionToUnits := r2u }
  let eBad : EvidenceProp (Fin 2) :=
    { id := 1, obsTime := 0, receiptTime := 0, targetKind := .person,
      visibility := .public_, state := .confirmed, role := .jointRequirement,
      ancestry := ⟨1, 1⟩, satisfies := {1} }
  have hempty : modelHistories MStar [eBad] = ∅ := by
    ext h
    simp only [modelHistories, consistentHistoriesJoint_cons, consistentHistoriesJoint_nil,
      MStar, eBad, Set.mem_inter_iff, Set.mem_singleton_iff, Set.mem_empty_iff_false, iff_false,
      not_and]
    rintro rfl
    decide
  refine ⟨MStar, eBad, 0, 0, Set.mem_singleton 0, ⟨0, Set.mem_singleton 0, rfl, Set.mem_singleton 0⟩,
    ?_, ?_⟩
  · simp [consistentModels, hempty]
  · simp [robustOuterUnits, modelOuterUnits, hempty, proj_empty]

/-- [New Counterexample / Witness] **Open-World Boundary (`M* ∉ ℳ`)**:
    Even with zero false evidence (`E = []`), if the true world model `M*` is omitted from
    the model family `ℳ`, `robustOuterUnits ℳ [] 0` excludes `u*`. This formalizes the
    fundamental limit: multi-model robustness strictly requires model-family coverage. -/
theorem counterexample_open_world_outside_family :
    ∃ (ℳ : Set (PublicModel (Fin 2) (Fin 2) (Fin 2)))
      (MStar : PublicModel (Fin 2) (Fin 2) (Fin 2)) (hStar uStar : Fin 2),
      MStar ∉ ℳ ∧
      hStar ∈ MStar.modelSpace ∧
      MStar.twoStageCoversTruth 0 hStar uStar ∧
      uStar ∉ robustOuterUnits ℳ [] 0 := by
  let r2u : Fin 2 → Time → PartialUnitImage (Fin 2) := fun r _ =>
    { known := {r}, hasUnresolved := false }
  let M₁ : PublicModel (Fin 2) (Fin 2) (Fin 2) :=
    { modelSpace := {0}, personRegion := fun h _ => {h}, deviceRegion := fun h _ => {h},
      regionToUnits := r2u }
  let MStar : PublicModel (Fin 2) (Fin 2) (Fin 2) :=
    { modelSpace := {1}, personRegion := fun h _ => {h}, deviceRegion := fun h _ => {h},
      regionToUnits := r2u }
  refine ⟨{M₁}, MStar, 1, 1, ?_, Set.mem_singleton 1,
    ⟨1, Set.mem_singleton 1, rfl, Set.mem_singleton 1⟩, ?_⟩
  · intro h
    rw [Set.mem_singleton_iff] at h
    have : (1 : Fin 2) ∈ MStar.modelSpace := Set.mem_singleton 1
    rw [h] at this
    exact absurd this (by decide)
  · intro hu
    rcases Set.mem_iUnion₂.mp hu with ⟨M, hM, huM⟩
    rw [Set.mem_singleton_iff] at hM
    subst hM
    rcases mem_proj.mp huM with ⟨h, hh, huq⟩
    simp only [modelHistories, consistentHistoriesJoint_nil, M₁, Set.mem_singleton_iff] at hh
    subst hh
    simp only [PublicModel.personUnits, M₁, r2u, Set.mem_iUnion, Set.mem_singleton_iff,
      exists_prop, exists_eq_left] at huq
    exact absurd huq (by decide)

end FootprintWeftMath.Advanced.ThemeB
