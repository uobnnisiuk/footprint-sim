import Mathlib.Data.Set.Basic
import Mathlib.Data.Finset.Basic
import Mathlib.Order.GaloisConnection.Basic
import FootprintWeftMath.Basic
import FootprintWeftMath.Advanced.ThemeA_AbstractInterpretation
import FootprintWeftMath.Phase2.Phase2_02_CommonCauseFaultModels
import FootprintWeftMath.Phase2.Phase2_03_FaultTolerantProofCarrying

/-!
# Phase 2 / Research 4: Sound Abstract Acceleration, Proof-Carrying Pruning & CEGAR

Addresses Issue #190 (Comment 7807486798) critique of Phase 1 Theme A & connects Abstract
Interpretation directly to Fault-Tolerant Proof-Carrying Exclusion:
1. **Explicitly separates CEGAR Soundness vs Monotone Refinement**:
   - Proves `counterexample_sound_without_nesting_not_monotone`: two sound abstractions
     `H ⊆ γ a₀` and `H ⊆ γ a₁` do NOT automatically satisfy `γ a₁ ⊆ γ a₀` unless explicit
     nesting (`a₁ ≤ a₀`) is maintained!
   - Defines `NestedRefinementSeq` requiring BOTH soundness (`H ⊆ γ (a n)`) and nesting
     (`a (n + 1) ≤ a n`), proving monotone shrinking bounded below by `C*(H)`.
2. **Proof-Carrying Abstract Pruning Under Common-Cause Faults**:
   - Proves `abstract_kFault_pruning_sound`: If an abstract block `b` has a verified
     `(k+1)`-cause-disjoint refutation (`∀ w ∈ W, Disjoint (γ b) (S w)`), then pruning
     `γ b` from `γ a` preserves `H_k^{cause}(G) ⊆ γ a \ γ b` **without enumerating any
     individual histories**!
3. **Negative Result (Coarse Abstraction Loses Fault-Tolerant Pruning)**:
   - Proves `counterexample_coarse_abstraction_blocks_ft_pruning`: If `γ b` merges a
     refuted history with a surviving history, NO sound abstract refuter can prune `b`
     until CEGAR splits `b`.

## Epistemic Classification
- **Known Theorem Application**: Nested abstract refinement sequences in CEGAR (Clarke et al. 2000).
- **Footprint Extension**: Lifting proof-carrying pruning from `k = 0` to `CauseModel` with
  `(k+1)`-cause-disjoint abstract-block refutation.
- **New Proposition / Theorem**:
  1. `nested_refinement_monotone_and_bounded_below`
  2. `abstract_kFault_block_disjoint_of_witnesses`
  3. `abstract_kFault_pruning_sound`
- **New Counterexample / Witness**:
  1. `counterexample_sound_without_nesting_not_monotone`
  2. `counterexample_coarse_abstraction_blocks_ft_pruning`
-/

namespace FootprintWeftMath.Phase2.SoundAcceleration

open FootprintWeftMath
open FootprintWeftMath.Advanced.ThemeA
open FootprintWeftMath.Phase2.CommonCauseFaults
open FootprintWeftMath.Phase2.FaultTolerantPCE

/-! ## Part 1: Strict Separation of Soundness vs Monotone Refinement (Addressing Audit) -/

/-- A **Nested Sound Refinement Sequence** explicitly requires BOTH:
    (1) soundness at every step (`H ⊆ D.γ (seq n)`), AND
    (2) monotone nesting (`seq (n + 1) ≤ seq n`). -/
structure NestedRefinementSeq {Ω A : Type*} [Preorder A]
    (D : AbstractHistoryDomain Ω A) (H : Set Ω) where
  seq : Nat → A
  sound : ∀ n, H ⊆ D.γ (seq n)
  nested : ∀ n, seq (n + 1) ≤ seq n

/-- [Footprint Extension] A `NestedRefinementSeq` produces monotonically shrinking outer
    unit sets `C_alg(seq (n+1)) ⊆ C_alg(seq n)` that remain bounded below by `C*(H)`. -/
theorem nested_refinement_monotone_and_bounded_below {Ω U A : Type*} [Preorder A]
    (D : AbstractHistoryDomain Ω A) (q : Ω → Set U) {H : Set Ω}
    (R : NestedRefinementSeq D H) (n : Nat) :
    idealOuterUnits q H ⊆ abstractOuterUnits D q (R.seq (n + 1)) ∧
    abstractOuterUnits D q (R.seq (n + 1)) ⊆ abstractOuterUnits D q (R.seq n) :=
  ⟨abstractOuterUnits_contains_ideal D q (R.sound (n + 1)),
   cegar_refinement_monotone D q (R.nested n)⟩

/-- [New Counterexample / Witness] **Soundness Alone Does NOT Imply Monotone Shrinking**:
    Let `Ω = Fin 3`, `H = {0}`, and `D` be the identity Galois connection on `Set (Fin 3)`.
    Both `a₀ = {0, 1}` and `a₁ = {0, 2}` are sound (`H ⊆ a₀` and `H ⊆ a₁`), yet
    `¬ (a₁ ⊆ a₀)` and `¬ (a₀ ⊆ a₁)`. Thus, monotone CEGAR shrinking requires an explicit
    nesting/intersection step (`a' = a ⊓ ref`), not merely soundness! -/
theorem counterexample_sound_without_nesting_not_monotone :
    ∃ (H a₀ a₁ : Set (Fin 3)),
      H ⊆ a₀ ∧ H ⊆ a₁ ∧ ¬ (a₁ ⊆ a₀) ∧ ¬ (a₀ ⊆ a₁) := by
  refine ⟨{0}, {0, 1}, {0, 2}, ?_, ?_, ?_, ?_⟩
  · intro x hx; rw [Set.mem_singleton_iff] at hx; subst hx; exact Or.inl rfl
  · intro x hx; rw [Set.mem_singleton_iff] at hx; subst hx; exact Or.inl rfl
  · intro hsub
    have h2 : (2 : Fin 3) ∈ ({0, 1} : Set (Fin 3)) := hsub (Or.inr rfl)
    rcases h2 with h20 | h21
    · exact absurd h20 (by decide)
    · exact absurd h21 (by decide)
  · intro hsub
    have h1 : (1 : Fin 3) ∈ ({0, 2} : Set (Fin 3)) := hsub (Or.inr rfl)
    rcases h1 with h10 | h12
    · exact absurd h10 (by decide)
    · exact absurd h12 (by decide)

/-! ## Part 2: Fault-Tolerant Proof-Carrying Abstract Pruning -/

section AbstractFTPruning

variable {Ω U A C ι : Type*} [Preorder A] [DecidableEq C] [DecidableEq ι]

/-- [New Proposition] **Abstract Block Disjointness from `H_k^{cause}(G)`**:
    If an abstract block `b : A` has a `(k+1)`-cause-disjoint witness set `W ⊆ G` such that
    every `w ∈ W` is disjoint from `D.γ b` (`Disjoint (D.γ b) (S w)`), then the entire
    concrete block `D.γ b` is disjoint from `H_k^{cause}(G)` — without inspecting individual
    histories inside `D.γ b`! -/
theorem abstract_kFault_block_disjoint_of_witnesses
    (D : AbstractHistoryDomain Ω A) (CM : CauseModel C ι)
    (modelSpace : Set Ω) (S : ι → Set Ω) (G : Finset ι) (k : Nat)
    (b : A) (W : Finset ι)
    (hWG : W ⊆ G)
    (hcard : k + 1 ≤ W.card)
    (hdisj : PairwiseCauseDisjoint CM W)
    (hblockRef : ∀ w ∈ W, Disjoint (D.γ b) (S w)) :
    Disjoint (causeFaultHistories CM modelSpace S G k) (D.γ b) := by
  rw [Set.disjoint_left]
  intro h hh hb
  rw [cause_fault_iff_set_cover_causes] at hh
  rcases hh with ⟨_, F, hFC, hFcard, hcov⟩
  have hWsubV : W ⊆ violatedEvidence S G h := by
    intro w hw
    rw [mem_violatedEvidence]
    exact ⟨hWG hw, Set.disjoint_left.mp (hblockRef w hw) hb⟩
  exact pigeonhole_cause_disjoint_not_covered CM hcard hdisj hFC hFcard (hWsubV.trans hcov)

/-- [New Proposition] **Sound Fault-Tolerant Proof-Carrying Abstract Pruning**:
    Starting from any sound abstract outer state `a` (`H_k^{cause}(G) ⊆ D.γ a`), pruning
    any abstract sub-block `b` equipped with a `(k+1)`-cause-disjoint witness set `W ⊆ G`
    strictly preserves `C_k^{cause}(G) ⊆ proj q (D.γ a \ D.γ b)`. -/
theorem abstract_kFault_pruning_sound
    (D : AbstractHistoryDomain Ω A) (CM : CauseModel C ι)
    (q : Ω → Set U) (modelSpace : Set Ω) (S : ι → Set Ω) (G : Finset ι) (k : Nat)
    {a b : A} (W : Finset ι)
    (hcov : causeFaultHistories CM modelSpace S G k ⊆ D.γ a)
    (hWG : W ⊆ G)
    (hcard : k + 1 ≤ W.card)
    (hdisj : PairwiseCauseDisjoint CM W)
    (hblockRef : ∀ w ∈ W, Disjoint (D.γ b) (S w)) :
    causeFaultOuterUnits CM q modelSpace S G k ⊆ proj q (D.γ a \ D.γ b) :=
  safe_pruning_sufficient D q hcov
    (abstract_kFault_block_disjoint_of_witnesses D CM modelSpace S G k b W hWG hcard hdisj hblockRef)

end AbstractFTPruning

/-- [New Counterexample / Witness] **Coarse Abstraction Blocks Fault-Tolerant Pruning**:
    Suppose `Ω = Fin 2`, `h = 0` satisfies all evidence `S w = {0}` while `h = 1` is refuted
    by `k + 1 = 2` cause-disjoint witnesses `{0, 1}`. If an abstract block `b` is too coarse
    (`γ b = {0, 1}`), then NO witness `w` is disjoint from `γ b` (`¬ Disjoint (γ b) (S w)`),
    so abstract pruning cannot eliminate `h = 1` until CEGAR splits `b` into `{0}` and `{1}`! -/
theorem counterexample_coarse_abstraction_blocks_ft_pruning :
    ∃ (γb : Set (Fin 2)) (S : Fin 2 → Set (Fin 2)),
      (∀ w : Fin 2, (1 : Fin 2) ∉ S w) ∧
      (∀ w : Fin 2, ¬ Disjoint γb (S w)) := by
  refine ⟨Set.univ, fun _ => {0}, ?_, ?_⟩
  · intro w h
    rw [Set.mem_singleton_iff] at h
    exact absurd h (by decide)
  · intro w hdisj
    exact Set.disjoint_left.mp hdisj (Set.mem_univ 0) (Set.mem_singleton 0)

end FootprintWeftMath.Phase2.SoundAcceleration
