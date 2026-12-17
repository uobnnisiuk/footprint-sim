import FootprintWeftMath.Basic

/-!
# Proposition I-1: Information-Theoretic Indistinguishability Limit

Formalization and critical mathematical audit of Section 2
("命題I：同じ受領情報では区別できない世界がある（識別限界）") of
`docs/weft-mathematical-foundations.md`.

## Mathematical Audit Note (Surfaced by Formalization)
In the original note, `q_t(h) ⊆ U` is set-valued while Prop I-1 speaks of two histories
`h_A, h_B ∈ H_M(E_τ)` whose *actual* target-Person confirmation units differ (`U_A ≠ U_B`)
and whose received inputs coincide. Formalization reveals two explicit structural ingredients:
1. An explicit **receipt channel** `obsInput : Ω → Input` so that `obsInput h_A = obsInput h_B`
   captures "all receivable inputs at cutoff `τ` coincide in both worlds".
2. An explicit **realized Person unit** `realizedUnit : Ω → U` (compatible with `q_t`, i.e.,
   `realizedUnit h ∈ q_t h`), separating a history's actual unit from its set-valued model
   projection `q_t(h)`.

## Structure
- **Part A (General Theorems)**:
  1. `propI_1_deterministic_single_unit_impossible`: No deterministic single-unit function
     `f : Input → U` can be correct on both worlds when `obsInput h_A = obsInput h_B` and
     `realizedUnit h_A ≠ realizedUnit h_B`.
  2. `propI_1_safe_outer_must_contain_both`: Any deterministic outer-set algorithm
     `F : Input → Set U` sound on both worlds must contain `{u_A, u_B}`.
  3. `propI_1_safe_outer_finset_card_ge_two`: For finite outer-set outputs (`Finset U`),
     soundness on both worlds forces `2 ≤ (F input).card`.
  4. `propI_1_ideal_outer_contains_both`: If `h_A, h_B ∈ H_M(E_τ)` with `u_A ∈ q_t(h_A)`,
     `u_B ∈ q_t(h_B)`, and `u_A ≠ u_B`, then `{u_A, u_B} ⊆ C*_t(E_τ)`.
  5. `propI_1_future_receipt_inadmissible` & `propI_1_private_inadmissible`: Evidence
     observed by `τ` (`obsTime ≤ τ`) but received after `τ` (`receiptTime > τ`) or marked
     `private_` is inadmissible at `τ`.
- **Part B (Concrete Witnesses & Contrasts)**:
  1. Person/Device separation example (`D@A`, Person at `uA` vs `uB`).
  2. Positive contrast: Public, confirmed Person observation received by `τ` breaks the
     premise and uniquely identifies `uA`.
  3. Negative contrast: Same Person observation with `receiptTime > τ` or `private_` fails
     admissibility and leaves `{uA, uB}` indistinguishable.
  4. Distinct histories with identical current unit (`h_A ≠ h_B`, `q_t(h_A) = q_t(h_B) = {uA}`):
     history non-identifiability does NOT imply current-unit non-identifiability.
  5. Set-valued `q_t(h)` subtlety: a single history with `q_t(h) = {uA, uB}` still admits
     two distinct possible units.
-/

namespace FootprintWeftMath.PropositionI

open FootprintWeftMath

/-! ## Part A: General Theorems -/

/-- **Prop I-1 (a): Impossibility of deterministic single-unit identification.**
    If two worlds `hA, hB` produce the exact same received input `obsInput hA = obsInput hB`
    while having distinct true target-Person units `realizedUnit hA ≠ realizedUnit hB`,
    no deterministic function `f : Input → U` can output the true unit in both worlds. -/
theorem propI_1_deterministic_single_unit_impossible
    {Ω Input U : Type*}
    (obsInput : Ω → Input)
    (realizedUnit : Ω → U)
    (hA hB : Ω)
    (hsame : obsInput hA = obsInput hB)
    (hdiff : realizedUnit hA ≠ realizedUnit hB) :
    ¬ ∃ f : Input → U, f (obsInput hA) = realizedUnit hA ∧ f (obsInput hB) = realizedUnit hB := by
  rintro ⟨f, hfA, hfB⟩
  rw [hsame] at hfA
  exact hdiff (hfA.symm.trans hfB)

/-- **Prop I-1 (b): Necessary condition for any safe deterministic outer candidate set.**
    Any deterministic outer-set algorithm `F : Input → Set U` that is sound on both
    indistinguishable worlds must include both `realizedUnit hA` and `realizedUnit hB`. -/
theorem propI_1_safe_outer_must_contain_both
    {Ω Input U : Type*}
    (obsInput : Ω → Input)
    (realizedUnit : Ω → U)
    (hA hB : Ω)
    (hsame : obsInput hA = obsInput hB)
    (F : Input → Set U)
    (hsoundA : realizedUnit hA ∈ F (obsInput hA))
    (hsoundB : realizedUnit hB ∈ F (obsInput hB)) :
    ({realizedUnit hA, realizedUnit hB} : Set U) ⊆ F (obsInput hA) := by
  intro u hu
  rcases hu with rfl | rfl
  · exact hsoundA
  · rw [hsame]
    exact hsoundB

/-- **Prop I-1 (c): Cardinality lower bound (`≥ 2`) on any finite safe outer set.** -/
theorem propI_1_safe_outer_finset_card_ge_two
    {Ω Input U : Type*} [DecidableEq U]
    (obsInput : Ω → Input)
    (realizedUnit : Ω → U)
    (hA hB : Ω)
    (hsame : obsInput hA = obsInput hB)
    (hdiff : realizedUnit hA ≠ realizedUnit hB)
    (F : Input → Finset U)
    (hsoundA : realizedUnit hA ∈ F (obsInput hA))
    (hsoundB : realizedUnit hB ∈ F (obsInput hB)) :
    2 ≤ (F (obsInput hA)).card := by
  have hsub : ({realizedUnit hA, realizedUnit hB} : Finset U) ⊆ F (obsInput hA) := by
    intro u hu
    simp only [Finset.mem_insert, Finset.mem_singleton] at hu
    rcases hu with rfl | rfl
    · exact hsoundA
    · rw [hsame]
      exact hsoundB
  have hcard_pair : ({realizedUnit hA, realizedUnit hB} : Finset U).card = 2 :=
    Finset.card_pair hdiff
  calc
    2 = ({realizedUnit hA, realizedUnit hB} : Finset U).card := hcard_pair.symm
    _ ≤ (F (obsInput hA)).card := Finset.card_le_card hsub

/-- **Prop I-1 (d): Ideal outer set `C*_t(E_τ)` contains both distinct units.** -/
theorem propI_1_ideal_outer_contains_both
    {Ω U : Type*}
    (q : Ω → Set U)
    (H : Set Ω)
    (hA hB : Ω) (uA uB : U)
    (hhA : hA ∈ H) (hhB : hB ∈ H)
    (huA : uA ∈ q hA) (huB : uB ∈ q hB) :
    ({uA, uB} : Set U) ⊆ idealOuterUnits q H := by
  intro u hu
  rw [mem_proj]
  rcases hu with rfl | rfl
  · exact ⟨hA, hhA, huA⟩
  · exact ⟨hB, hhB, huB⟩

/-- **Observation time vs Receipt time**: An observation made at or before `τ` (`obsTime ≤ τ`)
    but received strictly after `τ` (`τ < receiptTime`) is NOT admissible at cutoff `τ`. -/
theorem propI_1_future_receipt_inadmissible
    {Ω : Type*} (e : EvidenceProp Ω) (τ : Time) (kind : EntityKind)
    (hfuture : τ < e.receiptTime) :
    ¬ e.isAdmissible τ kind := by
  intro hadm
  exact Nat.not_le.mpr hfuture hadm.2.2.2

/-- **Public vs Private boundary**: A private record is NEVER admissible in `E_τ`,
    regardless of its observation or receipt time. -/
theorem propI_1_private_inadmissible
    {Ω : Type*} (e : EvidenceProp Ω) (τ : Time) (kind : EntityKind)
    (hpriv : e.visibility = .private_) :
    ¬ e.isAdmissible τ kind := by
  intro hadm
  have hpub := hadm.1
  rw [hpriv] at hpub
  cases hpub

/-! ## Part B: Concrete Witnesses & Contrasts -/

/-- Confirmation units for the Person/Device separation witness. -/
inductive SepUnit where
  | uA
  | uB
  deriving DecidableEq, Repr

/-- Possible worlds after Person/Device separation:
    - `worldA`: Device at `uA`, Person at `uA`
    - `worldB`: Device at `uA`, Person at `uB` -/
inductive SepWorld where
  | worldA
  | worldB
  deriving DecidableEq, Repr

/-- Public model where `deviceUnits` is `{uA}` in both worlds, while `personUnits`
    differs (`{uA}` vs `{uB}`). Enforces strict `Person ≠ Device` separation. -/
def sepModel : PublicModel SepWorld SepUnit SepUnit where
  modelSpace := Set.univ
  personRegion := fun w _ => match w with | .worldA => {.uA} | .worldB => {.uB}
  deviceRegion := fun _ _ => {.uA}
  regionToUnits := fun r _ => ⟨{r}, false⟩

/-- Realized Person unit in `SepWorld`. -/
def sepRealizedPersonUnit : SepWorld → SepUnit
  | .worldA => .uA
  | .worldB => .uB

/-- Received input at cutoff `τ = 5`: only the Device observation `D@uA` is received;
    both worlds produce the exact same received input token `SepUnit.uA`. -/
def sepDeviceOnlyInput : SepWorld → SepUnit
  | .worldA => .uA
  | .worldB => .uA

/-- **Witness I-W1 (Person/Device separation indistinguishability).**
    With only Device observation `D@uA`, no deterministic single-unit estimator can
    always identify the Person's unit, and `C*_t` contains `{uA, uB}`. -/
theorem witness_person_device_separation :
    (¬ ∃ f : SepUnit → SepUnit,
        f (sepDeviceOnlyInput .worldA) = sepRealizedPersonUnit .worldA ∧
        f (sepDeviceOnlyInput .worldB) = sepRealizedPersonUnit .worldB) ∧
    (({SepUnit.uA, SepUnit.uB} : Set SepUnit) ⊆
        idealOuterUnits (sepModel.personUnits 10)
          (consistentHistoriesJoint sepModel.modelSpace [])) := by
  refine ⟨?_, ?_⟩
  · exact propI_1_deterministic_single_unit_impossible
      sepDeviceOnlyInput sepRealizedPersonUnit .worldA .worldB rfl (by decide)
  · apply propI_1_ideal_outer_contains_both
      (sepModel.personUnits 10)
      (consistentHistoriesJoint sepModel.modelSpace [])
      .worldA .worldB .uA .uB
    · simp [consistentHistoriesJoint, sepModel]
    · simp [consistentHistoriesJoint, sepModel]
    · simp [sepModel, PublicModel.personUnits]
    · simp [sepModel, PublicModel.personUnits]

/-- A public, confirmed Person observation received by cutoff `τ = 5` locating Person at `uA`. -/
def publicPersonObsAt5 : EvidenceProp SepWorld where
  id := 101
  obsTime := 4
  receiptTime := 5
  targetKind := .person
  visibility := .public_
  state := .confirmed
  role := .jointRequirement
  ancestry := ⟨10, 101⟩
  satisfies := {.worldA}

/-- **Contrast I-C1 (Valid received public Person observation breaks the premise).**
    `publicPersonObsAt5` is admissible at `τ = 5`, excludes `worldB`, and narrows
    `C*_t` to the singleton `{uA}`. -/
theorem contrast_public_received_person_obs_breaks_premise :
    publicPersonObsAt5.isAdmissible 5 .person ∧
    (SepWorld.worldB ∉ consistentHistoriesJoint sepModel.modelSpace [publicPersonObsAt5]) ∧
    (idealOuterUnits (sepModel.personUnits 10)
      (consistentHistoriesJoint sepModel.modelSpace [publicPersonObsAt5]) = {.uA}) := by
  refine ⟨⟨rfl, rfl, rfl, Nat.le_refl 5⟩, ?_, ?_⟩
  · simp [consistentHistoriesJoint, sepModel, publicPersonObsAt5]
  · ext u
    simp only [idealOuterUnits, proj, PublicModel.personUnits, consistentHistoriesJoint,
      sepModel, publicPersonObsAt5, Set.mem_iUnion, Set.mem_inter_iff, Set.mem_univ,
      true_and, List.mem_singleton, Set.iInter_iInter_eq_left, Set.mem_singleton_iff]
    constructor
    · rintro ⟨w, hw, r, hr, hu⟩
      subst hw
      simp at hr
      subst hr
      exact hu
    · intro hu
      subst hu
      exact ⟨.worldA, rfl, .uA, rfl, rfl⟩

/-- **Contrast I-C2 (Future receipt or private record fails admissibility at `τ = 5`).**
    Even with `obsTime = 4 ≤ 5`, if `receiptTime = 6 > 5` (future receipt) or
    `visibility = .private_`, the record is NOT admissible at `τ = 5`. -/
theorem contrast_future_or_private_inadmissible :
    let eFuture : EvidenceProp SepWorld := { publicPersonObsAt5 with receiptTime := 6 }
    let ePrivate : EvidenceProp SepWorld := { publicPersonObsAt5 with visibility := .private_ }
    (eFuture.obsTime ≤ 5 ∧ ¬ eFuture.isAdmissible 5 .person) ∧
    (ePrivate.receiptTime ≤ 5 ∧ ¬ ePrivate.isAdmissible 5 .person) := by
  refine ⟨⟨by decide, ?_⟩, ⟨by decide, ?_⟩⟩
  · exact propI_1_future_receipt_inadmissible _ 5 .person (by decide)
  · exact propI_1_private_inadmissible _ 5 .person rfl

/-- **Contrast I-C3 (Distinct consistent histories with identical current unit).**
    Two distinct histories `worldA ≠ worldB` can both be consistent with `E_τ` while
    mapping to the exact same current unit `{uA}`. History non-identifiability does NOT
    imply current-unit non-identifiability. -/
theorem contrast_distinct_histories_same_unit_identifiable :
    let qConst : SepWorld → Set SepUnit := fun _ => {.uA}
    (SepWorld.worldA ≠ SepWorld.worldB) ∧
    (idealOuterUnits qConst (consistentHistoriesJoint Set.univ []) = {.uA}) := by
  refine ⟨by decide, ?_⟩
  rw [consistentHistoriesJoint_nil]
  ext u
  simp only [idealOuterUnits, mem_proj, Set.mem_univ, true_and, Set.mem_singleton_iff]
  constructor
  · rintro ⟨_, hu⟩; exact hu
  · intro hu; exact ⟨.worldA, hu⟩

/-- **Contrast I-C4 (Set-valued `q_t` single-history ambiguity).**
    If `q_t(h) = {uA, uB}` is set-valued, even a singleton history set `{h}` projects
    to `{uA, uB}` — illustrating why Prop I-1 must explicitly distinguish `realizedUnit`
    from set-valued `q_t(h)`. -/
theorem contrast_set_valued_single_history_ambiguity :
    let qAmb : Unit → Set SepUnit := fun _ => {.uA, .uB}
    idealOuterUnits qAmb ({()} : Set Unit) = {.uA, .uB} := by
  ext u
  simp [idealOuterUnits, proj]

end FootprintWeftMath.PropositionI
