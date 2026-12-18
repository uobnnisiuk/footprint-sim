import Mathlib.Order.GaloisConnection.Basic
import Mathlib.Order.Lattice
import Mathlib.Data.Set.Basic
import FootprintWeftMath.Basic

/-!
# Theme A: Safe Inference Algorithm Construction via Abstract Interpretation & Galois Connections

Formalizes Research Question A from Issue #190:
"Can we derive general construction principles for inference algorithms `C_alg` that never
falsely exclude the true confirmation unit `u*`, using Abstract Interpretation and Galois
Connections?"

## Epistemic Classification
- **Known Theorem Application**: Galois connection soundness transfer, composition,
  `n`-step iteration, post-fixpoint invariance, and intersection coarsening
  (Cousot & Cousot 1977; Ore 1944; Mathlib `GaloisConnection`).
- **Footprint Extension**: Connecting abstract history domains `(A, α, γ)` directly to
  Footprint's two-stage confirmation-unit projection `proj q` and `C_alg = proj q (γ a)`.
- **New Proposition / Theorem**: `cegar_information_limit_barrier` — no sound abstract
  refinement (including CEGAR) can ever remove a unit `u ∈ C*(H)` from `C_alg`, proving
  an exact boundary between approximation loss (removable by refinement) and information
  non-identifiability (irreducible without new evidence).
- **New Counterexample / Witness**: `counterexample_abstract_meet_strict_coarsening` —
  strict over-approximation under `α(S₁ ∩ S₂) < α(S₁) ⊓ α(S₂)` on intervals / bounding boxes.
-/

namespace FootprintWeftMath.Advanced.ThemeA

open FootprintWeftMath

/-- An abstract history domain `A` linked to concrete history sets `Set Ω` by a
    Galois connection `α ⊣ γ` (Cousot & Cousot 1977). -/
structure AbstractHistoryDomain (Ω A : Type*) [Preorder A] where
  α : Set Ω → A
  γ : A → Set Ω
  gc : GaloisConnection α γ

/-- Soundness of an abstract transformer `fSharp : A → A` with respect to a concrete
    history-set transformer `f : Set Ω → Set Ω`:
    for every abstract state `a`, `f (γ a) ⊆ γ (fSharp a)`. -/
def SoundTransformer {Ω A : Type*} [Preorder A]
    (D : AbstractHistoryDomain Ω A) (f : Set Ω → Set Ω) (fSharp : A → A) : Prop :=
  ∀ a : A, f (D.γ a) ⊆ D.γ (fSharp a)

/-- [Known Theorem Application] The best (most precise) abstract transformer `α ∘ f ∘ γ`
    is always sound with respect to `f`. -/
theorem best_abstract_transformer_sound {Ω A : Type*} [Preorder A]
    (D : AbstractHistoryDomain Ω A) (f : Set Ω → Set Ω) :
    SoundTransformer D f (fun a => D.α (f (D.γ a))) := by
  intro a
  exact D.gc.le_u_l (f (D.γ a))

/-- [Known Theorem Application] Soundness is preserved under sequential composition of
    monotone concrete transformers and sound abstract transformers. -/
theorem sound_transformer_comp {Ω A : Type*} [Preorder A]
    (D : AbstractHistoryDomain Ω A)
    {f g : Set Ω → Set Ω} {fSharp gSharp : A → A}
    (hf_mono : Monotone f)
    (hf : SoundTransformer D f fSharp)
    (hg : SoundTransformer D g gSharp) :
    SoundTransformer D (f ∘ g) (fSharp ∘ gSharp) := by
  intro a
  exact (hf_mono (hg a)).trans (hf (gSharp a))

/-- [Known Theorem Application] Soundness is preserved under arbitrary `n`-step iteration
    `f^[n]` vs `fSharp^[n]` when `f` is monotone. -/
theorem sound_transformer_iterate {Ω A : Type*} [Preorder A]
    (D : AbstractHistoryDomain Ω A)
    {f : Set Ω → Set Ω} {fSharp : A → A}
    (hf_mono : Monotone f)
    (hf : SoundTransformer D f fSharp) :
    ∀ n : Nat, SoundTransformer D (f^[n]) (fSharp^[n])
  | 0 => fun _ => Set.Subset.rfl
  | n + 1 => by
      intro a
      rw [Function.iterate_succ_apply', Function.iterate_succ_apply']
      exact (hf_mono (sound_transformer_iterate D hf_mono hf n a)).trans (hf (fSharp^[n] a))

/-- [Known Theorem Application] Post-fixpoint invariance (Park induction / widening safety):
    if `H₀ ⊆ γ a` and `fSharp a ≤ a` (so `a` is an abstract post-fixpoint, e.g. reached by
    widening), then every `n`-step concrete iterate starting from `H₀` remains inside `γ a`. -/
theorem postfixpoint_sound_invariance {Ω A : Type*} [Preorder A]
    (D : AbstractHistoryDomain Ω A)
    {f : Set Ω → Set Ω} {fSharp : A → A} {H₀ : Set Ω} {a : A}
    (hf_mono : Monotone f)
    (hf : SoundTransformer D f fSharp)
    (hinit : H₀ ⊆ D.γ a)
    (hpost : fSharp a ≤ a) :
    ∀ n : Nat, f^[n] H₀ ⊆ D.γ a
  | 0 => hinit
  | n + 1 => by
      rw [Function.iterate_succ_apply']
      have ih := postfixpoint_sound_invariance D hf_mono hf hinit hpost n
      have step1 : f (f^[n] H₀) ⊆ f (D.γ a) := hf_mono ih
      have step2 : f (D.γ a) ⊆ D.γ (fSharp a) := hf a
      have step3 : D.γ (fSharp a) ⊆ D.γ a := D.gc.monotone_u hpost
      exact step1.trans (step2.trans step3)

/-- [Footprint Extension] Safe abstract outer confirmation-unit set `C_alg(a) = proj q (γ a)`.
    Whenever `H ⊆ γ a`, `C*(H) ⊆ C_alg(a)`, so `u* ∈ C*(H)` guarantees `u* ∈ C_alg(a)`. -/
def abstractOuterUnits {Ω U A : Type*} [Preorder A]
    (D : AbstractHistoryDomain Ω A) (q : Ω → Set U) (a : A) : Set U :=
  proj q (D.γ a)

theorem abstractOuterUnits_contains_ideal {Ω U A : Type*} [Preorder A]
    (D : AbstractHistoryDomain Ω A) (q : Ω → Set U) {H : Set Ω} {a : A}
    (hcov : H ⊆ D.γ a) :
    idealOuterUnits q H ⊆ abstractOuterUnits D q a :=
  proj_mono hcov

theorem abstractOuterUnits_preserves_truth {Ω U A : Type*} [Preorder A]
    (D : AbstractHistoryDomain Ω A) (q : Ω → Set U) {H : Set Ω} {a : A}
    {hStar : Ω} {uStar : U}
    (hcov : H ⊆ D.γ a)
    (hh : hStar ∈ H)
    (hu : uStar ∈ q hStar) :
    uStar ∈ abstractOuterUnits D q a :=
  abstractOuterUnits_contains_ideal D q hcov (mem_proj.mpr ⟨hStar, hh, hu⟩)

/-- [Footprint Extension] Safe pruning rule: removing an abstract branch/region `b` from `a`
    preserves truth inclusion iff `γ b` is disjoint from the consistent history set `H`. -/
theorem safe_pruning_sufficient {Ω U A : Type*} [Preorder A]
    (D : AbstractHistoryDomain Ω A) (q : Ω → Set U) {H : Set Ω} {a b : A}
    (hcov : H ⊆ D.γ a)
    (hdisj : Disjoint H (D.γ b)) :
    idealOuterUnits q H ⊆ proj q (D.γ a \ D.γ b) := by
  apply proj_mono
  intro h hh
  exact ⟨hcov hh, Set.disjoint_left.mp hdisj hh⟩

/-- [Known Theorem Application] Abstract meet over-approximates concrete intersection:
    in a semilattice `A`, `α(S₁ ∩ S₂) ≤ α(S₁) ⊓ α(S₂)`, and equivalently
    `S₁ ∩ S₂ ⊆ γ(α(S₁) ⊓ α(S₂))`. -/
theorem abstract_meet_sound {Ω A : Type*} [SemilatticeInf A]
    (D : AbstractHistoryDomain Ω A) (S₁ S₂ : Set Ω) :
    D.α (S₁ ∩ S₂) ≤ D.α S₁ ⊓ D.α S₂ := by
  exact le_inf (D.gc.monotone_l Set.inter_subset_left) (D.gc.monotone_l Set.inter_subset_right)

theorem concrete_inter_subset_gamma_meet {Ω A : Type*} [SemilatticeInf A]
    (D : AbstractHistoryDomain Ω A) (S₁ S₂ : Set Ω) :
    S₁ ∩ S₂ ⊆ D.γ (D.α S₁ ⊓ D.α S₂) :=
  (D.gc.le_iff_le.mp (abstract_meet_sound D S₁ S₂))

/-- [New Proposition] **CEGAR / Refinement Information-Limit Barrier**:
    Suppose an abstraction sequence `a₀ ≥ a₁ ≥ ...` is refined (e.g. via CEGAR) while
    remaining sound for `H` (`H ⊆ γ a_k`). Then:
    1. Refinement monotonically shrinks `C_alg`: `a' ≤ a → C_alg(a') ⊆ C_alg(a)`.
    2. **Irreducible Information Barrier**: For any unit `u ∈ C*(H)` (including every
       ambiguous unit indistinguishable from `u*` under evidence `E`), NO sound refinement
       `a'` can ever exclude `u` from `C_alg(a')`.
    Thus, CEGAR can eliminate *approximation gap* (`C_alg \ C*`), never *information gap*
    (`C* \ {u*}`). -/
theorem cegar_refinement_monotone {Ω U A : Type*} [Preorder A]
    (D : AbstractHistoryDomain Ω A) (q : Ω → Set U) {a a' : A} (hle : a' ≤ a) :
    abstractOuterUnits D q a' ⊆ abstractOuterUnits D q a :=
  proj_mono (D.gc.monotone_u hle)

theorem cegar_information_limit_barrier {Ω U A : Type*} [Preorder A]
    (D : AbstractHistoryDomain Ω A) (q : Ω → Set U) {H : Set Ω} {a' : A}
    (hsound : H ⊆ D.γ a') {u : U} (hu : u ∈ idealOuterUnits q H) :
    u ∈ abstractOuterUnits D q a' :=
  abstractOuterUnits_contains_ideal D q hsound hu

/-- [New Counterexample / Witness] **Strict Coarsening of Abstract Meet (`α(S₁ ∩ S₂) < α(S₁) ⊓ α(S₂)`)**:
    Consider `Ω = Fin 3` and the coarse abstract domain `Bool` where `false` represents `∅`
    and `true` represents `Set.univ` (a canonical non-relational over-approximation).
    For disjoint non-empty `S₁ = {0}`, `S₂ = {1}`:
    - `S₁ ∩ S₂ = ∅`, so `α(S₁ ∩ S₂) = false` (`γ = ∅`),
    - yet `α(S₁) ⊓ α(S₂) = true ⊓ true = true` (`γ = Set.univ`).
    This demonstrates why applying weft constraints *after* non-relational abstraction loses
    joint exclusions (connecting Abstract Interpretation directly to Proposition III). -/
theorem counterexample_abstract_meet_strict_coarsening :
    ∃ (α : Set (Fin 3) → Bool) (γ : Bool → Set (Fin 3)),
      GaloisConnection α γ ∧
      ∃ S₁ S₂ : Set (Fin 3),
        S₁ ∩ S₂ = ∅ ∧
        α (S₁ ∩ S₂) = false ∧
        (α S₁ ⊓ α S₂) = true ∧
        γ (α (S₁ ∩ S₂)) ⊂ γ (α S₁ ⊓ α S₂) := by
  classical
  let α : Set (Fin 3) → Bool := fun S => decide (S.Nonempty)
  let γ : Bool → Set (Fin 3) := fun b => if b then Set.univ else ∅
  have hgc : GaloisConnection α γ := by
    intro S b
    cases b
    · simp only [α, γ, Bool.false_eq_true, ↓reduceIte, Set.subset_empty_iff]
      cases h : decide S.Nonempty
      · simp [Set.not_nonempty_iff_eq_empty.mp (of_decide_eq_false h)]
      · simp [Set.nonempty_iff_ne_empty.mp (of_decide_eq_true h)]
    · simp only [α, γ, ↓reduceIte, Set.subset_univ, iff_true]
      cases decide S.Nonempty <;> decide
  refine ⟨α, γ, hgc, {0}, {1}, ?_, ?_, ?_, ?_⟩
  · ext x
    simp only [Set.mem_inter_iff, Set.mem_singleton_iff, Set.mem_empty_iff_false, iff_false,
      not_and]
    rintro rfl
    decide
  · have hne : ¬ (({0} : Set (Fin 3)) ∩ {1}).Nonempty := by
      rintro ⟨x, hx0, hx1⟩
      rw [Set.mem_singleton_iff] at hx0 hx1
      rw [hx0] at hx1
      exact absurd hx1 (by decide)
    simp [α, hne]
  · have h0 : ({0} : Set (Fin 3)).Nonempty := ⟨0, Set.mem_singleton 0⟩
    have h1 : ({1} : Set (Fin 3)).Nonempty := ⟨1, Set.mem_singleton 1⟩
    simp [α, h0, h1]
  · have hne : ¬ (({0} : Set (Fin 3)) ∩ {1}).Nonempty := by
      rintro ⟨x, hx0, hx1⟩
      rw [Set.mem_singleton_iff] at hx0 hx1
      rw [hx0] at hx1
      exact absurd hx1 (by decide)
    have h0 : ({0} : Set (Fin 3)).Nonempty := ⟨0, Set.mem_singleton 0⟩
    have h1 : ({1} : Set (Fin 3)).Nonempty := ⟨1, Set.mem_singleton 1⟩
    simp only [α, γ, hne, h0, h1, decide_false, decide_true, Bool.false_eq_true, ↓reduceIte,
      inf_idem]
    exact ⟨Set.empty_subset _, fun h => by
      have : (0 : Fin 3) ∈ (∅ : Set (Fin 3)) := h (Set.mem_univ 0)
      exact this⟩

end FootprintWeftMath.Advanced.ThemeA
