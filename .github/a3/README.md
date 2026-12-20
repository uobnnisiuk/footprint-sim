# A3 reproduction materials (Stage A, revised 2026-12-20)

This directory supports the Stage A condition A3 as revised on 2026-12-20
("reproducibility demonstrated in an independent execution environment").
It does not provide, and must not be described as, verification by a human
third party.

- `workflows/a3-reproduction.yml` (in `.github/workflows/`) runs the fixed
  A3 targets Main 1 (commit 66cdd0d) and Main 2 (commit 002c7db) in a clean
  GitHub Actions environment and uploads logs, outputs, hashes and
  aggregation results as an evidence artifact.
- `scripts/` holds the execution copies of the P5 sweep scripts from the
  A3 delivery bundle (a3-delivery-bundle-20261219.zip, SHA-256
  85b5670df1e22ca85234bbd2b9f0192a0b4f86ccb730aacea0f142dbd6c23377).
  They differ from the original measurement scripts only in path lines,
  which are overridable via environment variables; the logic is unchanged.
  SHA-256 (execution copies):
  - make_variants.py 90d99dee7a2492e0a72646b6787830fc38e2971afd0d63fa0f0a5f92c41106d5
  - run_sweep.sh     9ecb9702d9e5623e3bfd3dd2f4b5931e93a00c833e9db7d080b1b891da26e354
  - aggregate.py     5e83c6a86f87c670f3331bc350710e7853343e9d9ce7f36b3868f263051a53e2
