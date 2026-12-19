#!/usr/bin/env python3
"""
Footprint Phase 4: Retention-Cap Sensitivity Measurement (Exp 6 / Exp 7)
=========================================================================
Reproduces, WITHOUT modifying the experiment sources, the retention-cap
sensitivity measurement first taken during the Agy/Claude gate review of
PR #195 (2026-12-18): Exp 6 and Exp 7 re-run with the per-entity
ball-retention cap `max_balls_per_node` raised from the standard 10 to
1,000,000 (effectively uncapped).

How it works: this script imports `run_phase4_experiments` and
`run_phase4_additional_experiments` and wraps their shared
`propagate_multipath_balls` so that every call is forced to
`max_balls_per_node = 1_000_000`. The experiment sources themselves are
not edited; the override lives only in this script.

Output: `poc_phase4_cap_sensitivity_deterministic.json` (byte-for-byte
deterministic; no timings are stored). Reproduction:

    python3 run_phase4_cap_sensitivity.py

run in this directory must regenerate the committed JSON byte-for-byte.

IMPORTANT -- this is NOT an exact solution: removing the retention cap does
not make this measurement retain all paths completely. Each evaluation
mode in `evaluate_candidates_from_balls` still performs its own
cause-set-based selection / pruning of balls (most importantly
`edge_disjoint_k1`, which packs pairwise cause-disjoint balls), and the
search depth `max_hops = 4` also remains in force. The numbers in the
output are therefore "Exp 6 / Exp 7 with the retention cap removed" and
must be distinguished from an exact solution that keeps every path
without any pruning -- in particular for the edge-disjoint mode.

Zero external dependencies (Python 3 standard library only).
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))

import run_phase4_additional_experiments as additional  # noqa: E402
import run_phase4_experiments as base  # noqa: E402

UNCAPPED = 1_000_000
STANDARD_CAP = 10


def _force_uncapped(fn):
    def wrapped(*args, **kwargs):
        kwargs["max_balls_per_node"] = UNCAPPED
        return fn(*args, **kwargs)

    return wrapped


def main() -> None:
    orig = base.propagate_multipath_balls
    wrapped = _force_uncapped(orig)
    # Both suites must see the wrapper: the additional suite imported the
    # function by name, so patch its module attribute as well.
    base.propagate_multipath_balls = wrapped
    additional.propagate_multipath_balls = wrapped
    try:
        e6, _prof6 = base.exp6_fault_amplification_and_compound_resilience()
        e7 = additional.exp7_common_cause_cases()
    finally:
        base.propagate_multipath_balls = orig
        additional.propagate_multipath_balls = orig

    payload = {
        "meta": {
            "suite": "phase4_retention_cap_sensitivity",
            "date": "2026-12-18",
            "deterministic": True,
            "base_suites": (
                "run_phase4_experiments.py Exp 6; "
                "run_phase4_additional_experiments.py Exp 7"
            ),
            "retention_cap_override": {
                "standard_max_balls_per_node": STANDARD_CAP,
                "override_max_balls_per_node": UNCAPPED,
                "mechanism": (
                    "run_phase4_cap_sensitivity.py wraps "
                    "propagate_multipath_balls and forces "
                    "max_balls_per_node = 1000000; the experiment "
                    "sources are not modified."
                ),
            },
            "reproduction": (
                "python3 run_phase4_cap_sensitivity.py "
                "(in formal/weft-math/poc_phase4/); the output must be "
                "byte-identical to the committed "
                "poc_phase4_cap_sensitivity_deterministic.json."
            ),
        },
        "metric_definitions": {
            "false_exclusion_rate": (
                "Share of (subject, seed) pairs whose true location was "
                "excluded by the mode; denominators are identical to the "
                "base suites."
            ),
            "mean_reduction_rate": (
                "Mean candidate-reduction rate over the same "
                "(subject, seed) denominators as the base suites."
            ),
            "retention_cap": (
                "Standard Exp 6 / Exp 7 runs call "
                "propagate_multipath_balls with max_balls_per_node = 10: "
                "after merging, at most 10 balls per entity are retained "
                "(smallest radius first, across observations). This suite "
                "forces the cap to 1,000,000, so the retention cap is "
                "effectively removed. All other parameters (max_hops = 4, "
                "seeds, worlds, fault configurations) are unchanged."
            ),
            "not_an_exact_solution": (
                "Removing the retention cap does NOT produce an exact "
                "solution that retains all paths completely. The per-mode "
                "candidate evaluation (evaluate_candidates_from_balls) "
                "still selects / prunes balls by cause sets -- e.g. "
                "edge_disjoint_k1 packs pairwise cause-disjoint balls -- "
                "and max_hops still bounds the search depth. These "
                "numbers must therefore be distinguished from an exact "
                "all-paths solution, in particular for the edge-disjoint "
                "mode, where cause-set-based output pruning can still "
                "influence the result."
            ),
        },
        "exp6_fault_amplification_resilience": e6,
        "exp7_common_cause_additional_cases": e7,
    }

    out = Path(__file__).parent / "poc_phase4_cap_sensitivity_deterministic.json"
    out.write_text(
        json.dumps(payload, indent=2, ensure_ascii=False, sort_keys=True) + "\n",
        encoding="utf-8",
    )
    print(f"wrote {out}")


if __name__ == "__main__":
    main()
