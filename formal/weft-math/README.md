# Footprint Weft Mathematical Foundations — Lean 4 Formalization

Machine-checked Lean 4 / Mathlib formalization and critical mathematical audit of
[`docs/weft-mathematical-foundations.md`](../../docs/weft-mathematical-foundations.md)
(Research Issue [#142](https://github.com/uobnnisiuk/footprint-sim/issues/142),
PR [#144](https://github.com/uobnnisiuk/footprint-sim/pull/144), Linear `UOB-96`).

This project lives in `formal/weft-math/` and is completely independent of Footprint's `.NET 8` solution (`FootprintSim.sln`), simulation code, and existing CI workflows.

## Toolchain & Pinned Dependencies

- **Lean 4**: `leanprover/lean4:v4.37.0` (pinned in `lean-toolchain`)
- **Mathlib 4**: `v4.37.0` (pinned in `lakefile.toml` and locked with exact commits in `lake-manifest.json`)
- **Proof hygiene**: Zero `sorry`, zero `admit`, zero `sorryAx`, zero custom axioms. Every theorem and counterexample is audited in `FootprintWeftMath/AxiomAudit.lean`.

## Clean-Environment Reproduction Steps

### 1. Install `elan` (if not already installed)

On K8 (`/home/higuchi/gemini-workspace`), reuse the shared installation:

```bash
source /home/higuchi/gemini-workspace/tools/lean4/env.sh
```

On a fresh Linux/macOS machine:

```bash
curl -sSf https://raw.githubusercontent.com/leanprover/elan/master/elan-init.sh | sh -s -- -y --default-toolchain none
export PATH="$HOME/.elan/bin:$PATH"
```

### 2. Fetch Prebuilt Mathlib Cache & Build

```bash
cd formal/weft-math
lake exe cache get
lake build
```

### 3. Run Axiom Audit

```bash
lake env lean FootprintWeftMath/AxiomAudit.lean
```

Every declaration must report only standard Lean axioms (`propext`, `Classical.choice`, `Quot.sound`) or no axioms at all, with **zero** `sorryAx`.

## Module Architecture

| Module | Role |
|---|---|
| `FootprintWeftMath/Basic.lean` | Core domain types enforcing strict distinctions: `Person` vs `Device`, `obsTime` vs `receiptTime` vs cutoff `τ`, `History` vs `Region` vs `Unit`, `LogicalRole` (`JointRequirement` / `Alternative` / `EquivalentSupport` / `NonRestricting`) vs `SourceAncestry`, `Unknown` vs `Contradiction`, complete vs partial mapping (`PartialUnitImage`), `C*` vs `C_alg`. |
| `FootprintWeftMath/PropositionII.lean` | **Priority 1 — Prop II-1**: Safe candidate reduction (general theorems + 6 assumption-dropping counterexamples). |
| `FootprintWeftMath/PropositionI.lean` | **Priority 2 — Prop I-1**: Information-theoretic indistinguishability limit (general theorems + Person/Device separation witness & 4 contrasts). |
| `FootprintWeftMath/PropositionIII.lean` | **Priority 3 — Prop III**: Weft complementarity, projection order, non-submodularity, non-supermodularity, idempotence, `Alternative` & same-source `JointRequirement` witnesses. |
| `FootprintWeftMath/AxiomAudit.lean` | `#print axioms` audit across all 37 theorems/witnesses/counterexamples. |

## Verification Status (Executed on K8)

- **Environment**: K8 (`Atlas`, WSL2 Linux x86_64), `elan 4.5.0`, `Lean 4.37.0` (`8ace68f13a4e75a6379035dc8cb6366221ca8c1d`), `Lake 5.0.0`, `mathlib4` `v4.37.0` (`b19a33db3379b26e9dd8e640ee93c4f0548fca0a`).
- **Build**: `lake build` succeeded cleanly (`Build completed successfully`, exit code 0).
- **Axiom audit**: All 37 declarations in `FootprintWeftMath/AxiomAudit.lean` verified via `lake env lean FootprintWeftMath/AxiomAudit.lean` (full raw output saved in [`docs/axiom-audit-evidence.txt`](docs/axiom-audit-evidence.txt)).
  - Zero `sorry`, zero `admit`, zero `sorryAx`, zero custom axioms.
  - Every theorem/witness/counterexample depends only on Lean's standard foundational axioms (`propext`, `Classical.choice`, `Quot.sound`) or no axioms at all.
- **Mathematical audit & correspondence table**: See [`docs/formalization-audit.md`](docs/formalization-audit.md).
- **Isolation**: Zero changes to `FootprintSim.sln`, `src/`, `tests/`, `.github/workflows/`, or Stage A completion criteria.
