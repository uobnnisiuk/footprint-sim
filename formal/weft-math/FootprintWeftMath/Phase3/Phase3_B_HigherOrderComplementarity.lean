import Mathlib.Data.Set.Basic
import Mathlib.Data.Finset.Basic
import Mathlib.Data.Finset.Card
import Mathlib.Data.Fintype.Card
import Mathlib.Data.Fintype.Fin
import FootprintWeftMath.Basic
import FootprintWeftMath.Advanced.ThemeD_ComplementaritySubmodularity

/-!
# Phase 3 / Research B: Higher-Order Weft Complementarity, Fiber Multiplicity & Möbius Interaction

Develops Phase 1 Theme D to arbitrary higher-order (`m`-way) weft interactions:
1. **General Order-`m` Fiber Multiplicity Theorem (`strict_order_m_requires_fiber_size_ge_m`)**:
   If `m` evidence sets `S : Fin m → Set Ω` exhibit **strict order-`m` complementarity** on
   unit `u` (every proper subset of size `< m` leaves `u` possible, yet all `m` together
   exclude `u`), then there MUST exist `m` **pairwise distinct** histories `h : Fin m → Ω`
   inside `u`'s fiber `q⁻¹(u) ∩ H`!
   - Corollary: **Order-`m` strict complementarity is IMPOSSIBLE if `|q⁻¹(u) ∩ H| < m`**!
   - This strictly generalizes Phase 1 Theme D's `m = 2` theorem to all `m ∈ ℕ`.
2. **3rd-Order (Triadic) Strict Complementarity Witness (`witness_order3_strict_complementarity`)**:
   4 histories (`Fin 4`), 2 units (`Fin 2`), 3 evidence items (`Fin 3`):
   - EVERY single evidence item (`|A| = 1`) eliminates `0` units,
   - EVERY pair of evidence items (`|A| = 2`) ALSO eliminates `0` units,
   - The triple `{0, 1, 2}` eliminates `1` full unit!
   - Proves that even **2-step (pairwise) greedy search collapses to 0** on triadic complementarity!
3. **Discrete Möbius Interaction Index (`mobiusOrder3`)**:
   Computes the exact 3rd-order Möbius interaction `μ({0,1,2}) = +1` (pure triadic synergy)
   while all 1st-order and 2nd-order interactions are `0`.

## Epistemic Classification
- **Known Theorem Application**: Möbius inversion / Harsanyi dividends on Boolean lattices
  (Rota 1964; Grabisch & Roubens 1999).
- **Footprint Extension**: Defining `IsStrictOrderMComplementarity` for Footprint's projection
  `proj q` and computing set-theoretic (non-probabilistic) Möbius interaction indices.
- **New Proposition / Theorem**:
  1. `strict_order_m_requires_fiber_size_ge_m`: Exact order-`m` fiber-multiplicity lower bound.
  2. `strict_order_m_impossible_below_fiber_bound`: Contrapositive impossibility bound.
- **New Counterexample / Witness**:
  1. `witness_order3_strict_complementarity`: Pure 3rd-order complementarity where both
     1-step and 2-step greedy algorithms get zero marginal signal (`0` reduction).
-/

namespace FootprintWeftMath.Phase3.HigherOrderComp

open FootprintWeftMath
open FootprintWeftMath.Advanced.ThemeD

/-- Strict order-`m` complementarity on unit `u` over history set `H` for `m` evidence sets
    `S : Fin m → Set Ω`:
    - Removing ANY single evidence `i` leaves `u` possible (`u ∈ proj q (H ∩ ⋂_{j ≠ i} S j)`),
    - Combining ALL `m` evidence sets excludes `u` (`u ∉ proj q (H ∩ ⋂_{j} S j)`). -/
def IsStrictOrderMComplementarity {Ω U : Type*} {m : Nat}
    (q : Ω → Set U) (H : Set Ω) (S : Fin m → Set Ω) (u : U) : Prop :=
  (∀ i : Fin m, u ∈ proj q (H ∩ ⋂ (j : Fin m) (_ : j ≠ i), S j)) ∧
  u ∉ proj q (H ∩ ⋂ j : Fin m, S j)

/-- [New Proposition] **General Order-`m` Fiber Multiplicity Theorem**:
    Strict order-`m` complementarity on unit `u` **necessitates** an injective family of `m`
    distinct histories `h : Fin m → Ω` in `u`'s fiber `q⁻¹(u) ∩ H`, such that each `h i`
    violates `S i` while satisfying every `S j` for `j ≠ i`. -/
theorem strict_order_m_requires_fiber_size_ge_m {Ω U : Type*} {m : Nat}
    {q : Ω → Set U} {H : Set Ω} {S : Fin m → Set Ω} {u : U}
    (hcomp : IsStrictOrderMComplementarity q H S u) :
    ∃ h : Fin m → Ω,
      Function.Injective h ∧
      (∀ i : Fin m, h i ∈ H ∧ u ∈ q (h i)) ∧
      (∀ i : Fin m, h i ∉ S i) ∧
      (∀ i j : Fin m, j ≠ i → h i ∈ S j) := by
  have hex : ∀ i : Fin m, ∃ hi : Ω,
      hi ∈ H ∧ u ∈ q hi ∧ hi ∉ S i ∧ (∀ j : Fin m, j ≠ i → hi ∈ S j) := by
    intro i
    rcases mem_proj.mp (hcomp.1 i) with ⟨hi, ⟨hH, hrest⟩, huq⟩
    have hother : ∀ j : Fin m, j ≠ i → hi ∈ S j := by
      intro j hne
      have := Set.mem_iInter.mp hrest j
      exact Set.mem_iInter.mp this hne
    have hnoti : hi ∉ S i := by
      intro hmem
      apply hcomp.2
      refine mem_proj.mpr ⟨hi, ⟨hH, Set.mem_iInter.mpr (fun j => ?_)⟩, huq⟩
      by_cases hji : j = i
      · subst hji; exact hmem
      · exact hother j hji
    exact ⟨hi, hH, huq, hnoti, hother⟩
  choose h hH huq hnoti hother using hex
  refine ⟨h, ?_, fun i => ⟨hH i, huq i⟩, hnoti, hother⟩
  intro i k heq
  by_contra hne
  have hki : h k ∈ S i := hother k i hne
  rw [← heq] at hki
  exact hnoti i hki

/-- [New Proposition] **Finite Fiber Cardinality Bound**:
    If `u`'s finite fiber `F_u : Finset Ω` contains every `h ∈ H` with `u ∈ q h`, then
    strict order-`m` complementarity implies `m ≤ F_u.card`.
    Contrapositively, if `F_u.card < m`, order-`m` strict complementarity is **impossible**! -/
theorem strict_order_m_fiber_card_ge_m {Ω U : Type*} [DecidableEq Ω] {m : Nat}
    {q : Ω → Set U} {H : Set Ω} {S : Fin m → Set Ω} {u : U} {F_u : Finset Ω}
    (hcover : ∀ h ∈ H, u ∈ q h → h ∈ F_u)
    (hcomp : IsStrictOrderMComplementarity q H S u) :
    m ≤ F_u.card := by
  rcases strict_order_m_requires_fiber_size_ge_m hcomp with ⟨h, hinj, hfib, _, _⟩
  have hsub : (Finset.univ : Finset (Fin m)).image h ⊆ F_u := by
    intro x hx
    rcases Finset.mem_image.mp hx with ⟨i, _, rfl⟩
    exact hcover (h i) (hfib i).1 (hfib i).2
  have hcard_img : ((Finset.univ : Finset (Fin m)).image h).card = m := by
    rw [Finset.card_image_of_injective _ hinj, Finset.card_univ, Fintype.card_fin]
  calc m = ((Finset.univ : Finset (Fin m)).image h).card := hcard_img.symm
       _ ≤ F_u.card := Finset.card_le_card hsub

/-- Discrete 3rd-order Möbius interaction (Harsanyi dividend) on a `ℤ`-valued set function
    `v : Finset (Fin 3) → Int`:
    `μ({0,1,2}) = v({0,1,2}) - v({0,1}) - v({0,2}) - v({1,2}) + v({0}) + v({1}) + v({2}) - v(∅)`. -/
def mobiusOrder3 (v : Finset (Fin 3) → Int) : Int :=
  v {0, 1, 2} - v {0, 1} - v {0, 2} - v {1, 2} + v {0} + v {1} + v {2} - v ∅

/-- [New Counterexample / Witness] **Pure 3rd-Order (Triadic) Complementarity & 2-Step Greedy Failure**:
    4 histories `Fin 4` mapped to 2 units `Fin 2`: `f(0) = 0`, `f(1) = f(2) = f(3) = 1`
    (so unit `1` has fiber size `3`!).
    Three evidence items `e₀, e₁, e₂`:
    - `e₀` falsifies only history `1`,
    - `e₁` falsifies only history `2`,
    - `e₂` falsifies only history `3`.
    Results:
    - Every single evidence item eliminates **0 units** (`|Elim({i})| = 0`),
    - Every PAIR of evidence items eliminates **0 units** (`|Elim({i, j})| = 0`),
    - The TRIPLE `{0, 1, 2}` eliminates **1 full unit** (`|Elim({0, 1, 2})| = 1`),
    - The 3rd-order Möbius interaction is `+1` (pure triadic synergy)!
    Hence even **2-step (pairwise) greedy selection** gets zero marginal signal! -/
theorem witness_order3_strict_complementarity :
    ∃ (H : Finset (Fin 4)) (f : Fin 4 → Fin 2) (sat : Fin 3 → Fin 4 → Bool),
      (finEliminatedUnits H f sat ∅).card = 0 ∧
      (finEliminatedUnits H f sat {0}).card = 0 ∧
      (finEliminatedUnits H f sat {1}).card = 0 ∧
      (finEliminatedUnits H f sat {2}).card = 0 ∧
      (finEliminatedUnits H f sat {0, 1}).card = 0 ∧
      (finEliminatedUnits H f sat {0, 2}).card = 0 ∧
      (finEliminatedUnits H f sat {1, 2}).card = 0 ∧
      (finEliminatedUnits H f sat {0, 1, 2}).card = 1 ∧
      mobiusOrder3 (fun A => ((finEliminatedUnits H f sat A).card : Int)) = 1 := by
  let H : Finset (Fin 4) := {0, 1, 2, 3}
  let f : Fin 4 → Fin 2 := fun h => if h = 0 then 0 else 1
  let sat : Fin 3 → Fin 4 → Bool := fun e h =>
    match e.val with
    | 0 => h != 1
    | 1 => h != 2
    | _ => h != 3
  refine ⟨H, f, sat, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩ <;> decide

end FootprintWeftMath.Phase3.HigherOrderComp
