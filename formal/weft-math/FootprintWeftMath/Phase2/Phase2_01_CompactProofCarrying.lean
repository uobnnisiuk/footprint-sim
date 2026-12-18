import Mathlib.Data.Set.Basic
import Mathlib.Data.Finset.Basic
import Mathlib.Order.GaloisConnection.Basic
import FootprintWeftMath.Basic

/-!
# Phase 2 / Research 1: Context-Bound Compact Proof-Carrying Exclusion

Addresses Issue #190 (Comment 7807486798) critique of Phase 1 Theme F:
Phase 1's `verifyExclusion` iterated over `h ∈ Ω_fin`, which re-ran finite history
enumeration (`O(|Ω|)`). Here we separate:
1. **Oracle re-enumeration** (`O(|Ω|)`), vs.
2. **Compact Certificate Verification** (`O(1)` for a direct unit refuter or `O(|blocks|)`
   for an abstract-partition certificate), which works over **arbitrary (even infinite)**
   history spaces `Ω` without enumerating histories!

Additionally, every certificate is bound to an explicit `QueryContext`:
`(modelId, cutoffTime τ, targetKind, targetTime t, unit u)`, ensuring that:
- Stale certificates (after evidence retraction) are rejected,
- Wrong-cutoff (`receiptTime > τ`) or wrong-entity (`Device` vs `Person`) certificates
  are rejected,
- Valid certificates remain reusable under monotone evidence addition,
- Untrusted / buggy / timed-out solvers NEVER cause false exclusion of `C*_t(E)`.

## Epistemic Classification
- **Known Theorem Application**: Proof-Carrying Code / certifying-algorithm separation
  between untrusted solver and small trusted verifier (Necula 1997; McConnell et al. 2011).
- **Footprint Extension**: Binding exclusion certificates to Footprint's full query context
  `(modelId, τ, EntityKind, t, u)` and admissibility semantics (`public_`, `confirmed`,
  `receiptTime ≤ τ`).
- **New Proposition / Theorem**:
  1. `verifyCompactCert_sound`: Soundness over arbitrary (potentially infinite) `Ω`.
  2. `compact_failsafe_retention`: Unconditional `C*_t(E) ⊆ C_verified` for ANY solver.
  3. `compactCert_reusable_under_addition`: Monotone reuse when new evidence arrives.
- **New Counterexample / Witness**:
  1. `counterexample_retraction_invalidates_cert`: Evidence retraction invalidates a
     previously valid certificate and forces retention.
  2. `counterexample_device_or_future_cert_rejected`: A `Device` or future-receipt
     certificate is rejected for `(Person, τ)`.
-/

namespace FootprintWeftMath.Phase2.CompactPCE

open FootprintWeftMath

/-- Explicit query context binding a certificate to a specific Footprint query. -/
structure QueryContext (U : Type*) where
  modelId : Nat
  cutoffTime : Time
  targetKind : EntityKind
  targetTime : Time
  unit : U
  deriving DecidableEq, Repr

/-- Metadata of an evidence item checked by the independent verifier. -/
structure VerifiableEvidenceMeta (ι : Type*) where
  id : ι
  obsTime : Time
  receiptTime : Time
  targetKind : EntityKind
  visibility : Visibility
  state : EvidenceState
  deriving DecidableEq, Repr

/-- Decidable admissibility predicate checked by the verifier at `(τ, kind)`. -/
def VerifiableEvidenceMeta.isAdmissibleB {ι : Type*} (m : VerifiableEvidenceMeta ι)
    (τ : Time) (kind : EntityKind) : Bool :=
  (m.visibility == .public_) &&
  (m.state == .confirmed) &&
  (m.targetKind == kind) &&
  decide (m.receiptTime ≤ τ)

/-- A **Compact Exclusion Certificate** that does NOT enumerate individual histories `h ∈ Ω`:
    - `directUnitRefuter`: A single admissible evidence item `e` whose unit-level lemma
      refutes every history placing the target at `ctx.unit`. Verification cost: `O(1)`.
    - `abstractPartition`: A finite list of abstract blocks `blocks : List A` that cover
      `{h ∈ Ω_M | ctx.unit ∈ q h}`, together with a cited refuter `refuterOf a` for each
      block. Verification cost: `O(|blocks|)`, independent of `|Ω_M|`. -/
inductive CompactCertBody (A ι : Type*) where
  | directUnitRefuter (evId : ι)
  | abstractPartition (blocks : List (A × ι))
  deriving DecidableEq, Repr

/-- A context-bound compact exclusion certificate. -/
structure CompactExclusionCert (U A ι : Type*) where
  ctx : QueryContext U
  body : CompactCertBody A ι
  deriving DecidableEq, Repr

section CompactVerifier

variable {Ω U A ι : Type*} [DecidableEq U] [DecidableEq ι]

/-- Trusted semantic contract of the small verifier's atomic checkers (checked independently
    of any untrusted solver, e.g. by interval/reachability bounds or exact lemmas):
    - `unitRefutedBy e u = true → ∀ h ∈ Ω_M, u ∈ q h → h ∉ S e`
    - `blockRefutedBy a e = true → ∀ h ∈ γ a, h ∉ S e`
    - `coversUnitFiber blocks u = true → ∀ h ∈ Ω_M, u ∈ q h → ∃ a ∈ blocks, h ∈ γ a`. -/
structure AtomicCheckerContract (Ω U A ι : Type*) where
  modelSpace : Set Ω
  q : Ω → Set U
  sat : ι → Set Ω
  γ : A → Set Ω
  unitRefutedBy : ι → U → Bool
  blockRefutedBy : A → ι → Bool
  coversUnitFiber : List A → U → Bool
  unitRefuted_sound : ∀ e u, unitRefutedBy e u = true →
    ∀ h ∈ modelSpace, u ∈ q h → h ∉ sat e
  blockRefuted_sound : ∀ a e, blockRefutedBy a e = true →
    ∀ h ∈ γ a, h ∉ sat e
  coversUnitFiber_sound : ∀ blocks u, coversUnitFiber blocks u = true →
    ∀ h ∈ modelSpace, u ∈ q h → ∃ a ∈ blocks, h ∈ γ a

/-- Executable, decidable check that evidence `eId` is present in the active evidence list `E`
    and satisfies admissibility for `(ctx.cutoffTime, ctx.targetKind)`. -/
def isAdmissibleIn (E : List (VerifiableEvidenceMeta ι))
    (τ : Time) (kind : EntityKind) (eId : ι) : Bool :=
  E.any (fun m => (m.id == eId) && m.isAdmissibleB τ kind)

/-- **Executable Compact Exclusion Verifier** (runs in `O(|E|)` for direct refuter or
    `O(|blocks| * |E|)` for abstract partition — NEVER enumerates `Ω`!). -/
def verifyCompactCert (C : AtomicCheckerContract Ω U A ι)
    (E : List (VerifiableEvidenceMeta ι))
    (expectedCtx : QueryContext U)
    (cert : CompactExclusionCert U A ι) : Bool :=
  if cert.ctx == expectedCtx then
    match cert.body with
    | .directUnitRefuter eId =>
        isAdmissibleIn E expectedCtx.cutoffTime expectedCtx.targetKind eId &&
        C.unitRefutedBy eId expectedCtx.unit
    | .abstractPartition pairs =>
        C.coversUnitFiber (pairs.map Prod.fst) expectedCtx.unit &&
        pairs.all (fun p =>
          isAdmissibleIn E expectedCtx.cutoffTime expectedCtx.targetKind p.2 &&
          C.blockRefutedBy p.1 p.2)
  else
    false

/-- Ideal consistent history set for all admissible evidence items in `E` at `(τ, kind)`. -/
def admissibleHistories (C : AtomicCheckerContract Ω U A ι)
    (E : List (VerifiableEvidenceMeta ι)) (τ : Time) (kind : EntityKind) : Set Ω :=
  {h ∈ C.modelSpace | ∀ m ∈ E, m.isAdmissibleB τ kind = true → h ∈ C.sat m.id}

/-- Ideal outer unit set `C*(E, τ, kind)` over arbitrary (possibly infinite) `Ω`. -/
def idealAdmissibleUnits (C : AtomicCheckerContract Ω U A ι)
    (E : List (VerifiableEvidenceMeta ι)) (τ : Time) (kind : EntityKind) : Set U :=
  proj C.q (admissibleHistories C E τ kind)

lemma isAdmissibleIn_true_iff {E : List (VerifiableEvidenceMeta ι)} {τ : Time}
    {kind : EntityKind} {eId : ι} :
    isAdmissibleIn E τ kind eId = true ↔
      ∃ m ∈ E, m.id = eId ∧ m.isAdmissibleB τ kind = true := by
  simp [isAdmissibleIn]

/-- [New Proposition] **Compact Verifier Soundness Theorem (Arbitrary `Ω`)**:
    If `verifyCompactCert` returns `true`, then `expectedCtx.unit ∉ C*(E, τ, kind)` —
    holding even when `Ω` is huge or infinite, without enumerating `Ω`. -/
theorem verifyCompactCert_sound (C : AtomicCheckerContract Ω U A ι)
    (E : List (VerifiableEvidenceMeta ι))
    (expectedCtx : QueryContext U)
    (cert : CompactExclusionCert U A ι)
    (hver : verifyCompactCert C E expectedCtx cert = true) :
    expectedCtx.unit ∉ idealAdmissibleUnits C E expectedCtx.cutoffTime expectedCtx.targetKind := by
  rcases cert with ⟨ctx, body⟩
  unfold verifyCompactCert at hver
  dsimp only at hver
  by_cases hctx : (ctx == expectedCtx) = true
  · rw [if_pos hctx] at hver
    cases body with
    | directUnitRefuter eId =>
      simp only [Bool.and_eq_true] at hver
      rcases hver with ⟨hadm, href⟩
      rcases isAdmissibleIn_true_iff.mp hadm with ⟨m, hmE, rfl, hmadm⟩
      rintro hu
      rcases mem_proj.mp hu with ⟨h, ⟨hmod, hsatAll⟩, huq⟩
      have hsat : h ∈ C.sat m.id := hsatAll m hmE hmadm
      exact C.unitRefuted_sound m.id expectedCtx.unit href h hmod huq hsat
    | abstractPartition pairs =>
      simp only [Bool.and_eq_true, List.all_eq_true] at hver
      rcases hver with ⟨hcov, hall⟩
      rintro hu
      rcases mem_proj.mp hu with ⟨h, ⟨hmod, hsatAll⟩, huq⟩
      rcases C.coversUnitFiber_sound (pairs.map Prod.fst) expectedCtx.unit hcov h hmod huq with
        ⟨a, haMem, hha⟩
      rcases List.mem_map.mp haMem with ⟨p, hpMem, rfl⟩
      have hp := hall p hpMem
      rcases hp with ⟨hadm, href⟩
      rcases isAdmissibleIn_true_iff.mp hadm with ⟨m, hmE, hmid, hmadm⟩
      have hsat : h ∈ C.sat p.2 := hmid ▸ hsatAll m hmE hmadm
      exact C.blockRefuted_sound p.1 p.2 href h hha hsat
  · rw [if_neg hctx] at hver
    exact absurd hver (by decide)

/-- **Fail-Safe Verified Outer Set** for an untrusted solver (which may return `none` on
    timeout/failure or return an arbitrary forged/stale certificate). -/
def verifiedCompactOuterUnits (C : AtomicCheckerContract Ω U A ι)
    (E : List (VerifiableEvidenceMeta ι))
    (modelId : Nat) (τ : Time) (kind : EntityKind) (t : Time)
    (solver : U → Option (CompactExclusionCert U A ι)) : Set U :=
  {u | match solver u with
       | none => True
       | some cert =>
           verifyCompactCert C E ⟨modelId, τ, kind, t, u⟩ cert = false}

/-- [New Proposition] **Fail-Safe Retention Under Untrusted / Timed-Out Solvers**:
    For ANY solver `solver` (including adversarial, buggy, or timed-out returning `none`),
    `C*(E, τ, kind) ⊆ verifiedCompactOuterUnits ... solver`. -/
theorem compact_failsafe_retention (C : AtomicCheckerContract Ω U A ι)
    (E : List (VerifiableEvidenceMeta ι))
    (modelId : Nat) (τ : Time) (kind : EntityKind) (t : Time)
    (solver : U → Option (CompactExclusionCert U A ι)) :
    idealAdmissibleUnits C E τ kind ⊆
      verifiedCompactOuterUnits C E modelId τ kind t solver := by
  intro u hu
  simp only [verifiedCompactOuterUnits, Set.mem_ofPred_eq]
  cases hsol : solver u with
  | none => trivial
  | some cert =>
    cases hv : verifyCompactCert C E ⟨modelId, τ, kind, t, u⟩ cert with
    | false => exact hv
    | true => exact absurd hu (verifyCompactCert_sound C E ⟨modelId, τ, kind, t, u⟩ cert hv)

/-- [New Proposition] **Certificate Reusability Under Monotone Evidence Addition**:
    Adding a new evidence item `mNew` to `E` NEVER invalidates a previously verified
    compact certificate! -/
theorem compactCert_reusable_under_addition (C : AtomicCheckerContract Ω U A ι)
    (E : List (VerifiableEvidenceMeta ι)) (mNew : VerifiableEvidenceMeta ι)
    (expectedCtx : QueryContext U) (cert : CompactExclusionCert U A ι)
    (hver : verifyCompactCert C E expectedCtx cert = true) :
    verifyCompactCert C (mNew :: E) expectedCtx cert = true := by
  have hadm_cons : ∀ eId,
      isAdmissibleIn E expectedCtx.cutoffTime expectedCtx.targetKind eId = true →
      isAdmissibleIn (mNew :: E) expectedCtx.cutoffTime expectedCtx.targetKind eId = true := by
    intro eId h
    rcases isAdmissibleIn_true_iff.mp h with ⟨m, hmE, hid, hmadm⟩
    exact isAdmissibleIn_true_iff.mpr ⟨m, List.mem_cons_of_mem mNew hmE, hid, hmadm⟩
  rcases cert with ⟨ctx, body⟩
  unfold verifyCompactCert at hver ⊢
  dsimp only at hver ⊢
  by_cases hctx : (ctx == expectedCtx) = true
  · rw [if_pos hctx] at hver ⊢
    cases body with
    | directUnitRefuter eId =>
      simp only [Bool.and_eq_true] at hver ⊢
      exact ⟨hadm_cons eId hver.1, hver.2⟩
    | abstractPartition pairs =>
      simp only [Bool.and_eq_true, List.all_eq_true] at hver ⊢
      refine ⟨hver.1, fun p hp => ?_⟩
      have hpv := hver.2 p hp
      exact ⟨hadm_cons p.2 hpv.1, hpv.2⟩
  · rw [if_neg hctx] at hver
    exact absurd hver (by decide)

end CompactVerifier

/-- [New Counterexample / Witness] **Evidence Retraction Invalidates Certificate**:
    A certificate valid under `E = [m₀]` is rejected after `m₀` is retracted (`E' = []`). -/
theorem counterexample_retraction_invalidates_cert :
    ∃ (C : AtomicCheckerContract (Fin 2) (Fin 2) Unit (Fin 1))
      (m₀ : VerifiableEvidenceMeta (Fin 1))
      (ctx : QueryContext (Fin 2))
      (cert : CompactExclusionCert (Fin 2) Unit (Fin 1)),
      verifyCompactCert C [m₀] ctx cert = true ∧
      verifyCompactCert C [] ctx cert = false := by
  let C : AtomicCheckerContract (Fin 2) (Fin 2) Unit (Fin 1) :=
    { modelSpace := Set.univ
      q := fun h => {h}
      sat := fun _ => {0}
      γ := fun _ => Set.univ
      unitRefutedBy := fun _ u => u == 1
      blockRefutedBy := fun _ _ => false
      coversUnitFiber := fun _ _ => false
      unitRefuted_sound := by
        intro _ u href h _ huq hsat
        simp only [beq_iff_eq] at href
        subst href
        rw [Set.mem_singleton_iff] at huq hsat
        rw [hsat] at huq
        exact absurd huq (by decide)
      blockRefuted_sound := by intro _ _ h; simp at h
      coversUnitFiber_sound := by intro _ _ h; simp at h }
  let m₀ : VerifiableEvidenceMeta (Fin 1) :=
    { id := 0, obsTime := 1, receiptTime := 2, targetKind := .person,
      visibility := .public_, state := .confirmed }
  let ctx : QueryContext (Fin 2) := ⟨1, 5, .person, 10, 1⟩
  let cert : CompactExclusionCert (Fin 2) Unit (Fin 1) := ⟨ctx, .directUnitRefuter 0⟩
  exact ⟨C, m₀, ctx, cert, by decide, by decide⟩

/-- [New Counterexample / Witness] **Wrong-Entity (`Device`) or Future-Receipt (`receiptTime > τ`)
    Certificate Rejected**:
    Even if the underlying lemma holds, the verifier rejects any certificate whose cited
    evidence is for `Device` (when querying `Person`) or received after cutoff `τ`. -/
theorem counterexample_device_or_future_cert_rejected :
    ∃ (C : AtomicCheckerContract (Fin 2) (Fin 2) Unit (Fin 2))
      (mDev mFut : VerifiableEvidenceMeta (Fin 2))
      (ctx : QueryContext (Fin 2)),
      verifyCompactCert C [mDev, mFut] ctx ⟨ctx, .directUnitRefuter 0⟩ = false ∧
      verifyCompactCert C [mDev, mFut] ctx ⟨ctx, .directUnitRefuter 1⟩ = false := by
  let C : AtomicCheckerContract (Fin 2) (Fin 2) Unit (Fin 2) :=
    { modelSpace := Set.univ
      q := fun h => {h}
      sat := fun _ => {0}
      γ := fun _ => Set.univ
      unitRefutedBy := fun _ u => u == 1
      blockRefutedBy := fun _ _ => false
      coversUnitFiber := fun _ _ => false
      unitRefuted_sound := by
        intro _ u href h _ huq hsat
        simp only [beq_iff_eq] at href
        subst href
        rw [Set.mem_singleton_iff] at huq hsat
        rw [hsat] at huq
        exact absurd huq (by decide)
      blockRefuted_sound := by intro _ _ h; simp at h
      coversUnitFiber_sound := by intro _ _ h; simp at h }
  let mDev : VerifiableEvidenceMeta (Fin 2) :=
    { id := 0, obsTime := 1, receiptTime := 2, targetKind := .device,
      visibility := .public_, state := .confirmed }
  let mFut : VerifiableEvidenceMeta (Fin 2) :=
    { id := 1, obsTime := 1, receiptTime := 10, targetKind := .person,
      visibility := .public_, state := .confirmed }
  let ctx : QueryContext (Fin 2) := ⟨1, 5, .person, 10, 1⟩
  exact ⟨C, mDev, mFut, ctx, by decide, by decide⟩

end FootprintWeftMath.Phase2.CompactPCE
