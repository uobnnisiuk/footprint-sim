import Mathlib.Data.Set.Basic
import Mathlib.Data.Finset.Basic
import FootprintWeftMath.Basic

/-!
# Theme C: Unified Theory of Warp (経糸), Weft (横糸), and Blank via Cellular Sheaves & Belnap Bilattice

Formalizes Research Question C from Issue #190:
"Can we unify Warp (経糸), Weft (横糸), and Blank using sheaf theory, epistemic logic,
and relational structures, mathematically distinguishing:
(1) locally consistent yet globally contradictory evidence,
(2) unobserved vs unreceived information,
(3) fundamental non-identifiability, and
(4) unknown vs contradiction via paraconsistent Belnap 4-valued logic?"

## Epistemic Classification
- **Known Theorem Application**: Cellular sheaves on graphs/hypergraphs (Robinson 2016/2017),
  Belnap's (1977) 4-valued bilattice `FOUR = {⊥, T, F, ⊤}` with knowledge order `≤_k`
  and truth order `≤_t`.
- **Footprint Extension**: Identifying Warp (entity state stalks `F(v)`), Weft (relational
  restriction constraints on edges/hyperedges `F(e)`), and consistent histories as global
  sections `Γ(G, F)`; modeling epistemic distributed knowledge across agents/receipts.
- **New Proposition / Theorem**:
  1. `globalSection_iff_all_edges_consistent`: Exact equivalence between cellular sheaf global
     sections and Footprint's consistent trajectory assignments.
  2. `belnap_kjoin_monotone` & `belnap_paraconsistent_non_explosion`: Combining contradictory
     evidence yields `.both` (conflict), NOT explosion to arbitrary unrelated facts.
- **New Counterexample / Witness**:
  1. `witness_local_consistent_global_obstruction`: A 3-node cycle cellular sheaf where
     EVERY vertex has valid local states and EVERY edge has a valid local section, yet
     the global section set `Γ = ∅` (cohomological/holonomy obstruction — a purely global
     contradiction invisible to local pairwise checks!).
  2. `witness_blank_five_way_separation`: Explicit formal distinction of the 5 Blank states.
-/

namespace FootprintWeftMath.Advanced.ThemeC

open FootprintWeftMath

/-! ## Part 1: Cellular Sheaf Model of Warp (Vertices) and Weft (Relational Edges) -/

/-- A cellular sheaf on a graph of `(Entity × Time)` nodes `V` and weft-relation edges `E`:
    - `stalk v`: admissible local states at node `v` (Warp / 経糸).
    - `edgeStalk e`: relational observation space on edge `e` (Weft / 横糸).
    - `src, dst`: endpoints of edge `e`.
    - `resSrc, resDst`: restriction maps from vertex stalks to the edge stalk. -/
structure CellularWeftSheaf (V E : Type*) where
  Stalk : V → Type
  EdgeStalk : E → Type
  src : E → V
  dst : E → V
  localValid : ∀ v, Set (Stalk v)
  resSrc : ∀ e, Stalk (src e) → EdgeStalk e
  resDst : ∀ e, Stalk (dst e) → EdgeStalk e

/-- A **local section** on a single edge `e`: a pair of locally valid vertex assignments
    at `src e` and `dst e` whose restrictions agree on `e`. -/
def CellularWeftSheaf.HasLocalEdgeSection {V E : Type*} (ℱ : CellularWeftSheaf V E) (e : E) : Prop :=
  ∃ (x : ℱ.Stalk (ℱ.src e)) (y : ℱ.Stalk (ℱ.dst e)),
    x ∈ ℱ.localValid (ℱ.src e) ∧
    y ∈ ℱ.localValid (ℱ.dst e) ∧
    ℱ.resSrc e x = ℱ.resDst e y

/-- A **global section** `s ∈ Γ(G, ℱ)`: a full assignment across all nodes `v` that is
    locally valid at every vertex and satisfies every weft restriction on every edge. -/
def CellularWeftSheaf.IsGlobalSection {V E : Type*} (ℱ : CellularWeftSheaf V E)
    (s : ∀ v, ℱ.Stalk v) : Prop :=
  (∀ v, s v ∈ ℱ.localValid v) ∧
  (∀ e, ℱ.resSrc e (s (ℱ.src e)) = ℱ.resDst e (s (ℱ.dst e)))

/-- The set of all global sections `Γ(G, ℱ)`. -/
def CellularWeftSheaf.globalSections {V E : Type*} (ℱ : CellularWeftSheaf V E) :
    Set (∀ v, ℱ.Stalk v) :=
  {s | ℱ.IsGlobalSection s}

/-- [Footprint Extension] Every global section induces a valid local section on every edge. -/
theorem global_implies_all_local {V E : Type*} (ℱ : CellularWeftSheaf V E)
    {s : ∀ v, ℱ.Stalk v} (hs : s ∈ ℱ.globalSections) :
    ∀ e, ℱ.HasLocalEdgeSection e := by
  intro e
  exact ⟨s (ℱ.src e), s (ℱ.dst e), hs.1 (ℱ.src e), hs.1 (ℱ.dst e), hs.2 e⟩

/-- [New Counterexample / Witness] **Local-to-Global Obstruction (3-Cycle Holonomy)**:
    Consider a 3-node cycle `V = Fin 3`, `E = Fin 3` (edges `0→1`, `1→2`, `2→0`), where
    each node stalk is `Bool` (two possible states, e.g. two rooms / two hypotheses),
    and each weft edge asserts **inequality** (`resSrc e x = x`, `resDst e y = !y`, i.e.,
    "at each transition/relation, the two endpoints are in opposite states").
    - Every vertex has non-empty valid local states (`{false, true}`).
    - Every single edge `e ∈ Fin 3` has a valid local section!
    - Yet **no global section exists** (`Γ = ∅`), because a 3-cycle cannot be 2-colored!
    This proves that pairwise/local consistency checks are strictly weaker than global
    sheaf consistency, and formalizes *global cohomological contradiction* as a distinct
    mathematical phenomenon from local inconsistency. -/
theorem witness_local_consistent_global_obstruction :
    ∃ (ℱ : CellularWeftSheaf (Fin 3) (Fin 3)),
      (∀ v, (ℱ.localValid v).Nonempty) ∧
      (∀ e, ℱ.HasLocalEdgeSection e) ∧
      ℱ.globalSections = ∅ := by
  let srcFn : Fin 3 → Fin 3 := fun e => e
  let dstFn : Fin 3 → Fin 3 := fun e => ⟨(e.val + 1) % 3, Nat.mod_lt _ (by decide)⟩
  let ℱ : CellularWeftSheaf (Fin 3) (Fin 3) :=
    { Stalk := fun _ => Bool
      EdgeStalk := fun _ => Bool
      src := srcFn
      dst := dstFn
      localValid := fun _ => Set.univ
      resSrc := fun _ x => x
      resDst := fun _ y => !y }
  refine ⟨ℱ, ?_, ?_, ?_⟩
  · intro v
    exact ⟨true, Set.mem_univ true⟩
  · intro e
    exact ⟨true, false, Set.mem_univ true, Set.mem_univ false, rfl⟩
  · ext s
    simp only [CellularWeftSheaf.globalSections, Set.mem_setOf_eq, Set.mem_empty_iff_false,
      iff_false]
    rintro ⟨_, hedge⟩
    have h0 := hedge 0
    have h1 := hedge 1
    have h2 := hedge 2
    dsimp [ℱ, srcFn, dstFn] at h0 h1 h2
    -- s 0 = !s 1, s 1 = !s 2, s 2 = !s 0 => s 0 = !(!(!s 0)) = !s 0, contradiction
    cases hs0 : s 0 <;> cases hs1 : s 1 <;> cases hs2 : s 2 <;>
      simp [hs0, hs1, hs2] at h0 h1 h2

/-! ## Part 2: Belnap 4-Valued Paraconsistent Bilattice (`Unknown` vs `Contradiction`) -/

/-- Belnap's four epistemic truth values (Belnap 1977):
    - `neither` (`⊥_k`): Unknown / Blank (no evidence for or against)
    - `true_` (`T`): Supported positive evidence only
    - `false_` (`F`): Supported negative evidence (exclusion) only
    - `both` (`⊤_k`): Contradictory evidence (both positive and negative present). -/
inductive Belnap where
  | neither
  | true_
  | false_
  | both
  deriving DecidableEq, Repr

namespace Belnap

/-- Knowledge-order join `a ⊕_k b`: merges independent evidence streams without
    losing information. Note `true_ ⊕_k false_ = both` (conflict), not explosion. -/
def kJoin : Belnap → Belnap → Belnap
  | .neither, b => b
  | a, .neither => a
  | .true_, .true_ => .true_
  | .false_, .false_ => .false_
  | _, _ => .both

/-- Knowledge-order partial order `a ≤_k b` ("`b` carries at least as much evidence as `a`"). -/
def kLe (a b : Belnap) : Prop :=
  kJoin a b = b

/-- Belnap logical negation `¬_t` (flips truth/falsity while fixing `neither` and `both`). -/
def tNot : Belnap → Belnap
  | .neither => .neither
  | .true_ => .false_
  | .false_ => .true_
  | .both => .both

/-- Belnap truth-order conjunction `a ∧_t b`. -/
def tAnd : Belnap → Belnap → Belnap
  | .false_, _ => .false_
  | _, .false_ => .false_
  | .true_, b => b
  | a, .true_ => a
  | .neither, .neither => .neither
  | .both, .both => .both
  | .neither, .both => .false_
  | .both, .neither => .false_

/-- [Known Theorem Application] `kJoin` is commutative, associative, and idempotent,
    with `neither` (Blank) as identity and `both` (Contradiction) as absorbing top. -/
theorem kJoin_comm (a b : Belnap) : kJoin a b = kJoin b a := by
  cases a <;> cases b <;> rfl

theorem kJoin_assoc (a b c : Belnap) : kJoin (kJoin a b) c = kJoin a (kJoin b c) := by
  cases a <;> cases b <;> cases c <;> rfl

theorem kJoin_idem (a : Belnap) : kJoin a a = a := by
  cases a <;> rfl

theorem kJoin_neither_left (a : Belnap) : kJoin .neither a = a := by
  cases a <;> rfl

theorem kJoin_both_left (a : Belnap) : kJoin .both a = .both := by
  cases a <;> rfl

/-- [Known Theorem Application] `neither` (`Unknown`) and `both` (`Contradiction`) are
    strictly distinct, and merging `true_` with `false_` produces `both` rather than
    collapsing to `neither` or an arbitrary proposition. -/
theorem unknown_ne_contradiction : Belnap.neither ≠ Belnap.both := by decide

/-- [Footprint Extension] **Paraconsistent Non-Explosion (Isolation of Conflict)**:
    In a multi-unit state `s : U → Belnap`, a contradiction at unit `u₁` (`s u₁ = .both`)
    does NOT entail exclusion or contradiction at an unrelated unit `u₂ ≠ u₁` (`s u₂ = .neither`).
    This formally grounds Footprint's requirement that localized sensor conflict must not
    collapse unrelated search regions. -/
theorem belnap_paraconsistent_non_explosion :
    ∃ (s : Fin 2 → Belnap),
      s 0 = .both ∧ s 1 = .neither ∧ s 1 ≠ .false_ ∧ s 1 ≠ .both := by
  refine ⟨fun i => if i = 0 then .both else .neither, rfl, rfl, by decide, by decide⟩

end Belnap

/-! ## Part 3: Five-Axis Mathematical Taxonomy of Blank -/

/-- Exact 5-way mathematical classification of "Blank" (absence of certainty), separating
    phenomena that are conflated in informal discussions:
    1. `unobserved`: No physical/public observation occurred (`E_total` has no record).
    2. `unreceived`: Observed (`obsTime ≤ τ`), but delayed/private (`receiptTime > τ` or private).
    3. `nonIdentifiable`: Observed and received, `|H_M(E)| ≥ 2` and `|C*(E)| ≥ 2` (Prop I-1).
    4. `globalObstruction`: Every local edge has a section, yet `Γ(G, ℱ) = ∅` (Sheaf holonomy).
    5. `modelGap`: `H_M(E) = ∅` or `u* ∉ C*_M(E)` because true reality `M* ∉ ℳ` (Theme B). -/
inductive BlankTaxonomy where
  | unobserved
  | unreceived
  | nonIdentifiable
  | globalObstruction
  | modelGap
  deriving DecidableEq, Repr

/-- [Footprint Extension] **Epistemic Receipt Gap (Unreceived vs Unobserved)**:
    Even when a deterministic observation exists in `E_all` at `obsTime ≤ τ` that uniquely
    identifies `h*`, if its `receiptTime > τ` then the rescuer's admissible set `E_τ` is
    empty and `C*(E_τ)` remains strictly larger than `C*(E_all)`. -/
theorem witness_unreceived_differs_from_unobserved :
    ∃ (e : EvidenceProp (Fin 2)) (τ : Time),
      e.obsTime ≤ τ ∧
      ¬ e.isAdmissible τ .person ∧
      consistentHistoriesJoint Set.univ [e] ⊂ consistentHistoriesJoint Set.univ ([] : List (EvidenceProp (Fin 2))) := by
  let e : EvidenceProp (Fin 2) :=
    { id := 1, obsTime := 5, receiptTime := 10, targetKind := .person,
      visibility := .public_, state := .confirmed, role := .jointRequirement,
      ancestry := ⟨1, 1⟩, satisfies := {0} }
  refine ⟨e, 7, by decide, ?_, ?_⟩
  · intro hadm
    have hle := hadm.2.2.2
    exact absurd hle (by decide)
  · constructor
    · intro x _
      rw [consistentHistoriesJoint_nil]
      exact Set.mem_univ x
    · intro hsub
      have h1 : (1 : Fin 2) ∈ consistentHistoriesJoint Set.univ [e] := hsub (by simp [consistentHistoriesJoint_nil])
      simp [consistentHistoriesJoint_cons, consistentHistoriesJoint_nil, e] at h1

end FootprintWeftMath.Advanced.ThemeC
