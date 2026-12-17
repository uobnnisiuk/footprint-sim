import Mathlib.Algebra.Ring.Defs
import Mathlib.Data.Finset.Basic
import FootprintWeftMath.Basic

/-!
# Theme F: Proof-Carrying Exclusion & Dual Provenance Semirings (Resolving NEX-6)

Formalizes Research Question F and Issue #190 NEX-6 / Proposal R-A:
1. **NEX-6 Formal Proof**: In ANY `Semiring K`, zero-absorption (`a * 0 = 0`) structurally
   destroys exclusion provenance when an excluded branch is annotated with `0`.
2. **Dual Provenance `(pos, neg)`**: Separates positive support provenance from negative
   exclusion provenance so excluded candidates retain their full refutation witness.
3. **Proof-Carrying Exclusion (`ExclusionCert` + Independent Verifier)**:
   Every exclusion of a confirmation unit `u` from `C_alg` must carry an explicit,
   machine-checkable certificate `cert` witnessing why every history `h ∈ Ω_fin` covering `u`
   is falsified by an admissible evidence item in `E`.
4. **Fail-Safe Retention Theorem**: Even if the upstream solver is completely untrusted,
   heuristic, or buggy, retaining every unit lacking a verified `ExclusionCert` guarantees
   `C*(E) ⊆ C_verified` with zero false exclusions!

## Epistemic Classification
- **Known Theorem Application**: Zero-absorption `a * 0 = 0` in any `Semiring K` (algebra),
  and the Proof-Carrying Code / certifying-algorithm paradigm (Necula 1997; McConnell et al. 2011).
- **Footprint Extension**: Formalizing NEX-6 directly as a non-injectivity / erasure theorem
  for positive provenance semirings, introducing `DualProvenance`, and defining an explicit
  decidable `ExclusionCert` + `verifyExclusion` for Footprint confirmation units.
- **New Proposition / Theorem**:
  1. `nex6_semiring_zero_absorption_erases_exclusion_provenance`: General algebraic proof
     that any two distinct provenance annotations `p₁ ≠ p₂` collapse identically under `* 0`.
  2. `verifyExclusion_sound`: `verifyExclusion Ω_fin q sat E u cert = true → u ∉ C*_fin(E)`.
  3. `proofCarrying_failsafe_retention`: For ANY untrusted solver, `C*_fin(E) ⊆ C_verified`.
- **New Counterexample / Witness**:
  1. `witness_dual_provenance_preserves_distinct_exclusions`: Dual provenance `(pos, neg)`
     distinguishes two distinct exclusion causes even when `pos = 0`.
  2. `witness_forged_cert_rejected_and_truth_retained`: A forged/invalid certificate from
     a buggy solver is rejected by `verifyExclusion`, keeping `u*` safely in `C_verified`.
-/

namespace FootprintWeftMath.Advanced.ThemeF

open FootprintWeftMath

/-! ## Part 1: Formal Proof of NEX-6 (Zero-Absorption Erasure in Positive Semirings) -/

/-- [Footprint Extension / NEX-6 Formalization]
    In ANY semiring `K`, multiplying any two distinct provenance tags `p₁ ≠ p₂` by the
    exclusion/annihilation value `0` yields `p₁ * 0 = p₂ * 0 = 0` (and `0 * p₁ = 0 * p₂ = 0`).
    Therefore, a standard single-channel positive provenance semiring (Green et al. 2007)
    cannot preserve *which* evidence caused a candidate to be excluded once its positive
    support becomes `0`. -/
theorem nex6_semiring_zero_absorption_erases_exclusion_provenance
    {K : Type*} [Semiring K] (p₁ p₂ : K) :
    p₁ * (0 : K) = p₂ * (0 : K) ∧ (0 : K) * p₁ = (0 : K) * p₂ := by
  simp

/-- Dual Provenance `(pos, neg)` over a semiring `K` (resolving NEX-6):
    - `pos`: positive support provenance (for candidate inclusion)
    - `neg`: negative refutation provenance (for candidate exclusion — NEVER annihilated
      when `pos = 0`). -/
structure DualProvenance (K : Type*) where
  pos : K
  neg : K
  deriving DecidableEq, Repr

/-- Sequential conjunction in Dual Provenance:
    positive support multiplies (`a.pos * b.pos`), while negative refutation *accumulates*
    additively (`a.neg + b.neg`), so an exclusion reason is never erased by `pos = 0`. -/
def DualProvenance.conj {K : Type*} [Mul K] [Add K]
    (a b : DualProvenance K) : DualProvenance K where
  pos := a.pos * b.pos
  neg := a.neg + b.neg

/-- [New Counterexample / Witness] Unlike a single semiring, `DualProvenance` preserves
    distinct exclusion reasons `r₁ ≠ r₂` even when positive support is `0`. -/
theorem witness_dual_provenance_preserves_distinct_exclusions :
    ∃ (d₁ d₂ : DualProvenance Nat),
      d₁.pos = 0 ∧ d₂.pos = 0 ∧ d₁ ≠ d₂ ∧
      (DualProvenance.conj ⟨1, 0⟩ d₁).neg ≠ (DualProvenance.conj ⟨1, 0⟩ d₂).neg := by
  refine ⟨⟨0, 1⟩, ⟨0, 2⟩, rfl, rfl, by decide, by decide⟩

/-! ## Part 2: Proof-Carrying Exclusion & Fail-Safe Independent Verifier -/

section ProofCarryingExclusion

variable {Ω U ι : Type*} [DecidableEq Ω] [DecidableEq U] [DecidableEq ι]

/-- An explicit, inspectable **Exclusion Certificate** for a confirmation unit `u : U`:
    provides a witness map `refuter : Ω → ι` naming, for each history `h ∈ Ω_fin` that
    could place the target at `u`, a specific evidence item `refuter h ∈ E` that falsifies `h`. -/
structure ExclusionCert (Ω ι : Type*) where
  refuter : Ω → ι

/-- Tiny, independent, decidable **Exclusion Verifier**:
    returns `true` iff for every history `h ∈ Ω_fin` with `u ∈ q h`, the cited refuter
    `e = cert.refuter h` is genuinely in the admissible evidence set `E` AND genuinely
    falsifies `h` (`sat e h = false`). -/
def verifyExclusion (Ω_fin : Finset Ω) (inUnit : Ω → U → Bool) (sat : ι → Ω → Bool)
    (E : Finset ι) (u : U) (cert : ExclusionCert Ω ι) : Bool :=
  decide (∀ h ∈ Ω_fin, inUnit h u = true →
    cert.refuter h ∈ E ∧ sat (cert.refuter h) h = false)

/-- Ideal finite outer confirmation-unit set `C*_fin(E)`:
    `u ∈ finIdealOuter ↔ ∃ h ∈ Ω_fin, (∀ e ∈ E, sat e h = true) ∧ inUnit h u = true`. -/
def finIdealOuter (Ω_fin : Finset Ω) (inUnit : Ω → U → Bool) (sat : ι → Ω → Bool)
    (E : Finset ι) : Set U :=
  {u | ∃ h ∈ Ω_fin, (∀ e ∈ E, sat e h = true) ∧ inUnit h u = true}

/-- [New Proposition] **Exclusion Verifier Soundness Theorem**:
    If the independent verifier accepts `cert` for unit `u`, then `u` is mathematically
    guaranteed NOT to be in `C*_fin(E)`. -/
theorem verifyExclusion_sound
    (Ω_fin : Finset Ω) (inUnit : Ω → U → Bool) (sat : ι → Ω → Bool)
    (E : Finset ι) (u : U) (cert : ExclusionCert Ω ι)
    (hver : verifyExclusion Ω_fin inUnit sat E u cert = true) :
    u ∉ finIdealOuter Ω_fin inUnit sat E := by
  rintro ⟨h, hhΩ, hsatAll, hin⟩
  unfold verifyExclusion at hver
  rw [decide_eq_true_eq] at hver
  rcases hver h hhΩ hin with ⟨heE, hfalse⟩
  have htrue := hsatAll (cert.refuter h) heE
  rw [hfalse] at htrue
  exact Bool.false_ne_true htrue

/-- **Proof-Carrying Verified Outer Set** given ANY untrusted solver
    `solver : U → Option (ExclusionCert Ω ι)`:
    a unit `u` is excluded ONLY IF `solver u = some cert` AND `verifyExclusion ... cert = true`.
    Otherwise `u` is fail-safely retained! -/
def verifiedOuterUnits (Ω_fin : Finset Ω) (inUnit : Ω → U → Bool) (sat : ι → Ω → Bool)
    (E : Finset ι) (solver : U → Option (ExclusionCert Ω ι)) : Set U :=
  {u | match solver u with
       | none => True
       | some cert => verifyExclusion Ω_fin inUnit sat E u cert = false}

/-- [New Proposition] **Fail-Safe Retention Theorem**:
    For **ANY** solver `solver` (even a completely buggy, heuristic, or adversarial solver),
    every unit `u ∈ C*_fin(E)` is guaranteed to remain in `verifiedOuterUnits ... solver`.
    Thus, solver bugs can cause over-retention (extra work), NEVER false exclusion of `u*`! -/
theorem proofCarrying_failsafe_retention
    (Ω_fin : Finset Ω) (inUnit : Ω → U → Bool) (sat : ι → Ω → Bool)
    (E : Finset ι) (solver : U → Option (ExclusionCert Ω ι)) :
    finIdealOuter Ω_fin inUnit sat E ⊆ verifiedOuterUnits Ω_fin inUnit sat E solver := by
  intro u hu
  simp only [verifiedOuterUnits, Set.mem_ofPred_eq]
  cases hsol : solver u with
  | none => trivial
  | some cert =>
    cases hv : verifyExclusion Ω_fin inUnit sat E u cert with
    | false => exact hv
    | true => exact absurd hu (verifyExclusion_sound Ω_fin inUnit sat E u cert hv)

/-- [New Counterexample / Witness] **Forged Certificate Rejected & Truth Retained**:
    An adversarial solver attempts to exclude the true unit `u* = 0` by fabricating a
    certificate citing evidence `e = 0` (which actually holds for `h* = 0`).
    `verifyExclusion` returns `false`, and `0` remains safely in `verifiedOuterUnits`. -/
theorem witness_forged_cert_rejected_and_truth_retained :
    ∃ (Ω_fin : Finset (Fin 2)) (inUnit : Fin 2 → Fin 2 → Bool)
      (sat : Fin 1 → Fin 2 → Bool) (E : Finset (Fin 1))
      (buggySolver : Fin 2 → Option (ExclusionCert (Fin 2) (Fin 1))),
      (0 : Fin 2) ∈ finIdealOuter Ω_fin inUnit sat E ∧
      verifyExclusion Ω_fin inUnit sat E 0 ⟨fun _ => 0⟩ = false ∧
      (0 : Fin 2) ∈ verifiedOuterUnits Ω_fin inUnit sat E buggySolver := by
  let Ω_fin : Finset (Fin 2) := {0, 1}
  let inUnit : Fin 2 → Fin 2 → Bool := fun h u => h == u
  let sat : Fin 1 → Fin 2 → Bool := fun _ h => h == 0
  let E : Finset (Fin 1) := {0}
  let buggySolver : Fin 2 → Option (ExclusionCert (Fin 2) (Fin 1)) :=
    fun _ => some ⟨fun _ => 0⟩
  have hmem : (0 : Fin 2) ∈ finIdealOuter Ω_fin inUnit sat E := by
    refine ⟨0, by decide, ?_, by decide⟩
    intro e _
    decide
  have hrej : verifyExclusion Ω_fin inUnit sat E 0 ⟨fun _ => 0⟩ = false := by
    decide
  refine ⟨Ω_fin, inUnit, sat, E, buggySolver, hmem, hrej, ?_⟩
  exact proofCarrying_failsafe_retention Ω_fin inUnit sat E buggySolver hmem

end ProofCarryingExclusion

end FootprintWeftMath.Advanced.ThemeF
