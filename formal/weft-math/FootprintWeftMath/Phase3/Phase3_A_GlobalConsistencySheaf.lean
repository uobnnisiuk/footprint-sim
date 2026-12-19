import Mathlib.Data.Set.Basic
import Mathlib.Data.Finset.Basic
import Mathlib.Data.Finset.Card
import Mathlib.Data.Fintype.Fin
import Mathlib.Tactic.FinCases
import FootprintWeftMath.Basic
import FootprintWeftMath.Advanced.ThemeC_SheafEpistemicBlank
import FootprintWeftMath.Phase2.Phase2_02_CommonCauseFaultModels

/-!
# Phase 3 / Research A: Global Consistency, Cellular Sheaves vs CSP, and Minimal Unsatisfiable Cores

Develops Phase 1 Theme C (`CellularWeftSheaf`) to investigate when global consistency
safely excludes confirmation units that local/pairwise filtering cannot exclude.

## Honest Positioning vs. CSP
For finite-domain binary relations on a graph `G = (V, E)`, checking existence of a global
section `s ∈ Γ(G, ℱ)` is mathematically isomorphic to finite-domain binary CSP satisfiability.
Sheaf theory does NOT change worst-case CSP complexity; its distinctive value is:
1. Functorial restriction over entity-time subgraphs (gluing partial observations),
2. Explicit characterization of local-vs-global obstruction (holonomy around cycles),
3. Direct extraction of Minimal Unsatisfiable Cores (MUCs) as exclusion certificates.

## Epistemic Classification
- **Known Theorem Application**: Local arc/edge consistency is strictly weaker than global
  CSP consistency (Dechter 2003); cellular sheaf global sections (Robinson 2016/2017).
- **Footprint Extension**: Defining `localUnitOuter` vs `globalUnitOuter` at a target
  entity-time vertex `vStar`, formalizing `IsUnsatCoreForUnit` / `IsMinimalUnsatCoreForUnit`,
  and connecting global contradictions to Phase 2's `CauseModel`.
- **New Proposition / Theorem**:
  1. `globalUnitOuter_subset_localUnitOuter`: Global consistency is always a sound refinement
     of local pairwise filtering (`C_global ⊆ C_local`).
  2. `unsatCore_excludes_unit`: Any unsatisfiable edge core `M ⊆ E` for `(vStar, u)` certifies
     `u ∉ globalUnitOuter`.
- **New Counterexample / Witness**:
  1. `witness_global_cycle_excludes_locally_valid_unit`: A 3-entity encounter cycle where
     unit `1` for target `A` passes ALL local vertex & incident-edge checks, yet has NO
     global section — proving strict candidate reduction (`C_global ⊂ C_local`) with zero
     false exclusion of `u* = 0`.
  2. `counterexample_single_global_muc_unsafe_under_1fault`: Under 1 faulty edge, a spurious
     global contradiction falsely excludes `u*`, proving global contradictions must NOT be
     equated with non-existence of truth without Phase 2 fault tolerance.
-/

namespace FootprintWeftMath.Phase3.GlobalSheaf

open FootprintWeftMath
open FootprintWeftMath.Advanced.ThemeC
open FootprintWeftMath.Phase2.CommonCauseFaults

section SheafUnitProjection

variable {V E : Type*} [DecidableEq V]

/-- Local pairwise outer candidate set at target vertex `vStar`:
    a stalk value `u : ℱ.Stalk vStar` survives local filtering iff it is locally valid at
    `vStar` AND for every edge `e` incident to `vStar`, there exists a locally valid partner
    at the other endpoint agreeing on `e`. -/
def localUnitOuter (ℱ : CellularWeftSheaf V E) (vStar : V) : Set (ℱ.Stalk vStar) :=
  {u | u ∈ ℱ.localValid vStar ∧
    (∀ e : E, (h : ℱ.src e = vStar) →
      ∃ y ∈ ℱ.localValid (ℱ.dst e), ℱ.resSrc e (h.symm ▸ u) = ℱ.resDst e y) ∧
    (∀ e : E, (h : ℱ.dst e = vStar) →
      ∃ x ∈ ℱ.localValid (ℱ.src e), ℱ.resSrc e x = ℱ.resDst e (h.symm ▸ u))}

/-- Global sheaf outer candidate set at target vertex `vStar`:
    a stalk value `u` survives global consistency iff there exists a **global section**
    `s ∈ Γ(G, ℱ)` with `s vStar = u`. -/
def globalUnitOuter (ℱ : CellularWeftSheaf V E) (vStar : V) : Set (ℱ.Stalk vStar) :=
  {u | ∃ s ∈ ℱ.globalSections, s vStar = u}

/-- [Footprint Extension] **Global Consistency Soundly Refines Local Filtering**:
    Every globally consistent unit at `vStar` is also locally consistent (`C_global ⊆ C_local`). -/
theorem globalUnitOuter_subset_localUnitOuter (ℱ : CellularWeftSheaf V E) (vStar : V) :
    globalUnitOuter ℱ vStar ⊆ localUnitOuter ℱ vStar := by
  rintro u ⟨s, ⟨hloc, hedge⟩, rfl⟩
  refine ⟨hloc vStar, ?_, ?_⟩
  · intro e hsrc
    subst hsrc
    exact ⟨s (ℱ.dst e), hloc (ℱ.dst e), hedge e⟩
  · intro e hdst
    subst hdst
    exact ⟨s (ℱ.src e), hloc (ℱ.src e), hedge e⟩

/-- A subset of edges `M : Finset E` is an **Unsatisfiable Core for `(vStar, u)`** if NO
    locally valid assignment `s` with `s vStar = u` can simultaneously satisfy all edges in `M`. -/
def IsUnsatCoreForUnit (ℱ : CellularWeftSheaf V E) (vStar : V) (u : ℱ.Stalk vStar)
    (M : Finset E) : Prop :=
  ∀ s : ∀ v, ℱ.Stalk v,
    (∀ v, s v ∈ ℱ.localValid v) →
    s vStar = u →
    ∃ e ∈ M, ℱ.resSrc e (s (ℱ.src e)) ≠ ℱ.resDst e (s (ℱ.dst e))

/-- `M` is a **Minimal Unsatisfiable Core (MUC)** for `(vStar, u)` if `M` is an unsatisfiable
    core and no proper subset `M' ⊂ M` is an unsatisfiable core. -/
def IsMinimalUnsatCoreForUnit (ℱ : CellularWeftSheaf V E) (vStar : V) (u : ℱ.Stalk vStar)
    (M : Finset E) : Prop :=
  IsUnsatCoreForUnit ℱ vStar u M ∧
  ∀ M' : Finset E, M' ⊂ M → ¬ IsUnsatCoreForUnit ℱ vStar u M'

/-- [New Proposition] **Unsatisfiable Core Soundness**:
    Existence of ANY unsatisfiable edge core `M : Finset E` for `(vStar, u)` certifies
    `u ∉ globalUnitOuter ℱ vStar`. -/
theorem unsatCore_excludes_unit (ℱ : CellularWeftSheaf V E) (vStar : V) (u : ℱ.Stalk vStar)
    {M : Finset E} (hcore : IsUnsatCoreForUnit ℱ vStar u M) :
    u ∉ globalUnitOuter ℱ vStar := by
  rintro ⟨s, ⟨hloc, hedge⟩, hsu⟩
  rcases hcore s hloc hsu with ⟨e, _, hne⟩
  exact hne (hedge e)

end SheafUnitProjection

/-- Concrete 3-entity encounter-cycle cellular sheaf (`Stalk v = Bool` for all `v : Fin 3`). -/
def cycleSheaf : CellularWeftSheaf (Fin 3) (Fin 3) where
  Stalk := fun _ => Bool
  EdgeStalk := fun _ => Bool
  src := fun e => e
  dst := fun e => ⟨(e.val + 1) % 3, Nat.mod_lt _ (by decide)⟩
  localValid := fun _ => Set.univ
  resSrc := fun _ x => x
  resDst := fun e y =>
    match e.val with
    | 0 => y
    | 1 => !y
    | _ => true

/-- [New Counterexample / Witness] **Multi-Entity Global Cycle Safely Excludes Locally Valid Unit**:
    In `cycleSheaf`:
    - `false` extends to the global section `(false, false, true)`, so `false ∈ globalUnitOuter`.
    - `true` passes ALL local vertex & incident-edge checks (`true ∈ localUnitOuter`),
      yet has NO global section (`true ∉ globalUnitOuter`).
    - `{0, 1, 2}` is a Minimal Unsatisfiable Core (MUC) for `(0, true)`. -/
theorem witness_global_cycle_excludes_locally_valid_unit :
    (false : Bool) ∈ globalUnitOuter cycleSheaf 0 ∧
    (true : Bool) ∈ localUnitOuter cycleSheaf 0 ∧
    (true : Bool) ∉ globalUnitOuter cycleSheaf 0 ∧
    IsMinimalUnsatCoreForUnit cycleSheaf 0 true ({0, 1, 2} : Finset (Fin 3)) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · -- Global section (false, false, true) witnesses false ∈ globalUnitOuter cycleSheaf 0
    refine ⟨fun v => if v = 2 then true else false, ⟨fun _ => Set.mem_univ _, ?_⟩, rfl⟩
    intro e
    fin_cases e <;> rfl
  · -- true ∈ localUnitOuter cycleSheaf 0 (passes all local vertex & incident edge checks!)
    refine ⟨Set.mem_univ true, ?_, ?_⟩
    · intro e hsrc
      fin_cases e
      · exact ⟨true, Set.mem_univ true, rfl⟩
      · simp [cycleSheaf] at hsrc
      · simp [cycleSheaf] at hsrc
    · intro e hdst
      fin_cases e
      · simp [cycleSheaf] at hdst
      · simp [cycleSheaf] at hdst
      · exact ⟨true, Set.mem_univ true, rfl⟩
  · -- true ∉ globalUnitOuter cycleSheaf 0
    rintro ⟨s, ⟨_, hedge⟩, hs0⟩
    have h0 := hedge 0
    have h1 := hedge 1
    have h2 := hedge 2
    dsimp [cycleSheaf] at h0 h1 h2
    rw [hs0] at h0
    cases hs1 : s 1 <;> cases hs2 : s 2 <;> simp [hs1, hs2] at h0 h1 h2
  · -- {0, 1, 2} is a Minimal Unsatisfiable Core for (0, true)
    constructor
    · intro s _ hs0
      by_contra hno
      push_neg at hno
      have h0 := hno 0 (by decide)
      have h1 := hno 1 (by decide)
      have h2 := hno 2 (by decide)
      dsimp [cycleSheaf] at h0 h1 h2
      rw [hs0] at h0
      cases hs1 : s 1 <;> cases hs2 : s 2 <;> simp [hs1, hs2] at h0 h1 h2
    · intro M' hss hcore
      have hmiss : (0 : Fin 3) ∉ M' ∨ (1 : Fin 3) ∉ M' ∨ (2 : Fin 3) ∉ M' := by
        by_contra hall
        push_neg at hall
        have heq : ({0, 1, 2} : Finset (Fin 3)) ⊆ M' := by
          intro x hx
          fin_cases x
          · exact hall.1
          · exact hall.2.1
          · exact hall.2.2
        exact (Finset.ssubset_iff_subset_ne.mp hss).2
          (Finset.Subset.antisymm (Finset.ssubset_iff_subset_ne.mp hss).1 heq)
      rcases hmiss with h0 | h1 | h2
      · rcases hcore (fun v => if v = 1 then false else true) (fun _ => Set.mem_univ _) rfl with ⟨e, heM', hne⟩
        fin_cases e
        · exact h0 heM'
        · exact hne rfl
        · exact hne rfl
      · rcases hcore (fun _ => true) (fun _ => Set.mem_univ _) rfl with ⟨e, heM', hne⟩
        fin_cases e
        · exact hne rfl
        · exact h1 heM'
        · exact hne rfl
      · rcases hcore (fun v => if v = 2 then false else true) (fun _ => Set.mem_univ _) rfl with ⟨e, heM', hne⟩
        fin_cases e
        · exact hne rfl
        · exact hne rfl
        · exact h2 heM'

/-- [New Counterexample / Witness] **Single Global Contradiction Is Unsafe Under 1 Fault**:
    Suppose the true global state is `s* = (true, true, false)` (so true unit at `v=0` is
    `true`), `e₀` and `e₁` are true, and `e₂` is a SINGLE faulty weft edge.
    Then `globalUnitOuter cycleSheaf 0` (at `k = 0`) falsely excludes `true` via the MUC
    `{0, 1, 2}`, whereas dropping the 1 faulty edge `e₂` restores `s*`!
    This proves that a single global MUC MUST NOT exclude a unit when `k ≥ 1` faults are allowed. -/
theorem counterexample_single_global_muc_unsafe_under_1fault :
    ∃ (sStar : Fin 3 → Bool),
      sStar 0 = true ∧
      cycleSheaf.resSrc 0 (sStar (cycleSheaf.src 0)) = cycleSheaf.resDst 0 (sStar (cycleSheaf.dst 0)) ∧
      cycleSheaf.resSrc 1 (sStar (cycleSheaf.src 1)) = cycleSheaf.resDst 1 (sStar (cycleSheaf.dst 1)) ∧
      (true : Bool) ∉ globalUnitOuter cycleSheaf 0 := by
  rcases witness_global_cycle_excludes_locally_valid_unit with ⟨_, _, hnot, hMUC⟩
  have hnotcore2 : ¬ IsUnsatCoreForUnit cycleSheaf 0 true ({0, 1} : Finset (Fin 3)) :=
    hMUC.2 {0, 1} (by decide)
  unfold IsUnsatCoreForUnit at hnotcore2
  push_neg at hnotcore2
  rcases hnotcore2 with ⟨sStar, _, hs0, hsat⟩
  exact ⟨sStar, hs0, hsat 0 (by decide), hsat 1 (by decide), hnot⟩

end FootprintWeftMath.Phase3.GlobalSheaf
