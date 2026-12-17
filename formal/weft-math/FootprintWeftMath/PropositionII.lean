import FootprintWeftMath.Basic

/-!
# Proposition II-1: Conditional Safe Candidate Reduction by Additional Evidence

Formalization and critical mathematical audit of Section 3
("命題II：追加証拠による安全な縮約は条件付き") of `docs/weft-mathematical-foundations.md`.

## Structure
- **Part A (General Theorems)**: Universally quantified over arbitrary types `Ω`, `R`, `U`
  and arbitrary fixed models `M`. Covers:
  1. Consistent history inclusion (`H_M(E ∧ e) = H_M(E) ∩ S_M(e) ⊆ H_M(E)`).
  2. Unit projection inclusion (`C*_t(E ∧ e) ⊆ C*_t(E)`).
  3. Conditional truth inclusion (`h* ∈ H_M(E) ∧ h* ∈ S_M(e) ∧ u* ∈ q_t(h*) → u* ∈ C*_t(E ∧ e)`),
     with explicit non-vacuity (`(H_M(E ∧ e)).Nonempty`).
  4. Two-stage completeness (`R_t(h*)` + `regionToUnits`) truth inclusion.
  5. Sufficient condition for a conservative outer approximation `C_alg` to contain truth
     (`C*_t(E ∧ e) ⊆ C_alg → u* ∈ C_alg`).
  6. Vacuity / contradiction hazard (`H_M = ∅ → C*_t = ∅`).
- **Part B (Counterexamples when dropping assumptions)**: Concrete finite witnesses, strictly
  distinguished from general theorems, showing failure when each assumption is dropped:
  1. False evidence (`h* ∉ S_M(e)`) excludes true unit `u*`.
  2. Model expansion (`Ω_{M₁} ⊂ Ω_{M₂}`) breaks monotonicity.
  3. Conservative `C_alg` need not shrink, and unsafe `C_alg` (`C* ⊈ C_alg`) excludes `u*`.
  4. Partial unit mapping (`known = ∅`, `hasUnresolved = true`) does NOT mean zero search space.
  5. Reduction in `|H|` and `|R|` does NOT imply reduction in `|C*|`.
-/

namespace FootprintWeftMath.PropositionII

open FootprintWeftMath

/-! ## Part A: General Theorems -/

/-- **Prop II-1 (a): Consistent history set inclusion.**
    Under a fixed `modelSpace` (`Ω_M`), conjoining an additional `JointRequirement`
    proposition `e` yields `H_M(E ∧ e) = H_M(E) ∩ S_M(e) ⊆ H_M(E)`. -/
theorem propII_1_history_eq {Ω : Type*} (modelSpace : Set Ω)
    (E : List (EvidenceProp Ω)) (e : EvidenceProp Ω) :
    consistentHistoriesJoint modelSpace (e :: E) =
      consistentHistoriesJoint modelSpace E ∩ e.satisfies :=
  consistentHistoriesJoint_cons modelSpace e E

theorem propII_1_history_inclusion {Ω : Type*} (modelSpace : Set Ω)
    (E : List (EvidenceProp Ω)) (e : EvidenceProp Ω) :
    consistentHistoriesJoint modelSpace (e :: E) ⊆
      consistentHistoriesJoint modelSpace E := by
  rw [propII_1_history_eq]
  exact Set.inter_subset_left

/-- **Prop II-1 (b): Unit projection inclusion.**
    For any fixed unit projection `q : Ω → Set U`,
    `C*_t(E ∧ e) ⊆ C*_t(E)`. -/
theorem propII_1_unit_projection_inclusion {Ω U : Type*}
    (modelSpace : Set Ω) (q : Ω → Set U)
    (E : List (EvidenceProp Ω)) (e : EvidenceProp Ω) :
    idealOuterUnits q (consistentHistoriesJoint modelSpace (e :: E)) ⊆
      idealOuterUnits q (consistentHistoriesJoint modelSpace E) :=
  proj_mono (propII_1_history_inclusion modelSpace E e)

/-- **Prop II-1 (c): Non-vacuity under truth consistency.**
    If the true history `h*` lies in `H_M(E)` and satisfies `e`, then `H_M(E ∧ e)`
    is explicitly nonempty (ruling out vacuous truth from `H_M(E ∧ e) = ∅`). -/
theorem propII_1_nonvacuous_history {Ω : Type*}
    (modelSpace : Set Ω) (E : List (EvidenceProp Ω)) (e : EvidenceProp Ω)
    (hStar : Ω)
    (hhE : hStar ∈ consistentHistoriesJoint modelSpace E)
    (hhe : hStar ∈ e.satisfies) :
    (consistentHistoriesJoint modelSpace (e :: E)).Nonempty := by
  refine ⟨hStar, ?_⟩
  rw [propII_1_history_eq]
  exact ⟨hhE, hhe⟩

/-- **Prop II-1 (c'): Conditional truth inclusion in `C*_t(E ∧ e)`.**
    If `h* ∈ H_M(E)`, `h* ∈ S_M(e)`, and `u* ∈ q_t(h*)`, then `u* ∈ C*_t(E ∧ e)`.
    Every hypothesis is explicit: model closure (`h* ∈ Ω_M`, via `h* ∈ H_M(E)`),
    evidence soundness (`h* ∈ S_M(e)`), and projection coverage (`u* ∈ q_t(h*)`). -/
theorem propII_1_conditional_truth_inclusion {Ω U : Type*}
    (modelSpace : Set Ω) (q : Ω → Set U)
    (E : List (EvidenceProp Ω)) (e : EvidenceProp Ω)
    (hStar : Ω) (uStar : U)
    (hhE : hStar ∈ consistentHistoriesJoint modelSpace E)
    (hhe : hStar ∈ e.satisfies)
    (hu : uStar ∈ q hStar) :
    uStar ∈ idealOuterUnits q (consistentHistoriesJoint modelSpace (e :: E)) := by
  rw [mem_proj]
  refine ⟨hStar, ?_, hu⟩
  rw [propII_1_history_eq]
  exact ⟨hhE, hhe⟩

/-- **Prop II-1 (c''): Two-stage completeness (Region + Unit mapping) truth inclusion.**
    Explicitly separates `h* ↦ R_t(h*)` and `r* ↦ regionToUnits(r*, t)` completeness
    (F20 boundary), surfacing that both layers are needed for `u* ∈ C*_t(E ∧ e)`. -/
theorem propII_1_two_stage_truth_inclusion {Ω R U : Type*}
    (M : PublicModel Ω R U) (t : Time)
    (E : List (EvidenceProp Ω)) (e : EvidenceProp Ω)
    (hStar : Ω) (uStar : U)
    (hhE : hStar ∈ consistentHistoriesJoint M.modelSpace E)
    (hhe : hStar ∈ e.satisfies)
    (hcov : M.twoStageCoversTruth t hStar uStar) :
    uStar ∈ idealOuterUnits (M.personUnits t) (consistentHistoriesJoint M.modelSpace (e :: E)) :=
  propII_1_conditional_truth_inclusion M.modelSpace (M.personUnits t) E e hStar uStar hhE hhe
    (M.mem_personUnits_of_twoStageCoversTruth hcov)

/-- **Prop II-1 (d): Sufficient condition for conservative outer approximation `C_alg`.**
    If an implementation returns an outer approximation `C_alg` satisfying
    `C*_t(E ∧ e) ⊆ C_alg`, then under the same in-model truth hypotheses, `u* ∈ C_alg`.
    Note: this does NOT prove that `C_alg` is monotone in `E` or that `C_alg` shrinks! -/
theorem propII_1_conservative_approx_truth_inclusion {Ω U : Type*}
    (modelSpace : Set Ω) (q : Ω → Set U)
    (E : List (EvidenceProp Ω)) (e : EvidenceProp Ω)
    (C_alg : Set U) (hStar : Ω) (uStar : U)
    (houter : idealOuterUnits q (consistentHistoriesJoint modelSpace (e :: E)) ⊆ C_alg)
    (hhE : hStar ∈ consistentHistoriesJoint modelSpace E)
    (hhe : hStar ∈ e.satisfies)
    (hu : uStar ∈ q hStar) :
    uStar ∈ C_alg :=
  houter (propII_1_conditional_truth_inclusion modelSpace q E e hStar uStar hhE hhe hu)

/-- **Vacuity / Contradiction Hazard.**
    When `H_M(E) = ∅` (contradiction or model mismatch), `C*_t` is `∅`, which vacuously
    satisfies `∅ ⊆ C*_t(E')` for any `E'`. Hence subset monotonicity alone is NEVER
    sufficient for safety without non-vacuity / truth inclusion. -/
theorem propII_1_empty_history_gives_empty_outer {Ω U : Type*} (q : Ω → Set U) :
    idealOuterUnits q (∅ : Set Ω) = ∅ :=
  proj_empty q

/-! ## Part B: Concrete Finite Counterexamples (Dropping Each Assumption) -/

/-- Two-element history type for Counterexamples 1–3. -/
inductive TwoHist where
  | hA
  | hB
  deriving DecidableEq, Repr

/-- Two-element confirmation unit type for Counterexamples 1–4. -/
inductive TwoUnit where
  | uA
  | uB
  deriving DecidableEq, Repr

/-- Simple unit map `q(hA) = {uA}`, `q(hB) = {uB}`. -/
def qTwo : TwoHist → Set TwoUnit
  | .hA => {.uA}
  | .hB => {.uB}

/-- Helper to construct a public confirmed `JointRequirement` evidence proposition. -/
def mkJointProp {Ω : Type*} (id : Nat) (obsT recT : Time) (S : Set Ω) : EvidenceProp Ω where
  id := id
  obsTime := obsT
  receiptTime := recT
  targetKind := .person
  visibility := .public_
  state := .confirmed
  role := .jointRequirement
  ancestry := ⟨id, id⟩
  satisfies := S

/-- False evidence proposition for Counterexample II-CE1. -/
def eBadTwoHist : EvidenceProp TwoHist := mkJointProp 1 1 1 {.hA}

/-- **Counterexample II-CE1 (False evidence excludes truth).**
    `Ω_M = {hA, hB}`, truth `h* = hB`, `u* = uB`, but false evidence `eBadTwoHist` declares
    `S(eBadTwoHist) = {hA}`. Monotonicity `C*(e_bad) ⊆ C*(∅)` holds, yet `uB ∉ C*(e_bad)`. -/
theorem counterexample_false_evidence_excludes_truth :
    (TwoHist.hB ∈ consistentHistoriesJoint Set.univ ([] : List (EvidenceProp TwoHist))) ∧
    (TwoUnit.uB ∈ qTwo .hB) ∧
    (idealOuterUnits qTwo (consistentHistoriesJoint Set.univ [eBadTwoHist]) ⊆
      idealOuterUnits qTwo (consistentHistoriesJoint Set.univ [])) ∧
    (TwoUnit.uB ∉ idealOuterUnits qTwo (consistentHistoriesJoint Set.univ [eBadTwoHist])) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · rw [consistentHistoriesJoint_nil]; trivial
  · simp [qTwo]
  · exact propII_1_unit_projection_inclusion Set.univ qTwo [] eBadTwoHist
  · intro hmem
    rw [mem_proj] at hmem
    rcases hmem with ⟨h, hh, hu⟩
    rw [consistentHistoriesJoint_cons, consistentHistoriesJoint_nil] at hh
    have hhA : h = .hA := hh.2
    subst hhA
    simp [qTwo] at hu

/-- **Counterexample II-CE2 (Model expansion breaks monotonicity).**
    `Ω_{M₁} = {hA}` yields `C*_{M₁} = {uA}`; expanding the model to `Ω_{M₂} = {hA, hB}`
    yields `C*_{M₂} = {uA, uB}`, so `C*_{M₂} ⊈ C*_{M₁}`. -/
theorem counterexample_model_expansion_breaks_monotonicity :
    let M1 : Set TwoHist := {.hA}
    let M2 : Set TwoHist := Set.univ
    let C1 := idealOuterUnits qTwo (consistentHistoriesJoint M1 [])
    let C2 := idealOuterUnits qTwo (consistentHistoriesJoint M2 [])
    ¬ (C2 ⊆ C1) := by
  dsimp only
  intro hsub
  have huB2 : TwoUnit.uB ∈ idealOuterUnits qTwo (consistentHistoriesJoint Set.univ []) := by
    rw [consistentHistoriesJoint_nil, mem_proj]
    exact ⟨.hB, trivial, by simp [qTwo]⟩
  have huB1 := hsub huB2
  rw [consistentHistoriesJoint_nil, mem_proj] at huB1
  rcases huB1 with ⟨h, hh, hu⟩
  have hhA : h = .hA := hh
  subst hhA
  simp [qTwo] at hu

/-- **Counterexample II-CE3a (Conservative `C_alg` need not shrink when `C*` shrinks).**
    Even when `C*(E ∧ e) = {uA} ⊂ {uA, uB} = C*(E)`, a conservative approximation
    `C_alg = {uA, uB}` satisfies `C* ⊆ C_alg` without shrinking. -/
theorem counterexample_conservative_approx_not_shrinking :
    let eA : EvidenceProp TwoHist := mkJointProp 1 1 1 {.hA}
    let C0 := idealOuterUnits qTwo (consistentHistoriesJoint Set.univ [])
    let C1 := idealOuterUnits qTwo (consistentHistoriesJoint Set.univ [eA])
    let C_alg : Set TwoUnit := {.uA, .uB}
    (C1 ⊆ C_alg) ∧ (TwoUnit.uB ∈ C0) ∧ (TwoUnit.uB ∉ C1) ∧ (TwoUnit.uB ∈ C_alg) := by
  dsimp only
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro u hu
    rw [mem_proj] at hu
    rcases hu with ⟨h, hh, hqu⟩
    rw [consistentHistoriesJoint_cons, consistentHistoriesJoint_nil] at hh
    have hhA : h = .hA := hh.2
    subst hhA
    simp [qTwo] at hqu
    subst hqu
    simp
  · rw [consistentHistoriesJoint_nil, mem_proj]
    exact ⟨.hB, trivial, by simp [qTwo]⟩
  · intro hu
    rw [mem_proj] at hu
    rcases hu with ⟨h, hh, hqu⟩
    rw [consistentHistoriesJoint_cons, consistentHistoriesJoint_nil] at hh
    have hhA : h = .hA := hh.2
    subst hhA
    simp [qTwo] at hqu
  · simp

/-- **Counterexample II-CE3b (Unsafe hard exclusion breaks `C* ⊆ C_alg` and excludes truth).** -/
theorem counterexample_unsafe_approx_excludes_truth :
    let C0 := idealOuterUnits qTwo (consistentHistoriesJoint Set.univ [])
    let C_alg_unsafe : Set TwoUnit := {.uA}
    (TwoUnit.uB ∈ C0) ∧ ¬ (C0 ⊆ C_alg_unsafe) ∧ (TwoUnit.uB ∉ C_alg_unsafe) := by
  dsimp only
  have huB : TwoUnit.uB ∈ idealOuterUnits qTwo (consistentHistoriesJoint Set.univ []) := by
    rw [consistentHistoriesJoint_nil, mem_proj]
    exact ⟨.hB, trivial, by simp [qTwo]⟩
  refine ⟨huB, ?_, ?_⟩
  · intro hsub
    have := hsub huB
    simp at this
  · simp

/-- **Counterexample II-CE4 (Partial unit mapping: `known = ∅` does NOT mean zero search space).**
    A single region `rUnmapped` has `regionToUnits = ⟨∅, true⟩` (unresolved).
    Then `personUnits` (`known`) is `∅`, yet `hasUnresolved = true` and `twoStageCoversTruth`
    fails — illustrating F20's boundary that empty known units ≠ zero search targets. -/
theorem counterexample_partial_mapping_empty_known_not_zero_search :
    let M : PublicModel TwoHist Unit TwoUnit := {
      modelSpace := Set.univ
      personRegion := fun _ _ => {()}
      deviceRegion := fun _ _ => ∅
      regionToUnits := fun _ _ => ⟨∅, true⟩
    }
    (idealOuterUnits (M.personUnits 0) (consistentHistoriesJoint M.modelSpace []) = ∅) ∧
    ((M.regionToUnits () 0).hasUnresolved = true) ∧
    (¬ M.twoStageCoversTruth 0 .hA .uA) := by
  refine ⟨?_, rfl, ?_⟩
  · ext u
    simp [idealOuterUnits, proj, PublicModel.personUnits]
  · rintro ⟨_, _, hcomp, _⟩
    simp [PartialUnitImage.isComplete] at hcomp

/-- Two-element region type for Counterexample 5. -/
inductive TwoRegion where
  | r1
  | r2
  deriving DecidableEq, Repr

/-- **Counterexample II-CE5 (`|H|` and `|R|` shrink while `|C*|` is unchanged).**
    Two histories `hA, hB` occupy distinct regions `r1, r2`, both mapping to the SAME
    confirmation unit `uA` (many-to-one mapping). Adding `eA` shrinks both `H` (`2 → 1`)
    and `R` (`2 → 1`), while `C*` remains `{uA}` (`1 → 1`). -/
theorem counterexample_history_and_region_shrink_unit_unchanged :
    let M : PublicModel TwoHist TwoRegion TwoUnit := {
      modelSpace := Set.univ
      personRegion := fun h _ => match h with | .hA => {.r1} | .hB => {.r2}
      deviceRegion := fun _ _ => ∅
      regionToUnits := fun _ _ => ⟨{.uA}, false⟩
    }
    let eA : EvidenceProp TwoHist := mkJointProp 1 1 1 {.hA}
    let H0 := consistentHistoriesJoint M.modelSpace []
    let H1 := consistentHistoriesJoint M.modelSpace [eA]
    let R0 := proj (fun h => M.personRegion h 0) H0
    let R1 := proj (fun h => M.personRegion h 0) H1
    let C0 := idealOuterUnits (M.personUnits 0) H0
    let C1 := idealOuterUnits (M.personUnits 0) H1
    (TwoHist.hB ∈ H0 ∧ TwoHist.hB ∉ H1) ∧
    (TwoRegion.r2 ∈ R0 ∧ TwoRegion.r2 ∉ R1) ∧
    (C0 = {.uA} ∧ C1 = {.uA}) := by
  dsimp only
  refine ⟨⟨?_, ?_⟩, ⟨?_, ?_⟩, ⟨?_, ?_⟩⟩
  · rw [consistentHistoriesJoint_nil]; trivial
  · rw [consistentHistoriesJoint_cons, consistentHistoriesJoint_nil]
    rintro ⟨_, h⟩
    cases h
  · rw [consistentHistoriesJoint_nil, mem_proj]
    exact ⟨.hB, trivial, by simp⟩
  · intro hr2
    rw [mem_proj] at hr2
    rcases hr2 with ⟨h, hh, hmr⟩
    rw [consistentHistoriesJoint_cons, consistentHistoriesJoint_nil] at hh
    have hhA : h = .hA := hh.2
    subst hhA
    simp at hmr
  · rw [consistentHistoriesJoint_nil]
    ext u
    simp only [idealOuterUnits, mem_proj, PublicModel.personUnits, Set.mem_univ, true_and,
      Set.mem_iUnion, Set.mem_singleton_iff]
    constructor
    · rintro ⟨h, r, _, hu⟩; exact hu
    · intro hu; exact ⟨.hA, .r1, by simp, hu⟩
  · rw [consistentHistoriesJoint_cons, consistentHistoriesJoint_nil]
    ext u
    simp only [idealOuterUnits, mem_proj, PublicModel.personUnits, mkJointProp,
      Set.mem_inter_iff, Set.mem_univ, true_and, Set.mem_iUnion, Set.mem_singleton_iff]
    constructor
    · rintro ⟨h, _, r, _, hu⟩; exact hu
    · intro hu; exact ⟨.hA, rfl, .r1, by simp, hu⟩

end FootprintWeftMath.PropositionII
