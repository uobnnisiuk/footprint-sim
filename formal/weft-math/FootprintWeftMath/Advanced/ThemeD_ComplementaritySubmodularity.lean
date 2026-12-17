import Mathlib.Data.Set.Basic
import Mathlib.Data.Finset.Basic
import Mathlib.Data.Finset.Card
import Mathlib.Data.Finset.Image
import FootprintWeftMath.Basic

/-!
# Theme D: Weft Complementarity, Submodularity Restoration, and Active Selection

Formalizes Research Question D from Issue #190:
"Under what exact necessary and sufficient conditions does strict weft complementarity arise?
When is candidate-reduction value submodular (enabling `(1 - 1/e)` greedy guarantees), and
why does myopic greedy selection fail under many-to-one projection `q`?"

## Epistemic Classification
- **Known Theorem Application**: Coverage functions `A ↦ |⋃_{e ∈ A} X_e|` are monotone
  submodular on finite sets (Nemhauser–Wolsey–Fisher 1978).
- **New Proposition / Theorem**:
  1. `strict_complementarity_necessary_fiber_multiplicity`: Strict complementarity between
     two evidence sets `S₁, S₂` on history set `H` under projection `q` **necessitates**
     fiber multiplicity `≥ 2` on some excluded unit `u`: `∃ u, ∃ h₁ h₂ ∈ H, h₁ ≠ h₂`,
     `u ∈ q h₁`, `u ∈ q h₂`, `h₁ ∈ S₁ \ S₂`, and `h₂ ∈ S₂ \ S₁`.
  2. `injective_single_proj_inter_eq`: When `q h = {f h}` with `f : Ω → U` injective,
     `proj` commutes exactly with intersection: `proj q (A ∩ B) = proj q A ∩ proj q B`.
  3. `injective_single_no_strict_complementarity`: Under injective single-valued `f`,
     strict complementarity is **impossible**.
  4. `injective_single_eliminated_eq_union` & `injective_single_value_submodular`: Under
     injective single-valued `f` on finite histories, the eliminated-unit set is an exact
     union of single-evidence eliminations, making `V(A) = |C*(∅)| - |C*(A)|` a **monotone
     submodular** function!
- **New Counterexample / Witness**:
  1. `counterexample_greedy_zero_optimal_full`: Under many-to-one `q` (4 histories, 2 units),
     every single weft has marginal value `0`, so any 1-step greedy algorithm gets zero signal,
     while the pair `{e₁, e₂}` eliminates a full confirmation unit (`V({e₁, e₂}) = 1`).
-/

namespace FootprintWeftMath.Advanced.ThemeD

open FootprintWeftMath

/-- [New Proposition] **Necessary Condition for Strict Weft Complementarity**:
    Suppose neither `S₁` nor `S₂` alone shrinks `proj q H` (i.e. `proj q (H ∩ S₁) = proj q H`
    and `proj q (H ∩ S₂) = proj q H`), yet their conjunction strictly excludes some unit
    `u ∈ proj q H \ proj q (H ∩ S₁ ∩ S₂)`.
    Then `u`'s fiber `q⁻¹(u) ∩ H` MUST contain at least two distinct histories `h₁ ≠ h₂`
    such that `h₁ ∈ S₁ \ S₂` and `h₂ ∈ S₂ \ S₁`.
    In particular, strict complementarity is impossible without fiber multiplicity `≥ 2`. -/
theorem strict_complementarity_necessary_fiber_multiplicity {Ω U : Type*}
    {q : Ω → Set U} {H S₁ S₂ : Set Ω} {u : U}
    (hu : u ∈ proj q H)
    (h1_eq : proj q (H ∩ S₁) = proj q H)
    (h2_eq : proj q (H ∩ S₂) = proj q H)
    (h12_out : u ∉ proj q (H ∩ S₁ ∩ S₂)) :
    ∃ h₁ h₂ : Ω,
      h₁ ∈ H ∧ h₂ ∈ H ∧ h₁ ≠ h₂ ∧
      u ∈ q h₁ ∧ u ∈ q h₂ ∧
      h₁ ∈ S₁ ∧ h₁ ∉ S₂ ∧
      h₂ ∈ S₂ ∧ h₂ ∉ S₁ := by
  have hu1 : u ∈ proj q (H ∩ S₁) := h1_eq.symm ▸ hu
  have hu2 : u ∈ proj q (H ∩ S₂) := h2_eq.symm ▸ hu
  rcases mem_proj.mp hu1 with ⟨h₁, ⟨hh₁H, hh₁S₁⟩, huq₁⟩
  rcases mem_proj.mp hu2 with ⟨h₂, ⟨hh₂H, hh₂S₂⟩, huq₂⟩
  have hh₁notS₂ : h₁ ∉ S₂ := by
    intro hmem
    exact h12_out (mem_proj.mpr ⟨h₁, ⟨⟨hh₁H, hh₁S₁⟩, hmem⟩, huq₁⟩)
  have hh₂notS₁ : h₂ ∉ S₁ := by
    intro hmem
    exact h12_out (mem_proj.mpr ⟨h₂, ⟨⟨hh₂H, hmem⟩, hh₂S₂⟩, huq₂⟩)
  have hne : h₁ ≠ h₂ := by
    intro heq
    rw [heq] at hh₁S₁
    exact hh₂notS₁ hh₁S₁
  exact ⟨h₁, h₂, hh₁H, hh₂H, hne, huq₁, huq₂, hh₁S₁, hh₁notS₂, hh₂S₂, hh₂notS₁⟩

/-- [New Proposition] **Exact Projection-Intersection Commutation Under Injective `q`**:
    When each history maps to a single unit `{f h}` and `f : Ω → U` is injective,
    `proj (fun h => {f h}) (A ∩ B) = proj (fun h => {f h}) A ∩ proj (fun h => {f h}) B`. -/
theorem injective_single_proj_inter_eq {Ω U : Type*} {f : Ω → U}
    (hf : Function.Injective f) (A B : Set Ω) :
    proj (fun h => ({f h} : Set U)) (A ∩ B) =
      proj (fun h => ({f h} : Set U)) A ∩ proj (fun h => ({f h} : Set U)) B := by
  ext u
  simp only [mem_proj, Set.mem_inter_iff, Set.mem_singleton_iff]
  constructor
  · rintro ⟨h, ⟨hA, hB⟩, rfl⟩
    exact ⟨⟨h, hA, rfl⟩, ⟨h, hB, rfl⟩⟩
  · rintro ⟨⟨h₁, h₁A, hu₁⟩, ⟨h₂, h₂B, hu₂⟩⟩
    have heq : h₁ = h₂ := hf (hu₁.symm.trans hu₂)
    subst heq
    exact ⟨h₁, ⟨h₁A, h₂B⟩, hu₁⟩

/-- [New Proposition] **Impossibility of Strict Complementarity Under Injective `f`**:
    If `q h = {f h}` with `f` injective, and neither `S₁` nor `S₂` shrinks `proj q H`,
    then `S₁ ∩ S₂` cannot shrink `proj q H` either. -/
theorem injective_single_no_strict_complementarity {Ω U : Type*} {f : Ω → U}
    (hf : Function.Injective f) {H S₁ S₂ : Set Ω}
    (h1_eq : proj (fun h => ({f h} : Set U)) (H ∩ S₁) = proj (fun h => ({f h} : Set U)) H)
    (h2_eq : proj (fun h => ({f h} : Set U)) (H ∩ S₂) = proj (fun h => ({f h} : Set U)) H) :
    proj (fun h => ({f h} : Set U)) (H ∩ S₁ ∩ S₂) = proj (fun h => ({f h} : Set U)) H := by
  have hrew : H ∩ S₁ ∩ S₂ = (H ∩ S₁) ∩ (H ∩ S₂) := by
    ext h; simp only [Set.mem_inter_iff]; tauto
  rw [hrew, injective_single_proj_inter_eq hf, h1_eq, h2_eq, Set.inter_self]

/-! ## Submodularity Restoration Under Injective Single-Valued `f` -/

section SubmodularityRestoration

variable {Ω U ι : Type*} [DecidableEq Ω] [DecidableEq U] [DecidableEq ι]

/-- Finite consistent histories for a subset of evidence indices `A : Finset ι`. -/
def finConsistent (H : Finset Ω) (sat : ι → Ω → Bool) (A : Finset ι) : Finset Ω :=
  H.filter (fun h => ∀ e ∈ A, sat e h = true)

/-- Finite projected unit set `C*(A) = f '' finConsistent H sat A`. -/
def finOuterUnits (H : Finset Ω) (f : Ω → U) (sat : ι → Ω → Bool) (A : Finset ι) : Finset U :=
  (finConsistent H sat A).image f

/-- Eliminated unit set `Elim(A) = f '' H \ C*(A)`. -/
def finEliminatedUnits (H : Finset Ω) (f : Ω → U) (sat : ι → Ω → Bool) (A : Finset ι) : Finset U :=
  (H.image f) \ (finOuterUnits H f sat A)

/-- Single-evidence eliminated unit set `Elim({e})`. -/
def singleElim (H : Finset Ω) (f : Ω → U) (sat : ι → Ω → Bool) (e : ι) : Finset U :=
  (H.filter (fun h => sat e h = false)).image f

/-- [New Proposition] **Coverage Equivalence Under Injective `f`**:
    When `f : Ω → U` is injective, the set of units eliminated by an evidence subset `A`
    equals the exact union of the single-evidence eliminated sets `⋃_{e ∈ A} singleElim e`. -/
theorem injective_single_eliminated_eq_biUnion
    (H : Finset Ω) {f : Ω → U} (hf : Function.Injective f) (sat : ι → Ω → Bool) (A : Finset ι) :
    finEliminatedUnits H f sat A = A.biUnion (singleElim H f sat) := by
  ext u
  simp only [finEliminatedUnits, finOuterUnits, finConsistent, singleElim,
    Finset.mem_sdiff, Finset.mem_image, Finset.mem_filter, Finset.mem_biUnion]
  constructor
  · rintro ⟨⟨h, hhH, rfl⟩, hnot⟩
    have hfail : ¬ ∀ e ∈ A, sat e h = true := by
      intro hall
      exact hnot ⟨h, ⟨hhH, hall⟩, rfl⟩
    push_neg at hfail
    rcases hfail with ⟨e, heA, hfalse⟩
    refine ⟨e, heA, h, ⟨hhH, ?_⟩, rfl⟩
    cases hval : sat e h with
    | false => rfl
    | true => exact absurd hval hfalse
  · rintro ⟨e, heA, h, ⟨hhH, hfalse⟩, rfl⟩
    refine ⟨⟨h, hhH, rfl⟩, ?_⟩
    rintro ⟨h', ⟨_, hall⟩, heq⟩
    have hh' : h' = h := hf heq
    subst hh'
    have ht := hall e heA
    rw [hfalse] at ht
    exact Bool.false_ne_true ht

/-- [New Proposition] **Submodularity Restoration Theorem**:
    For any finite history set `H`, evidence family `sat`, and **injective** `f : Ω → U`,
    the eliminated-unit count `V(A) = |finEliminatedUnits H f sat A|` is **monotone** and
    **submodular** (diminishing returns): for `A ⊆ B` and any `e : ι`,
    `V(A ∪ {e}) - V(A) ≥ V(B ∪ {e}) - V(B)`,
    stated cleanly in `ℕ` without subtraction underflow as:
    `V(B ∪ {e}) + V(A) ≤ V(A ∪ {e}) + V(B)`. -/
theorem injective_single_value_monotone
    (H : Finset Ω) {f : Ω → U} (hf : Function.Injective f) (sat : ι → Ω → Bool)
    {A B : Finset ι} (hAB : A ⊆ B) :
    (finEliminatedUnits H f sat A).card ≤ (finEliminatedUnits H f sat B).card := by
  rw [injective_single_eliminated_eq_biUnion H hf sat A,
      injective_single_eliminated_eq_biUnion H hf sat B]
  exact Finset.card_le_card (Finset.biUnion_subset_biUnion_of_subset_left _ hAB)

theorem injective_single_value_submodular
    (H : Finset Ω) {f : Ω → U} (hf : Function.Injective f) (sat : ι → Ω → Bool)
    {A B : Finset ι} (hAB : A ⊆ B) (e : ι) :
    (finEliminatedUnits H f sat (insert e B)).card + (finEliminatedUnits H f sat A).card ≤
    (finEliminatedUnits H f sat (insert e A)).card + (finEliminatedUnits H f sat B).card := by
  rw [injective_single_eliminated_eq_biUnion H hf sat (insert e B),
      injective_single_eliminated_eq_biUnion H hf sat A,
      injective_single_eliminated_eq_biUnion H hf sat (insert e A),
      injective_single_eliminated_eq_biUnion H hf sat B]
  set EA := A.biUnion (singleElim H f sat)
  set EB := B.biUnion (singleElim H f sat)
  set Ee := singleElim H f sat e
  have hsub : EA ⊆ EB := Finset.biUnion_subset_biUnion_of_subset_left _ hAB
  have hAins : (insert e A).biUnion (singleElim H f sat) = Ee ∪ EA := Finset.biUnion_insert
  have hBins : (insert e B).biUnion (singleElim H f sat) = Ee ∪ EB := Finset.biUnion_insert
  rw [hAins, hBins]
  have hcardA : (Ee ∪ EA).card = EA.card + (Ee \ EA).card := by
    rw [← Finset.card_union_of_disjoint Finset.disjoint_sdiff, Finset.union_sdiff_self_eq_union,
        Finset.union_comm]
  have hcardB : (Ee ∪ EB).card = EB.card + (Ee \ EB).card := by
    rw [← Finset.card_union_of_disjoint Finset.disjoint_sdiff, Finset.union_sdiff_self_eq_union,
        Finset.union_comm]
  have hsdiff : Ee \ EB ⊆ Ee \ EA := Finset.sdiff_subset_sdiff Finset.Subset.rfl hsub
  have hle : (Ee \ EB).card ≤ (Ee \ EA).card := Finset.card_le_card hsdiff
  omega

end SubmodularityRestoration

/-- [New Counterexample / Witness] **Myopic Greedy Failure Under Many-to-One `q`**:
    With 4 histories `Fin 4` and 2 units `Fin 2` (`f(0)=f(1)=0`, `f(2)=f(3)=1`), and two
    evidence items `e₀` (satisfied by `{0, 2}`) and `e₁` (satisfied by `{0, 3}`):
    - `|Elim({e₀})| = 0` (unit 1 still covered by history 2)
    - `|Elim({e₁})| = 0` (unit 1 still covered by history 3)
    - `|Elim({e₀, e₁})| = 1` (unit 1 is completely eliminated!)
    Hence a 1-step greedy algorithm receives ZERO marginal gain from every individual weft,
    while the pair achieves strict unit reduction. -/
theorem counterexample_greedy_zero_optimal_full :
    ∃ (H : Finset (Fin 4)) (f : Fin 4 → Fin 2) (sat : Fin 2 → Fin 4 → Bool),
      (finEliminatedUnits H f sat {0}).card = 0 ∧
      (finEliminatedUnits H f sat {1}).card = 0 ∧
      (finEliminatedUnits H f sat {0, 1}).card = 1 := by
  let H : Finset (Fin 4) := {0, 1, 2, 3}
  let f : Fin 4 → Fin 2 := fun h => if h.val < 2 then 0 else 1
  let sat : Fin 2 → Fin 4 → Bool := fun e h =>
    if e = 0 then (h == 0 || h == 2) else (h == 0 || h == 3)
  refine ⟨H, f, sat, ?_, ?_, ?_⟩ <;> decide

end FootprintWeftMath.Advanced.ThemeD
