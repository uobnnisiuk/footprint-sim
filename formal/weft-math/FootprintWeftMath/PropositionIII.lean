import FootprintWeftMath.Basic

/-!
# Proposition III: Weft Complementarity, Projection Order, Non-Submodularity, and Idempotence

Formalization and critical mathematical audit of Section 4
("命題III：一件ずつ価値が0でも、組合せで縮約が生じる") of
`docs/weft-mathematical-foundations.md`.

## Structure
- **Part A (General Theorems)**: Universally quantified over arbitrary types `Ω`, `U`:
  1. `propIII_projection_inter_subset`: `proj q (A ∩ B) ⊆ proj q A ∩ proj q B` for ALL
     `q : Ω → Set U` and ALL `A, B : Set Ω`.
  2. `propIII_idempotent_same_prop`: Conjoining a duplicate copy `e'` with `e'.satisfies = e.satisfies`
     leaves both `H_M` and `C*_t` unchanged (`S ∩ S = S`).
  3. `propIII_alternative_superset_of_joint`: `S₁ ∩ S₂ ⊆ S₁ ∪ S₂` and
     `proj q (S₁ ∩ S₂) ⊆ proj q (S₁ ∪ S₂)`.
  4. `propIII_unknown_branch_alternative_nonrestricting`: Per F14, an `Alternative` group
     with an unknown/unavailable branch evaluates to `Set.univ` (non-restricting); dropping
     the unknown branch is unsound (see Counterexample III-CE3).
- **Part B (Concrete Finite Witnesses & Counterexamples)**:
  1. `witness_complementarity_4hist_2unit`: Exact 4-history / 2-unit table from Section 4:
     - `|C*(∅)| = 2`, `|C*({e₁})| = 2`, `|C*({e₂})| = 2`, `|C*({e₁, e₂})| = 1`, with `h₁` preserved.
     - Individual marginal values `V({e₁}) = 0`, `V({e₂}) = 0`, combined `V({e₁, e₂}) = 1`.
  2. `witness_projection_order_strict_subset`:
     `proj q (S(e₁) ∩ S(e₂)) = {U1} ⊂neq {U1, U2} = proj q (S(e₁)) ∩ proj q (S(e₂))`.
  3. `counterexample_value_not_submodular`: `V(A) = |C*(∅)| - |C*(A)|` is NOT submodular
     (`V({e₁, e₂}) - V({e₁}) = 1 > 0 = V({e₂}) - V(∅)`).
  4. `counterexample_value_not_supermodular`: Additional researcher finding — `V(A)` is
     NOT supermodular in general either (`V({e₁}) = 1, V({e₂}) = 1, V({e₁, e₂}) = 1`, so
     `V({e₁, e₂}) - V({e₁}) = 0 < 1 = V({e₂}) - V(∅)`).
  5. `counterexample_alternative_role_no_reduction`: With `Alternative` (`S(e₁) ∪ S(e₂)`),
     projected units remain `{U1, U2}`; forcing AND on alternatives produces false reduction.
  6. `counterexample_alternative_unknown_branch_unsafe_drop`: Dropping an unknown branch
     from an `Alternative` can falsely exclude true history `h*`.
  7. `witness_same_source_distinct_joint_valid`: Two distinct valid `JointRequirement`
     propositions sharing `sourceGroupId = 7` validly reduce `C*` to `{U1}` while distinct
     source-group count remains `1` (F14 separation of source ancestry vs logical role).
-/

namespace FootprintWeftMath.PropositionIII

open FootprintWeftMath

/-! ## Part A: General Theorems -/

/-- **Prop III (General 1): Projection-order general inclusion.**
    Projecting after intersecting histories is always a subset of intersecting after
    projecting each history set separately:
    `proj q (A ∩ B) ⊆ proj q A ∩ proj q B`. -/
theorem propIII_projection_inter_subset {Ω U : Type*}
    (q : Ω → Set U) (A B : Set Ω) :
    proj q (A ∩ B) ⊆ proj q A ∩ proj q B := by
  intro u hu
  rw [mem_proj] at hu
  rcases hu with ⟨h, ⟨hA, hB⟩, huq⟩
  exact ⟨mem_proj.mpr ⟨h, hA, huq⟩, mem_proj.mpr ⟨h, hB, huq⟩⟩

/-- **Prop III (General 2a): Idempotence of duplicate / equivalent propositions on `H_M`.**
    If `e'` represents the same proposition as `e` (`e'.satisfies = e.satisfies`),
    conjoining `e'` adds zero restriction to `H_M`. -/
theorem propIII_idempotent_history {Ω : Type*}
    (modelSpace : Set Ω) (E : List (EvidenceProp Ω))
    (e e' : EvidenceProp Ω) (heq : e'.satisfies = e.satisfies) :
    consistentHistoriesJoint modelSpace (e' :: e :: E) =
      consistentHistoriesJoint modelSpace (e :: E) := by
  rw [consistentHistoriesJoint_cons, consistentHistoriesJoint_cons, heq]
  ext h
  simp only [Set.mem_inter_iff]
  tauto

/-- **Prop III (General 2b): Idempotence of duplicate / equivalent propositions on `C*_t`.** -/
theorem propIII_idempotent_units {Ω U : Type*}
    (modelSpace : Set Ω) (q : Ω → Set U) (E : List (EvidenceProp Ω))
    (e e' : EvidenceProp Ω) (heq : e'.satisfies = e.satisfies) :
    idealOuterUnits q (consistentHistoriesJoint modelSpace (e' :: e :: E)) =
      idealOuterUnits q (consistentHistoriesJoint modelSpace (e :: E)) := by
  rw [propIII_idempotent_history modelSpace E e e' heq]

/-- **Prop III (General 3): `JointRequirement` (`∩`) is always a subset of `Alternative` (`∪`).** -/
theorem propIII_joint_subset_alternative {Ω U : Type*}
    (q : Ω → Set U) (S₁ S₂ : Set Ω) :
    proj q (S₁ ∩ S₂) ⊆ proj q (S₁ ∪ S₂) :=
  proj_mono (Set.inter_subset_left.trans Set.subset_union_left)

/-- **Prop III (General 4): Unknown branch in an `Alternative` group is conservatively `Set.univ`.** -/
theorem propIII_unknown_branch_alternative_nonrestricting {Ω : Type*}
    (branches : List (Set Ω)) :
    (LogicalGroup.alternative branches true).eval = Set.univ :=
  rfl

/-! ## Part B: Concrete 4-History / 2-Unit Witness & Counterexamples -/

/-- The 4 histories `{h1, h2, h3, h4}` from Section 4 of `weft-mathematical-foundations.md`. -/
inductive Hist4 where
  | h1
  | h2
  | h3
  | h4
  deriving DecidableEq, Repr

/-- The 2 confirmation units `{U1, U2}` from Section 4. -/
inductive Unit2 where
  | u1
  | u2
  deriving DecidableEq, Repr

/-- Finite projection `q4_fin`: `q(h1) = q(h2) = {u1}`, `q(h3) = q(h4) = {u2}`. -/
def q4Fin : Hist4 → Finset Unit2
  | .h1 => {.u1}
  | .h2 => {.u1}
  | .h3 => {.u2}
  | .h4 => {.u2}

/-- Set-valued version `q4 : Hist4 → Set Unit2` matching `q4Fin`. -/
def q4 (h : Hist4) : Set Unit2 := (q4Fin h : Set Unit2)

/-- Finite projection of a `Finset Hist4` to `Finset Unit2`. -/
def projFin (H : Finset Hist4) : Finset Unit2 :=
  H.biUnion q4Fin

/-- All 4 histories as a `Finset`. -/
def allHist4 : Finset Hist4 := {.h1, .h2, .h3, .h4}

/-- Satisfaction sets of `e₁` and `e₂` as `Finset Hist4` (`S(e₁) = {h1, h3}`, `S(e₂) = {h1, h4}`). -/
def S_e1_fin : Finset Hist4 := {.h1, .h3}
def S_e2_fin : Finset Hist4 := {.h1, .h4}

/-- Set-valued versions of `S(e₁)` and `S(e₂)`. -/
def S_e1 : Set Hist4 := (S_e1_fin : Set Hist4)
def S_e2 : Set Hist4 := (S_e2_fin : Set Hist4)

/-- Index of the two propositions `e₁`, `e₂`. -/
inductive PropIdx where
  | e1
  | e2
  deriving DecidableEq, Repr

/-- Consistent histories for a subset `A : Finset PropIdx` under `JointRequirement` semantics. -/
def H_of (A : Finset PropIdx) : Finset Hist4 :=
  let H1 := if PropIdx.e1 ∈ A then allHist4 ∩ S_e1_fin else allHist4
  if PropIdx.e2 ∈ A then H1 ∩ S_e2_fin else H1

/-- Projected outer unit set `C*(A)` for `A : Finset PropIdx`. -/
def C_of (A : Finset PropIdx) : Finset Unit2 :=
  projFin (H_of A)

/-- Information value `V(A) = |C*(∅)| - |C*(A)|` (finite cardinality reduction). -/
def V_of (A : Finset PropIdx) : Nat :=
  (C_of ∅).card - (C_of A).card

/-- **Witness III-W1 (Complementarity in the 4-history / 2-unit table).**
    - `H(∅) = {h1, h2, h3, h4}`, `C*(∅) = {u1, u2}` (`card = 2`)
    - `H({e1}) = {h1, h3}`, `C*({e1}) = {u1, u2}` (`card = 2`, `V = 0`)
    - `H({e2}) = {h1, h4}`, `C*({e2}) = {u1, u2}` (`card = 2`, `V = 0`)
    - `H({e1, e2}) = {h1}`, `C*({e1, e2}) = {u1}` (`card = 1`, `V = 1`)
    - Truth `h* = h1` and `u* = u1` are preserved in `H({e1, e2})` and `C*({e1, e2})`. -/
theorem witness_complementarity_4hist_2unit :
    (C_of ∅ = {.u1, .u2}) ∧
    (C_of {.e1} = {.u1, .u2}) ∧
    (C_of {.e2} = {.u1, .u2}) ∧
    (C_of {.e1, .e2} = {.u1}) ∧
    (V_of {.e1} = 0) ∧
    (V_of {.e2} = 0) ∧
    (V_of {.e1, .e2} = 1) ∧
    (Hist4.h1 ∈ H_of {.e1, .e2}) ∧
    (Unit2.u1 ∈ C_of {.e1, .e2}) := by
  decide

/-- **Witness III-W2 (Strict inequality for projection order: non-commutativity).**
    `proj q4 (S(e1) ∩ S(e2)) = {u1}` is a STRICT subset of
    `proj q4 (S(e1)) ∩ proj q4 (S(e2)) = {u1, u2}` (`u2` is in the latter but not the former). -/
theorem witness_projection_order_strict_subset :
    (projFin (S_e1_fin ∩ S_e2_fin) = {.u1}) ∧
    (projFin S_e1_fin ∩ projFin S_e2_fin = {.u1, .u2}) ∧
    (projFin (S_e1_fin ∩ S_e2_fin) ≠ projFin S_e1_fin ∩ projFin S_e2_fin) ∧
    (proj q4 (S_e1 ∩ S_e2) ⊂ proj q4 S_e1 ∩ proj q4 S_e2) := by
  refine ⟨by decide, by decide, by decide, ?_⟩
  refine ⟨propIII_projection_inter_subset q4 S_e1 S_e2, ?_⟩
  intro hsub
  have hu2_rhs : Unit2.u2 ∈ proj q4 S_e1 ∩ proj q4 S_e2 := by
    constructor
    · rw [mem_proj]
      exact ⟨.h3, by simp [S_e1, S_e1_fin], by simp [q4, q4Fin]⟩
    · rw [mem_proj]
      exact ⟨.h4, by simp [S_e2, S_e2_fin], by simp [q4, q4Fin]⟩
  have hu2_lhs := hsub hu2_rhs
  rw [mem_proj] at hu2_lhs
  rcases hu2_lhs with ⟨h, ⟨h1, h2⟩, hu2⟩
  simp [S_e1, S_e1_fin, S_e2, S_e2_fin] at h1 h2
  rcases h1 with rfl | rfl
  · simp [q4, q4Fin] at hu2
  · rcases h2 with h | h <;> cases h

/-- **Counterexample III-CE1 (Information value `V` is NOT submodular).**
    Submodularity requires `V(A ∪ {x}) - V(A) ≥ V(B ∪ {x}) - V(B)` for `A ⊆ B`.
    Here `∅ ⊆ {e1}`, yet `V({e1, e2}) - V({e1}) = 1 > 0 = V({e2}) - V(∅)`. -/
theorem counterexample_value_not_submodular :
    (V_of {.e2} - V_of ∅ < V_of {.e1, .e2} - V_of {.e1}) ∧
    (V_of {.e1} + V_of {.e2} < V_of ∅ + V_of {.e1, .e2}) := by
  decide

/-- **Counterexample III-CE2 (Additional researcher finding: `V` is NOT supermodular either).**
    When `e1'` and `e2'` both independently restrict to `{h1, h2}` (redundant constraints
    both yielding `{u1}`), `V({e1'}) = 1`, `V({e2'}) = 1`, and `V({e1', e2'}) = 1`, so
    `V({e1', e2'}) - V({e1'}) = 0 < 1 = V({e2'}) - V(∅)`.
    Thus `V` is neither submodular nor supermodular in general. -/
def H_redundant (A : Finset PropIdx) : Finset Hist4 :=
  let S_red : Finset Hist4 := {.h1, .h2}
  let H1 := if PropIdx.e1 ∈ A then allHist4 ∩ S_red else allHist4
  if PropIdx.e2 ∈ A then H1 ∩ S_red else H1

def V_redundant (A : Finset PropIdx) : Nat :=
  (projFin (H_redundant ∅)).card - (projFin (H_redundant A)).card

theorem counterexample_value_not_supermodular :
    (V_redundant {.e1} = 1) ∧
    (V_redundant {.e2} = 1) ∧
    (V_redundant {.e1, .e2} = 1) ∧
    (V_redundant {.e1, .e2} - V_redundant {.e1} < V_redundant {.e2} - V_redundant ∅) := by
  decide

/-- **Counterexample III-CE3 (`Alternative` role yields no reduction).**
    If `e₁, e₂` are `Alternative` (`S(e₁) ∪ S(e₂) = {h1, h3, h4}`), the projected unit
    set remains `{u1, u2}`; silently converting `Alternative` to `JointRequirement`
    produces a false reduction. -/
theorem counterexample_alternative_role_no_reduction :
    (S_e1_fin ∪ S_e2_fin = {.h1, .h3, .h4}) ∧
    (projFin (S_e1_fin ∪ S_e2_fin) = {.u1, .u2}) ∧
    (projFin (S_e1_fin ∪ S_e2_fin) ≠ projFin (S_e1_fin ∩ S_e2_fin)) := by
  decide

/-- **Counterexample III-CE4 (Dropping an unknown branch in `Alternative` excludes truth).**
    If an `Alternative` group has known branch `S₁ = {h1}` and an unknown branch (whose
    true satisfaction set contains `h3`), the conservative F14 evaluation (`Set.univ`)
    preserves `h3`, whereas dropping the unknown branch (`S₁`) falsely excludes `h3`. -/
theorem counterexample_alternative_unknown_branch_unsafe_drop :
    let safeGroup : LogicalGroup Hist4 := .alternative [{.h1}] true
    let unsafeDropped : LogicalGroup Hist4 := .alternative [{.h1}] false
    (Hist4.h3 ∈ safeGroup.eval) ∧ (Hist4.h3 ∉ unsafeDropped.eval) := by
  constructor
  · simp [LogicalGroup.eval]
  · simp [LogicalGroup.eval]

/-- **Witness III-W3 (Same source group + distinct `JointRequirement` propositions).**
    Two distinct valid `JointRequirement` propositions `e₁, e₂` sharing the SAME
    `sourceGroupId = 7` validly reduce `C*` to `{u1}` while the distinct source-group
    set remains `{7}` (card = 1), demonstrating F14's separation of source ancestry
    from logical composition role. -/
def e1SameSource : EvidenceProp Hist4 where
  id := 1
  obsTime := 2
  receiptTime := 3
  targetKind := .person
  visibility := .public_
  state := .confirmed
  role := .jointRequirement
  ancestry := ⟨7, 100⟩
  satisfies := S_e1

def e2SameSource : EvidenceProp Hist4 where
  id := 2
  obsTime := 2
  receiptTime := 3
  targetKind := .person
  visibility := .public_
  state := .confirmed
  role := .jointRequirement
  ancestry := ⟨7, 101⟩
  satisfies := S_e2

theorem witness_same_source_distinct_joint_valid :
    (e1SameSource.ancestry.sourceGroupId = e2SameSource.ancestry.sourceGroupId) ∧
    (Finset.card ({e1SameSource.ancestry.sourceGroupId, e2SameSource.ancestry.sourceGroupId} : Finset Nat) = 1) ∧
    (idealOuterUnits q4 (consistentHistoriesJoint Set.univ [e1SameSource, e2SameSource]) = {.u1}) := by
  refine ⟨rfl, by decide, ?_⟩
  rw [consistentHistoriesJoint_cons, consistentHistoriesJoint_cons, consistentHistoriesJoint_nil]
  ext u
  simp only [idealOuterUnits, mem_proj, Set.mem_inter_iff, Set.mem_univ, true_and,
    e1SameSource, e2SameSource, Set.mem_singleton_iff]
  constructor
  · rintro ⟨h, ⟨h2, h1⟩, hu⟩
    simp [S_e1, S_e1_fin, S_e2, S_e2_fin] at h1 h2
    rcases h1 with rfl | rfl
    · simp [q4, q4Fin] at hu; exact hu
    · rcases h2 with h | h <;> cases h
  · intro hu
    subst hu
    exact ⟨.h1, ⟨by simp [S_e2, S_e2_fin], by simp [S_e1, S_e1_fin]⟩, by simp [q4, q4Fin]⟩

end FootprintWeftMath.PropositionIII
