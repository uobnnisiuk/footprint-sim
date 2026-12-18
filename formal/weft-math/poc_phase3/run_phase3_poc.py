#!/usr/bin/env python3
"""
Footprint Phase 3 Executable PoC & 11-Scenario Comparative Benchmark
===================================================================
Evaluates 7 inference modes across 11 benchmark scenarios, strictly measuring:
- Primary metrics: False exclusions (must be 0 for sound modes), C* inclusion,
  candidate reduction rate, additional reduction over baseline, approximation-loss
  recovery rate, reduction per evidence, complementarity gain, fault-tolerance
  margin, information-limit floor, and minimax/expected VOI.
- Secondary metrics: runtime (ms), peak memory (KiB), certificate size (bytes),
  independent compound verification time (ms). Of these, ONLY the certificate
  size is deterministic; runtime / memory / verification time are profiling
  measurements and are written to the separate artifact
  `poc_phase3_profiling.json`, never to the reproducible results file.

Fixed seed: 20261217 (fully deterministic, zero external dependencies).

Independent-verification notes (2026-12-18):
- M0_Baseline is a Phase 2-equivalent single-evidence method, NOT a reimplementation
  of the current Footprint .NET implementation and NOT a local filter. No direct
  comparison with the production implementation exists in this PoC.
- "Additional reduction over baseline" is a safety-discounted metric; see
  `metric_definitions` in the output JSON for the exact definition.
- Two extra diagnostic scenarios (S12/S13) are reported separately under
  `extra_diagnostic_scenarios`; they are NOT part of the 11-scenario benchmark.

Codex automated-review corrections (2026-12-18, PR #194):
- DETERMINISM (P1): `poc_phase3_results.json` now contains ONLY deterministic
  results: for identical scenario definitions and the fixed seed it is
  byte-for-byte reproducible (repository AGENTS.md determinism requirement).
  All wall-clock timings and measured memory (runtime_ms / verify_ms /
  peak_mem_kib) were moved to the separate, optional profiling artifact
  `poc_phase3_profiling.json`, which is non-deterministic, is regenerated on
  every run, and is NOT part of the reproducible report.
- ORACLE MEASUREMENT (P2): `M1_ExactOracle`'s reported runtime and memory now
  INCLUDE the exact-oracle computation itself (measured per scenario). The
  earlier report charged M1 only the lookup/copy cost (0.2589 ms summed over
  the 11 scenarios) while the oracle computation ran outside every measurement
  window (the reviewer measured ~11.7 ms for S04 alone in their environment);
  that understatement is corrected here. Measurement intervals for every mode
  are documented in `metric_definitions.measurement_methodology` of the output
  JSON and in the profiling artifact.
- SAFETY-DISCOUNT SCOPE: the safety-discounted
  `additional_reduction_over_baseline` counts scenarios in which the mode did
  not falsely exclude that scenario's specific ground-truth unit. It is an
  empirical benchmark count, NOT the soundness property
  C_k^cause ⊆ C_alg (inclusion of the whole ideal candidate set); see
  `metric_definitions.safety_discount_scope`.
"""

from __future__ import annotations

import itertools
import json
import math
import time
import tracemalloc
from dataclasses import dataclass, field
from pathlib import Path
from typing import Callable, Dict, FrozenSet, List, Optional, Sequence, Set, Tuple


# ============================================================================
# 1. Core Data Structures (Aligned with Lean 4 Phase 2 & Phase 3 Models)
# ============================================================================

@dataclass(frozen=True)
class EvidenceItem:
    eid: str
    ev_type: str  # "direct_unit", "complementary_history", "sheaf_edge", "encounter", "sighting"
    receipt_time: int
    entity_kind: str  # "person" | "device"
    visibility: str  # "public" | "private"
    status: str  # "confirmed" | "retracted"
    causes: FrozenSet[str]
    # Payload depends on ev_type
    payload: Dict[str, object] = field(default_factory=dict)

    def is_admissible(self, cutoff: int, target_kind: str) -> bool:
        return (
            self.receipt_time <= cutoff
            and self.visibility == "public"
            and self.status == "confirmed"
            and self.entity_kind == target_kind
        )


@dataclass
class CompoundFTCert:
    unit: int
    budget_k: int
    cores: List[FrozenSet[str]]  # k+1 pairwise cause-disjoint compound cores
    core_kind: str  # "atomic", "complementary", "global_muc", "multi_warp"

    def serialized_bytes(self) -> int:
        obj = {
            "u": self.unit,
            "k": self.budget_k,
            "kind": self.core_kind,
            "cores": [sorted(list(c)) for c in self.cores],
        }
        return len(json.dumps(obj, separators=(",", ":")).encode("utf-8"))


def verify_compound_ft_cert(
    cert: CompoundFTCert,
    admissible_by_id: Dict[str, EvidenceItem],
    core_refutes_unit: Callable[[FrozenSet[str], int], bool],
    required_k: int,
) -> Tuple[bool, float]:
    """
    Independent Phase 3 Compound Fault-Tolerant Verifier (`verifyCompoundFTCert`).
    Runs in O(|cores| * |causes| + sum |K|) without enumerating full history space
    or solving Set Cover.

    Cost qualification: the bound above covers only this verifier's STRUCTURAL
    checks (budget compatibility, core count, pairwise cause-disjointness,
    admissibility lookups). It does NOT include the computation cost of the
    concrete semantic checker `core_refutes_unit` supplied by the caller. In
    this PoC that checker scans every history of the unit, so the end-to-end
    cost is dominated by the concrete checker, not by this function's
    structural verification cost. "No full-history search" therefore holds
    only for concrete checkers that do not enumerate histories.
    """
    t0 = time.perf_counter()
    if cert.budget_k < required_k:
        return False, (time.perf_counter() - t0) * 1000.0
    if len(cert.cores) < required_k + 1:
        return False, (time.perf_counter() - t0) * 1000.0

    # Check pairwise cause-disjointness of cores
    seen_causes: Set[str] = set()
    for core in cert.cores:
        if not core:
            return False, (time.perf_counter() - t0) * 1000.0
        core_causes: Set[str] = set()
        for eid in core:
            if eid not in admissible_by_id:
                return False, (time.perf_counter() - t0) * 1000.0
            core_causes.update(admissible_by_id[eid].causes)
        if seen_causes & core_causes:
            return False, (time.perf_counter() - t0) * 1000.0
        seen_causes.update(core_causes)
        if not core_refutes_unit(core, cert.unit):
            return False, (time.perf_counter() - t0) * 1000.0

    return True, (time.perf_counter() - t0) * 1000.0


def pack_cause_disjoint_cores(
    candidate_cores: List[FrozenSet[str]],
    ev_map: Dict[str, EvidenceItem],
    needed: int,
) -> Optional[List[FrozenSet[str]]]:
    """Exact small-k backtracking packer for `needed = k + 1` pairwise cause-disjoint cores."""
    # Sort by smallest core size / fewest causes first
    ordered = sorted(
        candidate_cores,
        key=lambda c: (len(c), len(set().union(*(ev_map[e].causes for e in c)))),
    )
    core_causes = [
        frozenset().union(*(ev_map[e].causes for e in c)) for c in ordered
    ]

    chosen: List[FrozenSet[str]] = []

    def backtrack(idx: int, used_causes: Set[str]) -> bool:
        if len(chosen) == needed:
            return True
        if idx >= len(ordered):
            return False
        if len(chosen) + (len(ordered) - idx) < needed:
            return False
        for j in range(idx, len(ordered)):
            if not (used_causes & core_causes[j]):
                chosen.append(ordered[j])
                if backtrack(j + 1, used_causes | set(core_causes[j])):
                    return True
                chosen.pop()
        return False

    if backtrack(0, set()):
        return chosen
    return None


# ============================================================================
# 2. Scenario Specification & Exact History-Space Semantics
# ============================================================================

@dataclass
class Scenario:
    sid: str
    name: str
    description: str
    units: List[int]
    true_unit: int
    cutoff: int
    target_kind: str
    fault_budget_k: int
    evidences: List[EvidenceItem]
    # Exact history-level semantics: list of histories h (each is a dict with "unit": int, ...)
    histories: List[Dict[str, object]]
    # Predicate: does history h satisfy evidence item e?
    satisfies: Callable[[Dict[str, object], EvidenceItem], bool]
    # Optional alternative coarser model histories (for Gap Diagnostics C_robust)
    robust_extra_units: Set[int] = field(default_factory=set)
    # Optional candidate additional observations for Research E (VOI)
    candidate_next_obs: List[Dict[str, object]] = field(default_factory=list)


def compute_exact_oracle(sc: Scenario) -> Tuple[Set[int], Set[int], Dict[int, int]]:
    """
    Computes:
    - C_ideal_k0: exact ideal candidate set at k = 0
    - C_ideal_k:  exact cause-fault-tolerant ideal candidate set at sc.fault_budget_k
    - min_cause_cover_per_unit: for each u, minimum number of causes needed to cover
      all violated admissible evidence for the best surviving history h with unit(h)=u
      (fault-tolerance margin: u is excluded at budget k iff min_cover(u) >= k + 1).
    """
    adm = [e for e in sc.evidences if e.is_admissible(sc.cutoff, sc.target_kind)]
    all_causes: Set[str] = set()
    for e in adm:
        all_causes.update(e.causes)
    cause_list = sorted(all_causes)

    def min_cause_cover(violated_ids: Set[str]) -> int:
        if not violated_ids:
            return 0
        # Exact small-k search for minimum cause cover
        for r in range(1, min(len(cause_list), 4) + 1):
            for comb in itertools.combinations(cause_list, r):
                covered = set()
                for e in adm:
                    if e.eid in violated_ids and (e.causes & set(comb)):
                        covered.add(e.eid)
                if covered == violated_ids:
                    return r
        return len(cause_list) + 1

    c_k0: Set[int] = set()
    c_k: Set[int] = set()
    unit_min_cover: Dict[int, int] = {u: 999 for u in sc.units}

    for h in sc.histories:
        u = int(h["unit"])
        violated = {e.eid for e in adm if not sc.satisfies(h, e)}
        mc = min_cause_cover(violated)
        if mc < unit_min_cover[u]:
            unit_min_cover[u] = mc
        if not violated:
            c_k0.add(u)
        if mc <= sc.fault_budget_k:
            c_k.add(u)

    return c_k0, c_k, unit_min_cover


# ============================================================================
# 3. Seven Inference Modes
# ============================================================================

def run_mode(
    mode: str,
    sc: Scenario,
    c_oracle_k: Set[int],
    c_oracle_k0: Set[int],
) -> Tuple[Dict[str, object], Dict[str, object]]:
    """Runs one inference mode on one scenario.

    Returns `(result, profiling)`: `result` contains only deterministic values
    (candidate sets, counts, certificate sizes) and goes into the reproducible
    report `poc_phase3_results.json`; `profiling` contains the non-deterministic
    wall-clock / memory measurements (runtime_ms, verify_ms, peak_mem_kib) and
    goes into the separate profiling artifact `poc_phase3_profiling.json`.
    """
    tracemalloc.start()
    t0 = time.perf_counter()

    adm = [e for e in sc.evidences if e.is_admissible(sc.cutoff, sc.target_kind)]
    ev_map = {e.eid: e for e in adm}
    k = sc.fault_budget_k

    # Precompute unit-level history buckets for core soundness checking
    histories_by_unit: Dict[int, List[Dict[str, object]]] = {u: [] for u in sc.units}
    for h in sc.histories:
        histories_by_unit[int(h["unit"])].append(h)

    def core_refutes_unit(core: FrozenSet[str], u: int) -> bool:
        """Trusted semantic checker for a small core K on unit u."""
        evs = [ev_map[eid] for eid in core]
        for h in histories_by_unit[u]:
            if all(sc.satisfies(h, e) for e in evs):
                return False
        return True

    def find_single_refuters(u: int) -> List[FrozenSet[str]]:
        return [frozenset([e.eid]) for e in adm if core_refutes_unit(frozenset([e.eid]), u)]

    def find_complementary_cores(u: int, max_order: int = 3) -> List[FrozenSet[str]]:
        """Finds minimal refuting cores up to size `max_order` (2nd & 3rd order complementarity)."""
        eids = [e.eid for e in adm]
        found: List[FrozenSet[str]] = []
        for order in range(1, min(max_order, len(eids)) + 1):
            for comb in itertools.combinations(eids, order):
                cset = frozenset(comb)
                if any(prev.issubset(cset) for prev in found):
                    continue
                if core_refutes_unit(cset, u):
                    found.append(cset)
        return found

    def find_sheaf_muc_cores(u: int) -> List[FrozenSet[str]]:
        """Finds global sheaf/CSP unsatisfiable cores over sheaf_edge + direct_unit evidences."""
        sheaf_eids = [e.eid for e in adm if e.ev_type in ("sheaf_edge", "direct_unit")]
        if not sheaf_eids:
            return []
        found: List[FrozenSet[str]] = []
        for order in range(1, min(4, len(sheaf_eids)) + 1):
            for comb in itertools.combinations(sheaf_eids, order):
                cset = frozenset(comb)
                if any(prev.issubset(cset) for prev in found):
                    continue
                if core_refutes_unit(cset, u):
                    found.append(cset)
        return found

    def find_multi_warp_cores(u: int) -> List[FrozenSet[str]]:
        """Finds transitive encounter + sighting prism cores (A <-> B <-> C)."""
        warp_eids = [e.eid for e in adm if e.ev_type in ("encounter", "sighting", "direct_unit")]
        if not warp_eids:
            return []
        found: List[FrozenSet[str]] = []
        for order in range(1, min(4, len(warp_eids)) + 1):
            for comb in itertools.combinations(warp_eids, order):
                cset = frozenset(comb)
                if any(prev.issubset(cset) for prev in found):
                    continue
                if core_refutes_unit(cset, u):
                    found.append(cset)
        return found

    candidates: Set[int] = set(sc.units)
    certs: List[CompoundFTCert] = []
    verify_ms_total = 0.0
    certs_accepted = 0

    if mode == "M0_Baseline":
        # Baseline = Phase 2-equivalent single-evidence method:
        # single-evidence refutation judged EXACTLY over the full history space
        # (`core_refutes_unit` scans every history of the unit), plus cause-disjoint
        # packing of those single-evidence refuters. Its exclusion rule is therefore
        # IDENTICAL to M2_Phase2_PCE (the two modes differ only in that M2 also builds
        # and independently verifies Phase 2-style certificates).
        # IMPORTANT (independent verification, 2026-12-18): M0 is NOT a reimplementation
        # of the current Footprint .NET implementation, and it is NOT a local filter —
        # no `localUnitOuter`-style incident-edge local consistency is implemented here.
        # No direct comparison against the current .NET implementation exists in this
        # PoC, so M0-relative numbers must not be read as improvements over the
        # production Footprint system.
        # Under k > 0, requires k+1 cause-disjoint single-evidence refuters to stay safe.
        for u in sc.units:
            singles = find_single_refuters(u)
            if pack_cause_disjoint_cores(singles, ev_map, k + 1) is not None:
                candidates.discard(u)

    elif mode == "M1_ExactOracle":
        candidates = set(c_oracle_k)

    elif mode == "M2_Phase2_PCE":
        # Phase 2 Single-Evidence Atomic Proof-Carrying Exclusion
        for u in sc.units:
            singles = find_single_refuters(u)
            packed = pack_cause_disjoint_cores(singles, ev_map, k + 1)
            if packed is not None:
                cert = CompoundFTCert(unit=u, budget_k=k, cores=packed, core_kind="atomic")
                ok, vms = verify_compound_ft_cert(cert, ev_map, core_refutes_unit, k)
                verify_ms_total += vms
                if ok:
                    certs.append(cert)
                    certs_accepted += 1
                    candidates.discard(u)

    elif mode == "M3_GlobalSheafCSP":
        # Global Sheaf/CSP Consistency (k=0 style MUC check — intentionally demonstrates
        # why unguarded global MUC is unsafe under k>=1 in S09 unless paired with Phase 3 FT!)
        for u in sc.units:
            mucs = find_sheaf_muc_cores(u)
            if mucs:
                candidates.discard(u)

    elif mode == "M4_HigherOrderComp":
        # Higher-order complementarity (2nd & 3rd order) with k-fault-tolerant packing
        for u in sc.units:
            cores = find_complementary_cores(u, max_order=3)
            packed = pack_cause_disjoint_cores(cores, ev_map, k + 1)
            if packed is not None:
                candidates.discard(u)

    elif mode == "M5_MultiWarpPrism":
        # Multi-warp spatiotemporal prism propagation with k-fault-tolerant packing
        for u in sc.units:
            cores = find_multi_warp_cores(u)
            packed = pack_cause_disjoint_cores(cores, ev_map, k + 1)
            if packed is not None:
                candidates.discard(u)

    elif mode == "M6_Phase3_Integrated":
        # Integrated Phase 3: combines all refutation families + Phase 3 Compound FT Verifier
        for u in sc.units:
            all_cores: List[FrozenSet[str]] = []
            seen_c: Set[FrozenSet[str]] = set()
            for c in (
                find_single_refuters(u)
                + find_sheaf_muc_cores(u)
                + find_multi_warp_cores(u)
                + find_complementary_cores(u, max_order=3)
            ):
                if c not in seen_c:
                    seen_c.add(c)
                    all_cores.append(c)
            packed = pack_cause_disjoint_cores(all_cores, ev_map, k + 1)
            if packed is not None:
                max_len = max(len(c) for c in packed)
                ckind = "atomic" if max_len == 1 else "compound_core"
                cert = CompoundFTCert(unit=u, budget_k=k, cores=packed, core_kind=ckind)
                ok, vms = verify_compound_ft_cert(cert, ev_map, core_refutes_unit, k)
                verify_ms_total += vms
                if ok:
                    certs.append(cert)
                    certs_accepted += 1
                    candidates.discard(u)

    runtime_ms = (time.perf_counter() - t0) * 1000.0
    _, peak_bytes = tracemalloc.get_traced_memory()
    tracemalloc.stop()

    total_u = len(sc.units)
    false_exclusion = 0 if sc.true_unit in candidates else 1
    contains_c_star = c_oracle_k.issubset(candidates)
    excluded_count = total_u - len(candidates)
    reduction_rate = excluded_count / total_u if total_u else 0.0
    adm_count = len(adm)
    reduction_per_ev = excluded_count / adm_count if adm_count else 0.0

    result = {
        "mode": mode,
        "remaining_units": sorted(candidates),
        "remaining_count": len(candidates),
        "excluded_count": excluded_count,
        "false_exclusions": false_exclusion,
        "contains_c_star": contains_c_star,
        "reduction_rate": round(reduction_rate, 4),
        "reduction_per_evidence": round(reduction_per_ev, 4),
        "certs_accepted": certs_accepted,
        "cert_total_bytes": sum(c.serialized_bytes() for c in certs),
    }
    profiling = {
        "verify_ms": round(verify_ms_total, 4),
        "runtime_ms": round(runtime_ms, 4),
        "peak_mem_kib": round(peak_bytes / 1024.0, 2),
    }
    return result, profiling


# ============================================================================
# 4. Research B (Möbius Interaction), Research D (Gap Diagnostics), Research E (VOI)
# ============================================================================

def compute_mobius_order3(sc: Scenario) -> Optional[Dict[str, object]]:
    """Computes exact 1st/2nd/3rd-order Möbius interactions on scenarios with 3 admissible items."""
    adm = [e for e in sc.evidences if e.is_admissible(sc.cutoff, sc.target_kind)]
    if len(adm) != 3:
        return None

    def elim_count(indices: Tuple[int, ...]) -> int:
        evs = [adm[i] for i in indices]
        surviving = {
            int(h["unit"])
            for h in sc.histories
            if all(sc.satisfies(h, e) for e in evs)
        }
        return len(sc.units) - len(surviving)

    v = {}
    for r in range(4):
        for comb in itertools.combinations(range(3), r):
            v[comb] = elim_count(comb)

    mu3 = (
        v[(0, 1, 2)]
        - v[(0, 1)]
        - v[(0, 2)]
        - v[(1, 2)]
        + v[(0,)]
        + v[(1,)]
        + v[(2,)]
        - v[()]
    )
    return {
        "v_single_max": max(v[(0,)], v[(1,)], v[(2,)]),
        "v_pair_max": max(v[(0, 1)], v[(0, 2)], v[(1, 2)]),
        "v_triple": v[(0, 1, 2)],
        "mobius_order3": mu3,
    }


def compute_gap_diagnostics_multilabel(
    sc: Scenario,
    c_alg: Set[int],
    c_k0: Set[int],
    c_k: Set[int],
) -> Dict[str, List[str]]:
    """Multi-label retention diagnosis (independent-verification addition, 2026-12-18).

    Returns ALL retention causes that apply to each surviving unit. Unlike
    `compute_gap_diagnostics` (a priority-ordered if-else that forces exactly one
    label per unit), this function exposes that the mathematical causes are NOT
    mutually exclusive: a unit can simultaneously sit in the fault-tolerance margin
    and the model-uncertainty margin. The single-label output is an implementation
    convention (priority order), not a mathematical decomposition.

    NOTE: `c_robust` here is the PoC proxy `c_k0 | sc.robust_extra_units`, where
    `robust_extra_units` is hand-supplied per scenario; it is NOT computed from an
    actual model family `robustOuterUnits`. The model-uncertainty label therefore
    measures the proxy, not a computed robust outer set.
    """
    c_robust = c_k0 | sc.robust_extra_units
    out: Dict[str, List[str]] = {}
    for u in sorted(c_alg):
        labels: List[str] = []
        if u in c_k0:
            labels.append("information_deficit_ideal_floor")
        if u in c_k and u not in c_k0:
            labels.append("fault_tolerance_margin")
        if u in c_robust and u not in c_k0:
            labels.append("model_uncertainty_margin")
        if u not in c_k:
            # Retained by the algorithm although the ideal fault-tolerant set
            # excludes it: an approximation loss, independent of the margins above.
            labels.append("inference_deficit_approximation_loss")
        out[str(u)] = labels
    return out


def compute_gap_diagnostics(
    sc: Scenario,
    c_alg: Set[int],
    c_k0: Set[int],
    c_k: Set[int],
) -> Dict[str, object]:
    """Per-unit retention diagnosis (Research D).

    Single-label version: a priority-ordered if-else assigns exactly one label per
    unit (ideal floor > fault-tolerance margin > model-uncertainty margin >
    approximation loss). This priority assignment is an implementation convention;
    the underlying causes can overlap (see `compute_gap_diagnostics_multilabel`).
    `c_robust` is the PoC proxy `c_k0 | sc.robust_extra_units` (hand-supplied),
    not a computed `robustOuterUnits` over a model family.
    """
    c_robust = c_k0 | sc.robust_extra_units
    per_unit = {}
    for u in sorted(c_alg):
        if u in c_k0:
            cause = "information_deficit_ideal_floor"
        elif u in c_k and u not in c_k0:
            cause = "fault_tolerance_margin"
        elif u in c_robust and u not in c_k0:
            cause = "model_uncertainty_margin"
        else:
            cause = "inference_deficit_approximation_loss"
        per_unit[str(u)] = cause
    return {
        "c_ideal_k0_size": len(c_k0),
        "c_ideal_k_size": len(c_k),
        "c_robust_size": len(c_robust),
        "c_alg_size": len(c_alg),
        "inference_deficit_units": sorted(c_alg - c_k),
        "fault_margin_units": sorted(c_k - c_k0),
        "information_floor_units": sorted(c_k0),
        "per_unit_diagnosis": per_unit,
    }


def compute_voi_analysis(sc: Scenario, current_c: Set[int]) -> Optional[Dict[str, object]]:
    """
    Research E: Distribution-free Minimax (worst-case guaranteed) vs Expected VOI
    for candidate public additional observations.
    """
    if not sc.candidate_next_obs:
        return None
    results = []
    for obs in sc.candidate_next_obs:
        outcomes: List[Dict[str, object]] = obs["outcomes"]  # each has "prob", "surviving_units"
        reductions = []
        exp_red = 0.0
        for out in outcomes:
            surv = current_c & set(out["surviving_units"])
            red = len(current_c) - len(surv)
            reductions.append(red)
            exp_red += float(out["prob"]) * red
        results.append({
            "obs_id": obs["obs_id"],
            "description": obs["description"],
            "minimax_guaranteed_reduction": min(reductions),
            "expected_reduction": round(exp_red, 4),
            "max_reduction": max(reductions),
        })
    best_minimax = max(results, key=lambda x: (x["minimax_guaranteed_reduction"], x["expected_reduction"]))
    best_expected = max(results, key=lambda x: (x["expected_reduction"], x["minimax_guaranteed_reduction"]))
    return {
        "current_candidate_size": len(current_c),
        "options": results,
        "best_minimax_obs": best_minimax["obs_id"],
        "best_expected_obs": best_expected["obs_id"],
        "minimax_vs_expected_diverge": best_minimax["obs_id"] != best_expected["obs_id"],
    }


# ============================================================================
# 5. Build All 11 Benchmark Scenarios
# ============================================================================

def build_scenarios() -> List[Scenario]:
    scenarios: List[Scenario] = []

    # --- S01: Single Evidence Direct Exclusion ---
    s01_histories = [{"unit": u} for u in range(5)]
    s01_evs = [
        EvidenceItem("e1", "direct_unit", 1, "person", "public", "confirmed", frozenset(["c1"]), {"allowed": {0, 1, 2}}),
        EvidenceItem("e2", "direct_unit", 2, "person", "public", "confirmed", frozenset(["c2"]), {"allowed": {0, 3, 4}}),
    ]
    scenarios.append(Scenario(
        sid="S01_SingleEvidence",
        name="単一証拠による直接除外",
        description="各証拠が単独で候補単位を直接除外できる基本シナリオ。",
        units=[0, 1, 2, 3, 4],
        true_unit=0,
        cutoff=5,
        target_kind="person",
        fault_budget_k=0,
        evidences=s01_evs,
        histories=s01_histories,
        satisfies=lambda h, e: h["unit"] in e.payload["allowed"],
    ))

    # --- S02: Higher-Order (3rd-Order) Complementary Multi-Evidence ---
    # Unit 0 has 1 history (hid=0); Units 1,2,3 each have 3 histories (fiber size 3!).
    # e0 falsifies fiber index 0, e1 falsifies fiber index 1, e2 falsifies fiber index 2.
    # Every single evidence eliminates 0 units; every pair eliminates 0 units;
    # the triple {e0, e1, e2} eliminates ALL 3 false units (1, 2, 3)!
    s02_histories = [{"unit": 0, "branch": -1}] + [
        {"unit": u, "branch": b} for u in (1, 2, 3) for b in (0, 1, 2)
    ]
    s02_evs = [
        EvidenceItem("e0", "complementary_history", 1, "person", "public", "confirmed", frozenset(["c0"]), {"forbid_branch": 0}),
        EvidenceItem("e1", "complementary_history", 2, "person", "public", "confirmed", frozenset(["c1"]), {"forbid_branch": 1}),
        EvidenceItem("e2", "complementary_history", 3, "person", "public", "confirmed", frozenset(["c2"]), {"forbid_branch": 2}),
    ]
    scenarios.append(Scenario(
        sid="S02_MultiEvidenceComplementary",
        name="3次相補的横糸（単体・ペアで削減0、3件同時で3単位削減）",
        description="各単位のファイバーサイズが3。単一証拠でもペアでも削減0だが、3件同時結合で3単位を安全に除外。",
        units=[0, 1, 2, 3],
        true_unit=0,
        cutoff=5,
        target_kind="person",
        fault_budget_k=0,
        evidences=s02_evs,
        histories=s02_histories,
        satisfies=lambda h, e: h["branch"] != e.payload["forbid_branch"],
    ))

    # --- S03: Local-Consistent / Global-Inconsistent Cycle (Research A) ---
    # 3 entities (A=target, B, C) each in {0, 1, 2, 3}.
    # Edges:
    #   e0 (A-B): B = A
    #   e1 (B-C): C = (B + 1) % 4
    #   e2 (C-A): C = 1 if A == 0 else (C == A) -> wait: make every A in {0,1,2,3} have a local partner!
    #   Specifically:
    #   - e0 (A-B): B == A  (local partner exists for every A)
    #   - e1 (B-C): C == (B + 1) % 4 (local partner exists for every B)
    #   - e2 (C-A): (A == 0 and C == 1) or (A != 0 and C == A)
    #   Check local consistency at A:
    #     - On e0: for any A, B=A works.
    #     - On e2: for A=0, C=1 works; for A in {1,2,3}, C=A works!
    #   Check global consistency:
    #     - A=0 => B=0 => C=1 => e2(1,0) TRUE! (global section (0,0,1) exists!)
    #     - A in {1,2,3} => B=A => C=(A+1)%4 != A => e2(C,A) FALSE! (NO global section!)
    s03_histories = [
        {"unit": a, "b": b, "c": c}
        for a in range(4) for b in range(4) for c in range(4)
    ]
    s03_evs = [
        EvidenceItem("e0_AB", "sheaf_edge", 1, "person", "public", "confirmed", frozenset(["cA"]), {"edge": "AB"}),
        EvidenceItem("e1_BC", "sheaf_edge", 2, "person", "public", "confirmed", frozenset(["cB"]), {"edge": "BC"}),
        EvidenceItem("e2_CA", "sheaf_edge", 3, "person", "public", "confirmed", frozenset(["cC"]), {"edge": "CA"}),
    ]
    def s03_sat(h, e):
        edge = e.payload["edge"]
        if edge == "AB":
            return h["unit"] == h["b"]
        if edge == "BC":
            return h["c"] == (h["b"] + 1) % 4
        return (h["unit"] == 0 and h["c"] == 1) or (h["unit"] != 0 and h["c"] == h["unit"])

    scenarios.append(Scenario(
        sid="S03_LocalConsistentGlobalInconsistent",
        name="局所整合だが大域矛盾（3者遭遇サイクル）",
        description="全単位{0,1,2,3}が局所整合を通過するが、大域切断（シェーフ/CSP）は単位0のみに存在。",
        units=[0, 1, 2, 3],
        true_unit=0,
        cutoff=5,
        target_kind="person",
        fault_budget_k=0,
        evidences=s03_evs,
        histories=s03_histories,
        satisfies=s03_sat,
    ))

    # --- S04: Multi-Warp Transitive Encounter Chain (Research C) ---
    # 1D line locations {0, 1, 2, 3, 4, 5}, vmax = 1 per tick.
    # Target A has ZERO direct observations!
    # A encounters B at t=1 (hA(1)=hB(1)), B encounters C at t=2 (|hB(1)-hC(2)|<=1),
    # C publicly sighted at loc 0 at t=3 (|hC(2)-0|<=1).
    # Therefore hA(1) must satisfy |hA(1) - 0| <= 2 => {0, 1, 2} survive; {3, 4, 5} excluded!
    s04_histories = [
        {"unit": a1, "b1": b1, "b2": b2, "c2": c2, "c3": c3}
        for a1 in range(6)
        for b1 in range(6)
        for b2 in range(6) if abs(b1 - b2) <= 1
        for c2 in range(6)
        for c3 in range(6) if abs(c2 - c3) <= 1
    ]
    s04_evs = [
        EvidenceItem("enc_AB_t1", "encounter", 1, "person", "public", "confirmed", frozenset(["c_ab"]), {"kind": "AB"}),
        EvidenceItem("enc_BC_t2", "encounter", 2, "person", "public", "confirmed", frozenset(["c_bc"]), {"kind": "BC"}),
        EvidenceItem("sight_C_t3", "sighting", 3, "person", "public", "confirmed", frozenset(["c_c"]), {"kind": "C0"}),
    ]
    def s04_sat(h, e):
        knd = e.payload["kind"]
        if knd == "AB":
            return h["unit"] == h["b1"]
        if knd == "BC":
            return h["b2"] == h["c2"]
        return h["c3"] == 0

    scenarios.append(Scenario(
        sid="S04_MultiWarpEncounterChain",
        name="多経糸・推移的遭遇伝播（対象人物Aの直接観測ゼロ）",
        description="対象Aの直接観測は0件だが、A↔B↔Cの遭遇連鎖とCの公開目撃から到達不能単位{3,4,5}を安全に除外。",
        units=[0, 1, 2, 3, 4, 5],
        true_unit=1,
        cutoff=5,
        target_kind="person",
        fault_budget_k=0,
        evidences=s04_evs,
        histories=s04_histories,
        satisfies=s04_sat,
    ))

    # --- S05: Redundant Evidence (6 redundant items) ---
    s05_histories = [{"unit": u} for u in range(5)]
    s05_evs = [
        EvidenceItem(f"r{i}", "direct_unit", 1, "person", "public", "confirmed", frozenset([f"c{i}"]), {"allowed": {0, 1}})
        for i in range(6)
    ]
    scenarios.append(Scenario(
        sid="S05_RedundantEvidence",
        name="冗長証拠群（6件が同一候補縮約を支持）",
        description="6件の独立原因証拠が全て{2,3,4}を除外。1証拠あたり削減効率は低いが誤証拠耐性マージンが高い。",
        units=[0, 1, 2, 3, 4],
        true_unit=0,
        cutoff=5,
        target_kind="person",
        fault_budget_k=0,
        evidences=s05_evs,
        histories=s05_histories,
        satisfies=lambda h, e: h["unit"] in e.payload["allowed"],
    ))

    # --- S06: Sparse Observation + VOI Design (Research E) ---
    # 8 units {0..7}; 1 sparse observation leaves {0,1,2,3,4,5}.
    # Compare 2 candidate next public observations:
    # - Obs_Balanced: splits {0,1,2,3,4,5} into {0,1,2} (p=0.5) or {3,4,5} (p=0.5) => Minimax=3, Expected=3.0
    # - Obs_Skewed:   splits into {0} (p=0.7, red=5) or {1,2,3,4,5} (p=0.3, red=1) => Minimax=1, Expected=3.8!
    # Demonstrates exact divergence between Minimax-optimal (Obs_Balanced) and Expected-optimal (Obs_Skewed)!
    s06_histories = [{"unit": u} for u in range(8)]
    s06_evs = [
        EvidenceItem("sp1", "direct_unit", 1, "person", "public", "confirmed", frozenset(["c1"]), {"allowed": {0, 1, 2, 3, 4, 5}}),
    ]
    scenarios.append(Scenario(
        sid="S06_SparseObservation_VOI",
        name="疎観測と追加観測設計（Minimax VOI vs 期待VOIの乖離）",
        description="疎観測で6単位が残存。最悪ケース保証削減（Minimax）最大と期待削減最大の追加観測が一致しない例。",
        units=list(range(8)),
        true_unit=0,
        cutoff=5,
        target_kind="person",
        fault_budget_k=0,
        evidences=s06_evs,
        histories=s06_histories,
        satisfies=lambda h, e: h["unit"] in e.payload["allowed"],
        candidate_next_obs=[
            {
                "obs_id": "Obs_Balanced_Station",
                "description": "中央駅ゲート通過確認（3 vs 3 の均衡分割）",
                "outcomes": [
                    {"prob": 0.5, "surviving_units": [0, 1, 2]},
                    {"prob": 0.5, "surviving_units": [3, 4, 5]},
                ],
            },
            {
                "obs_id": "Obs_Skewed_Shelter",
                "description": "避難所A受付確認（高確率で1点特定だが外れると5単位残存）",
                "outcomes": [
                    {"prob": 0.7, "surviving_units": [0]},
                    {"prob": 0.3, "surviving_units": [1, 2, 3, 4, 5]},
                ],
            },
        ],
    ))

    # --- S07: Delayed Receipt Cutoff & Retraction ---
    s07_histories = [{"unit": u} for u in range(5)]
    s07_evs = [
        EvidenceItem("e_valid", "direct_unit", 2, "person", "public", "confirmed", frozenset(["c1"]), {"allowed": {0, 1, 2}}),
        EvidenceItem("e_retracted", "direct_unit", 3, "person", "public", "retracted", frozenset(["c2"]), {"allowed": {1, 2}}),  # would falsely exclude 0 if not retracted!
        EvidenceItem("e_future", "direct_unit", 9, "person", "public", "confirmed", frozenset(["c3"]), {"allowed": {0}}),  # after cutoff=5!
        EvidenceItem("e_private", "direct_unit", 2, "person", "private", "confirmed", frozenset(["c4"]), {"allowed": {0}}),  # non-public!
    ]
    scenarios.append(Scenario(
        sid="S07_DelayedRetractionAndCutoff",
        name="遅延到着・撤回・非公開証拠の遮断",
        description="受領カットオフτ=5後の証拠、撤回済み誤証拠、非公開証拠を厳密に遮断し安全性を維持。",
        units=[0, 1, 2, 3, 4],
        true_unit=0,
        cutoff=5,
        target_kind="person",
        fault_budget_k=0,
        evidences=s07_evs,
        histories=s07_histories,
        satisfies=lambda h, e: h["unit"] in e.payload["allowed"],
    ))

    # --- S08: Person–Device Separation ---
    # Device sighting says device is at unit 4, but person A is at unit 0!
    # Kind-typed admissibility excludes device-only observation from person query.
    s08_histories = [{"unit": u} for u in range(5)]
    s08_evs = [
        EvidenceItem("dev_ble_4", "direct_unit", 1, "device", "public", "confirmed", frozenset(["c_dev"]), {"allowed": {4}}),
        EvidenceItem("person_obs", "direct_unit", 2, "person", "public", "confirmed", frozenset(["c_p"]), {"allowed": {0, 1, 2}}),
    ]
    scenarios.append(Scenario(
        sid="S08_PersonDeviceSeparation",
        name="Person–Device 分離（端末観測と人物所在の非同一視）",
        description="端末は単位4にあるが人物は単位0にいる状況。entity_kind分離により端末証拠で人物を誤除外しない。",
        units=[0, 1, 2, 3, 4],
        true_unit=0,
        cutoff=5,
        target_kind="person",
        fault_budget_k=0,
        evidences=s08_evs,
        histories=s08_histories,
        satisfies=lambda h, e: h["unit"] in e.payload["allowed"],
        robust_extra_units={3},
    ))

    # --- S09: Common-Cause Fault (k = 1) + Compound Core-Packing ---
    # True unit = 0!
    # Unit 0 is falsely refuted by ONE faulty sheaf/cycle edge (cause "faulty_relay").
    # Unit 1 is genuinely refuted by TWO cause-disjoint complementary pairs:
    #   Core 1 = {p1a, p1b} (causes {"c1", "c2"})
    #   Core 2 = {p2a, p2b} (causes {"c3", "c4"})
    # Unit 2 is refuted by only ONE cause ("c5") -> must be RETAINED at k = 1!
    # Results:
    # - M3_GlobalSheafCSP (unguarded k=0) FALSELY EXCLUDES true_unit=0! (false_exclusions = 1!)
    # - M0_Baseline & M2_Phase2_PCE cannot exclude unit 1 (complementary cores) -> leave {0, 1, 2}
    # - M6_Phase3_Integrated (k=1 Compound Core-Packing) retains 0 and 2, safely excludes 1!
    #   0 false exclusions AND strictly beats Baseline & Phase 2 PCE!
    s09_histories = [
        {"unit": 0, "b": 0, "c": 0, "f1": 0, "f2": 0},
        {"unit": 1, "b": 1, "c": 1, "f1": 0, "f2": 0},
        {"unit": 1, "b": 1, "c": 1, "f1": 0, "f2": 1},
        {"unit": 1, "b": 1, "c": 1, "f1": 1, "f2": 0},
        {"unit": 1, "b": 1, "c": 1, "f1": 1, "f2": 1},
        {"unit": 2, "b": 2, "c": 2, "f1": 0, "f2": 0},
    ]
    s09_evs = [
        # Single faulty edge refuting true_unit = 0 (shares single cause "faulty_relay")
        EvidenceItem("bad_edge_0", "sheaf_edge", 1, "person", "public", "confirmed", frozenset(["faulty_relay"]), {"rule": "no_u0"}),
        # Complementary Core 1 for unit 1: f1 != 0 AND f1 != 1 (causes c1, c2)
        EvidenceItem("p1a", "complementary_history", 1, "person", "public", "confirmed", frozenset(["c1"]), {"rule": "u1_no_f1_0"}),
        EvidenceItem("p1b", "complementary_history", 1, "person", "public", "confirmed", frozenset(["c2"]), {"rule": "u1_no_f1_1"}),
        # Complementary Core 2 for unit 1: f2 != 0 AND f2 != 1 (causes c3, c4 — disjoint from {c1, c2}!)
        EvidenceItem("p2a", "complementary_history", 1, "person", "public", "confirmed", frozenset(["c3"]), {"rule": "u1_no_f2_0"}),
        EvidenceItem("p2b", "complementary_history", 1, "person", "public", "confirmed", frozenset(["c4"]), {"rule": "u1_no_f2_1"}),
        # Single-cause refuter for unit 2 (must NOT exclude at k = 1!)
        EvidenceItem("single_u2", "direct_unit", 1, "person", "public", "confirmed", frozenset(["c5"]), {"rule": "no_u2"}),
    ]
    def s09_sat(h, e):
        r = e.payload["rule"]
        if r == "no_u0":
            return h["unit"] != 0
        if r == "u1_no_f1_0":
            return not (h["unit"] == 1 and h["f1"] == 0)
        if r == "u1_no_f1_1":
            return not (h["unit"] == 1 and h["f1"] == 1)
        if r == "u1_no_f2_0":
            return not (h["unit"] == 1 and h["f2"] == 0)
        if r == "u1_no_f2_1":
            return not (h["unit"] == 1 and h["f2"] == 1)
        if r == "no_u2":
            return h["unit"] != 2
        return True

    scenarios.append(Scenario(
        sid="S09_CommonCauseFault_k1",
        name="共通原因誤証拠（k=1）下での複合コアパッキング証明",
        description="1件の誤証拠が真値0を攻撃する状況。無防備なk=0大域MUCは真値0を誤除外するが、Phase 3複合FT検証器は真値0を守りつつ2組の原因素な相補コアで単位1を安全除外。",
        units=[0, 1, 2],
        true_unit=0,
        cutoff=5,
        target_kind="person",
        fault_budget_k=1,
        evidences=s09_evs,
        histories=s09_histories,
        satisfies=s09_sat,
    ))

    # --- S10: Fundamentally Non-Identifiable (Information Deficit Floor) ---
    s10_histories = [{"unit": u} for u in range(4)]
    s10_evs = [
        EvidenceItem("sym1", "direct_unit", 1, "person", "public", "confirmed", frozenset(["c1"]), {"allowed": {0, 1}}),
        EvidenceItem("sym2", "direct_unit", 2, "person", "public", "confirmed", frozenset(["c2"]), {"allowed": {0, 1}}),
    ]
    scenarios.append(Scenario(
        sid="S10_FundamentallyNonIdentifiable",
        name="原理的識別不能（情報不足の下界 C* = {0, 1}）",
        description="全証拠が単位0と単位1に完全対称。いかなる健全アルゴリズムもC*={0,1}を縮小できない。",
        units=[0, 1, 2, 3],
        true_unit=0,
        cutoff=5,
        target_kind="person",
        fault_budget_k=0,
        evidences=s10_evs,
        histories=s10_histories,
        satisfies=lambda h, e: h["unit"] in e.payload["allowed"],
    ))

    # --- S11: Baseline Already Optimal (Honest Non-Improvement Case) ---
    s11_histories = [{"unit": u} for u in range(6)]
    s11_evs = [
        EvidenceItem("d1", "direct_unit", 1, "person", "public", "confirmed", frozenset(["c1"]), {"allowed": {0, 1, 2}}),
        EvidenceItem("d2", "direct_unit", 2, "person", "public", "confirmed", frozenset(["c2"]), {"allowed": {0, 3, 4}}),
        EvidenceItem("d3", "direct_unit", 3, "person", "public", "confirmed", frozenset(["c3"]), {"allowed": {0, 5}}),
    ]
    scenarios.append(Scenario(
        sid="S11_BaselineAlreadyOptimal",
        name="新手法がベースラインを上回れないケース（独立直接観測）",
        description="独立した直接観測のみでベースラインが既にC*={0}に到達。高度推論による追加削減は0。",
        units=list(range(6)),
        true_unit=0,
        cutoff=5,
        target_kind="person",
        fault_budget_k=0,
        evidences=s11_evs,
        histories=s11_histories,
        satisfies=lambda h, e: h["unit"] in e.payload["allowed"],
    ))

    return scenarios


# ============================================================================
# 5b. Extra Diagnostic Scenarios (independent-verification additions, 2026-12-18)
#     These are NOT part of the 11-scenario benchmark and are excluded from all
#     aggregate metrics. They exist to exercise the Research D diagnosis:
#     S12: a unit whose retention causes OVERLAP (fault-tolerance margin AND
#          model-uncertainty margin simultaneously), showing that the
#          single-label diagnosis hides the second cause.
#     S13: a scenario where `model_uncertainty_margin` actually FIRES under the
#          baseline diagnosis (in the original 11 scenarios it never fires,
#          because the only hand-supplied robust-extra unit never survives).
# ============================================================================

def build_extra_scenarios() -> List[Scenario]:
    extras: List[Scenario] = []

    # --- S12: Overlapping retention causes (FT margin ∩ robust margin) ---
    # k = 1. Unit 2 violates the only evidence (cause c1), so its minimum cause
    # cover is 1 <= k: unit 2 is in C_k \ C_ideal (fault-tolerance margin).
    # The same unit 2 is ALSO declared a robust-extra unit (model-uncertainty
    # proxy), so it is in C_robust \ C_ideal as well. The two causes overlap;
    # the priority-ordered single-label diagnosis reports only
    # "fault_tolerance_margin", while the multi-label diagnosis reports both.
    s12_histories = [{"unit": u} for u in range(3)]
    s12_evs = [
        EvidenceItem("e1", "direct_unit", 1, "person", "public", "confirmed", frozenset(["c1"]), {"allowed": {0, 1}}),
    ]
    extras.append(Scenario(
        sid="S12_OverlappingRetentionCauses",
        name="残存原因の重複（誤証拠耐性マージン ∩ モデル不確かさマージン）",
        description="単位2は C_k \\ C_ideal（誤証拠耐性マージン）と C_robust \\ C_ideal（モデル不確かさマージン）の両方に属し、原因が排他でないことを示す追加診断シナリオ（11本のベンチマークには含めない）。",
        units=[0, 1, 2],
        true_unit=0,
        cutoff=5,
        target_kind="person",
        fault_budget_k=1,
        evidences=s12_evs,
        histories=s12_histories,
        satisfies=lambda h, e: h["unit"] in e.payload["allowed"],
        robust_extra_units={2},
    ))

    # --- S13: model_uncertainty_margin actually fires ---
    # Unit 1 has two histories (branch 0 / branch 1). Evidence e1 forbids
    # branch 0, e2 forbids branch 1: NO single evidence refutes unit 1, so the
    # single-evidence baseline (M0) retains it, while the exact oracle (which
    # sees the complementary pair) excludes it. Unit 1 is also declared a
    # robust-extra unit, hence in the baseline single-label diagnosis unit 1 is
    # classified `model_uncertainty_margin` — the category that never fires in
    # the original 11 scenarios. (Its retention under M0 is simultaneously an
    # approximation loss: the multi-label diagnosis shows both causes.)
    s13_histories = [
        {"unit": 0, "branch": -1},
        {"unit": 1, "branch": 0},
        {"unit": 1, "branch": 1},
        {"unit": 2, "branch": -1},
    ]
    s13_evs = [
        EvidenceItem("e1", "complementary_history", 1, "person", "public", "confirmed", frozenset(["c1"]), {"forbid_branch": 0}),
        EvidenceItem("e2", "complementary_history", 2, "person", "public", "confirmed", frozenset(["c2"]), {"forbid_branch": 1}),
        EvidenceItem("e3", "direct_unit", 3, "person", "public", "confirmed", frozenset(["c3"]), {"allowed": {0, 1}}),
    ]
    extras.append(Scenario(
        sid="S13_ModelUncertaintyMarginFires",
        name="モデル不確かさマージンが実際に発火するシナリオ",
        description="相補ペアでのみ除外できる単位1をベースラインが残存させ、かつ robust-extra に含まれるため、単一ラベル診断で model_uncertainty_margin が発火する追加診断シナリオ（11本のベンチマークには含めない）。",
        units=[0, 1, 2],
        true_unit=0,
        cutoff=5,
        target_kind="person",
        fault_budget_k=0,
        evidences=s13_evs,
        histories=s13_histories,
        satisfies=lambda h, e: (h["unit"] in e.payload["allowed"]) if "allowed" in e.payload else (h["branch"] != e.payload["forbid_branch"]),
        robust_extra_units={1},
    ))

    return extras


# ============================================================================
# 6. Run Benchmark & Export Reproducible JSON
# ============================================================================

MODES = [
    "M0_Baseline",
    "M1_ExactOracle",
    "M2_Phase2_PCE",
    "M3_GlobalSheafCSP",
    "M4_HigherOrderComp",
    "M5_MultiWarpPrism",
    "M6_Phase3_Integrated",
]


def main() -> None:
    scenarios = build_scenarios()

    # Measurement methodology for the (non-deterministic) profiling artifact.
    # This text is deterministic and is embedded in both output files.
    measurement_methodology = {
        "window_definition":
            "For every mode, the measured window is the full body of `run_mode`: "
            "admissibility filtering, per-unit history bucketing (preprocessing "
            "shared by all modes, charged to every mode equally), the mode's own "
            "search/packing, certificate verification (for modes that verify), "
            "and the deterministic metric computation. Scenario construction is "
            "outside every window.",
        "oracle_attribution":
            "The exact-oracle computation (`compute_exact_oracle`) is measured "
            "separately per scenario (wall clock + tracemalloc peak) and its "
            "cost is attributed IN FULL to M1_ExactOracle: M1's reported runtime "
            "is oracle_ms + its in-window lookup/copy time, and its reported "
            "peak memory is the maximum of the two sequential phases' traced "
            "peaks. No other mode is charged for the oracle computation: the "
            "other modes do not use the oracle sets for their search (the sets "
            "are used only for scoring, inside their windows like every other "
            "metric computation).",
        "memory":
            "Peak memory is the tracemalloc traced peak of the measured window "
            "(Python-level allocations only; the interpreter and pre-loaded "
            "scenario data are excluded).",
        "status":
            "All timing/memory values are single-run wall-clock samples kept in "
            "the separate profiling artifact `poc_phase3_profiling.json`; they "
            "are non-deterministic and are NOT part of the reproducible results "
            "in `poc_phase3_results.json`.",
    }

    report = {
        "seed": 20261217,
        "scenario_count": len(scenarios),
        "mode_count": len(MODES),
        "metric_definitions": {
            "additional_reduction_over_baseline":
                "Per scenario: max(0, M0_Baseline remaining count - this mode's remaining "
                "count), counted ONLY in scenarios where this mode has zero false "
                "exclusions in that scenario; if the mode falsely excludes the true unit "
                "in a scenario, that scenario contributes 0. This is a SAFETY DISCOUNT: "
                "e.g. M3's raw total-exclusion difference vs M0 is 25 - 20 = 5, but its "
                "reported additional reduction is +3 because the S09 contribution (where "
                "M3 falsely excludes the true unit) is zeroed. Totals are sums over the "
                "11 benchmark scenarios.",
            "approx_loss_recovery_rate":
                "additional_reduction_over_baseline (as defined above, safety-discounted) "
                "divided by the total approximation loss available (sum over scenarios of "
                "max(0, M0 remaining - exact-oracle C_k remaining)). The numerator uses "
                "the safety-discounted value, so M3's rate is 30% (= 3/10), not 50%.",
            "baseline_note":
                "M0_Baseline is a Phase 2-equivalent single-evidence method (exact "
                "single-evidence refutation over the full history space + cause-disjoint "
                "packing). It is NOT a reimplementation of the current Footprint .NET "
                "implementation and NOT a local filter; no direct comparison with the "
                "production implementation exists in this PoC.",
            "safety_discount_scope":
                "The safety discount in `additional_reduction_over_baseline` (and "
                "hence in `approx_loss_recovery_rate`) certifies only an empirical, "
                "per-scenario fact: in each counted scenario the mode did not "
                "falsely exclude THAT scenario's specific ground-truth unit. It is "
                "NOT the soundness property C_k^cause ⊆ C_alg (inclusion of the "
                "ENTIRE ideal candidate set) that is machine-proven in Lean for "
                "the verified modes. In particular M3_GlobalSheafCSP has no such "
                "inclusion guarantee: it falsely excludes the true unit in S09, "
                "and its +3 must not be read as a soundness-backed reduction.",
            "measurement_methodology": measurement_methodology,
            "determinism":
                "This file (`poc_phase3_results.json`) contains only deterministic "
                "results: identical scenario definitions and the fixed seed "
                "reproduce it byte-for-byte (repository AGENTS.md determinism "
                "requirement). All wall-clock timings and measured memory are "
                "confined to the separate optional profiling artifact "
                "`poc_phase3_profiling.json`.",
        },
        "scenarios": [],
        "aggregate_by_mode": {},
        "extra_diagnostic_scenarios": [],
    }

    agg: Dict[str, Dict[str, float]] = {
        m: {
            "total_false_exclusions": 0,
            "c_star_preserved_scenarios": 0,
            "total_excluded": 0,
            "total_additional_over_baseline": 0,
            "total_approx_loss_available": 0,
            "total_approx_loss_recovered": 0,
            "sum_cert_bytes": 0,
        }
        for m in MODES
    }
    # Non-deterministic profiling aggregates (separate artifact, see below).
    pagg: Dict[str, Dict[str, float]] = {
        m: {"sum_runtime_ms": 0.0, "sum_verify_ms": 0.0} for m in MODES
    }
    profiling = {
        "artifact": "poc_phase3_profiling",
        "note":
            "Non-deterministic profiling measurements (wall-clock timings and "
            "tracemalloc memory peaks). This artifact is regenerated on every "
            "run, is NOT byte-reproducible, and is NOT part of the reproducible "
            "report `poc_phase3_results.json`.",
        "seed": 20261217,
        "measurement_methodology": measurement_methodology,
        "scenarios": [],
        "aggregate_by_mode": {},
    }

    for sc in scenarios:
        # Measure the exact-oracle computation itself (P2 correction): its cost
        # is attributed in full to M1_ExactOracle below.
        tracemalloc.start()
        _oracle_t0 = time.perf_counter()
        c_k0, c_k, min_cover = compute_exact_oracle(sc)
        oracle_ms = (time.perf_counter() - _oracle_t0) * 1000.0
        _, oracle_peak_bytes = tracemalloc.get_traced_memory()
        tracemalloc.stop()

        mode_results = {}
        mode_profiling = {}
        for m in MODES:
            res, prof = run_mode(m, sc, c_k, c_k0)
            if m == "M1_ExactOracle":
                # M1 IS the oracle: charge it the oracle computation itself
                # plus its in-window lookup/copy time. Peak memory is the max
                # of the two sequential phases' traced peaks.
                prof = {
                    "runtime_ms": round(oracle_ms + prof["runtime_ms"], 4),
                    "verify_ms": prof["verify_ms"],
                    "peak_mem_kib": round(
                        max(oracle_peak_bytes / 1024.0, prof["peak_mem_kib"]), 2
                    ),
                }
            mode_results[m] = res
            mode_profiling[m] = prof

        base_rem = mode_results["M0_Baseline"]["remaining_count"]
        oracle_rem = len(c_k)
        approx_loss = max(0, base_rem - oracle_rem)

        for m in MODES:
            r = mode_results[m]
            # Safety-discounted additional reduction (see report["metric_definitions"]):
            # a scenario contributes max(0, base - remaining) only if this mode has NO
            # false exclusion in that scenario; otherwise the scenario contributes 0.
            add_red = max(0, base_rem - r["remaining_count"]) if r["false_exclusions"] == 0 else 0
            rec_rate = (add_red / approx_loss) if approx_loss > 0 else (1.0 if r["remaining_count"] == oracle_rem else 0.0)
            r["additional_reduction_over_baseline"] = add_red
            r["approx_loss_recovery_rate"] = round(rec_rate, 4)

            a = agg[m]
            a["total_false_exclusions"] += r["false_exclusions"]
            a["c_star_preserved_scenarios"] += 1 if r["contains_c_star"] else 0
            a["total_excluded"] += r["excluded_count"]
            a["total_additional_over_baseline"] += add_red
            a["total_approx_loss_available"] += approx_loss
            a["total_approx_loss_recovered"] += add_red
            a["sum_cert_bytes"] += r["cert_total_bytes"]

            pa = pagg[m]
            mp = mode_profiling[m]
            pa["sum_runtime_ms"] = round(pa["sum_runtime_ms"] + mp["runtime_ms"], 4)
            pa["sum_verify_ms"] = round(pa["sum_verify_ms"] + mp["verify_ms"], 4)

        sc_entry = {
            "sid": sc.sid,
            "name": sc.name,
            "description": sc.description,
            "total_units": len(sc.units),
            "true_unit": sc.true_unit,
            "fault_budget_k": sc.fault_budget_k,
            "admissible_evidence_count": sum(1 for e in sc.evidences if e.is_admissible(sc.cutoff, sc.target_kind)),
            "c_ideal_k0": sorted(c_k0),
            "c_ideal_k": sorted(c_k),
            "baseline_approx_loss": approx_loss,
            "min_cause_cover_per_unit": {str(u): min_cover[u] for u in sc.units},
            "modes": mode_results,
            "mobius_order3": compute_mobius_order3(sc),
            "gap_diagnostics_phase3": compute_gap_diagnostics(
                sc, set(mode_results["M6_Phase3_Integrated"]["remaining_units"]), c_k0, c_k
            ),
            "gap_diagnostics_baseline": compute_gap_diagnostics(
                sc, set(mode_results["M0_Baseline"]["remaining_units"]), c_k0, c_k
            ),
            "voi_analysis": compute_voi_analysis(
                sc, set(mode_results["M6_Phase3_Integrated"]["remaining_units"])
            ),
        }
        report["scenarios"].append(sc_entry)
        profiling["scenarios"].append({
            "sid": sc.sid,
            "oracle_computation": {
                "runtime_ms": round(oracle_ms, 4),
                "peak_mem_kib": round(oracle_peak_bytes / 1024.0, 2),
                "attributed_to": "M1_ExactOracle",
            },
            "modes": mode_profiling,
        })

    for m, a in agg.items():
        avail = a["total_approx_loss_available"]
        a["overall_approx_loss_recovery_rate"] = round(
            a["total_approx_loss_recovered"] / avail if avail > 0 else 1.0, 4
        )
        report["aggregate_by_mode"][m] = a
    profiling["aggregate_by_mode"] = pagg

    # Extra diagnostic scenarios (separate frame; NOT part of the 11-scenario
    # benchmark aggregates above). Purpose: exercise the Research D diagnosis —
    # overlapping retention causes (S12) and a firing model_uncertainty_margin
    # (S13) — and contrast single-label vs multi-label diagnosis.
    for sc in build_extra_scenarios():
        c_k0, c_k, _mc = compute_exact_oracle(sc)
        m0, _prof0 = run_mode("M0_Baseline", sc, c_k, c_k0)
        m6, _prof6 = run_mode("M6_Phase3_Integrated", sc, c_k, c_k0)
        report["extra_diagnostic_scenarios"].append({
            "sid": sc.sid,
            "name": sc.name,
            "description": sc.description,
            "total_units": len(sc.units),
            "true_unit": sc.true_unit,
            "fault_budget_k": sc.fault_budget_k,
            "c_ideal_k0": sorted(c_k0),
            "c_ideal_k": sorted(c_k),
            "robust_extra_units": sorted(sc.robust_extra_units),
            "m0_remaining_units": m0["remaining_units"],
            "m6_remaining_units": m6["remaining_units"],
            "diagnosis_single_label_baseline": compute_gap_diagnostics(
                sc, set(m0["remaining_units"]), c_k0, c_k)["per_unit_diagnosis"],
            "diagnosis_single_label_phase3": compute_gap_diagnostics(
                sc, set(m6["remaining_units"]), c_k0, c_k)["per_unit_diagnosis"],
            "diagnosis_multilabel_baseline": compute_gap_diagnostics_multilabel(
                sc, set(m0["remaining_units"]), c_k0, c_k),
            "diagnosis_multilabel_phase3": compute_gap_diagnostics_multilabel(
                sc, set(m6["remaining_units"]), c_k0, c_k),
        })

    out_path = Path(__file__).parent / "poc_phase3_results.json"
    out_path.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    # Separate optional profiling artifact (non-deterministic; NOT part of the
    # reproducible report above and not tracked as a result).
    prof_path = Path(__file__).parent / "poc_phase3_profiling.json"
    prof_path.write_text(json.dumps(profiling, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    # Print compact summary table
    print("=== Phase 3 PoC Summary (11 Scenarios x 7 Modes) ===")
    print(f"{'Mode':<22} | {'FalseExcl':>9} | {'C*Preserv':>9} | {'TotalExcl':>9} | {'AddVsBase':>9} | {'LossRecov':>9} | {'Time(ms)':>8} | {'Verif(ms)':>9}")
    print("-" * 105)
    for m in MODES:
        a = report["aggregate_by_mode"][m]
        pa = profiling["aggregate_by_mode"][m]
        print(
            f"{m:<22} | {a['total_false_exclusions']:>9} | "
            f"{a['c_star_preserved_scenarios']:>6}/11 | {a['total_excluded']:>9} | "
            f"{a['total_additional_over_baseline']:>9} | {a['overall_approx_loss_recovery_rate']*100:>8.1f}% | "
            f"{pa['sum_runtime_ms']:>8.2f} | {pa['sum_verify_ms']:>9.3f}"
        )
    print("\n=== Per-Scenario Remaining Candidate Count (Baseline vs Phase2 vs Phase3 vs Oracle) ===")
    for s in report["scenarios"]:
        m0 = s["modes"]["M0_Baseline"]
        m2 = s["modes"]["M2_Phase2_PCE"]
        m3 = s["modes"]["M3_GlobalSheafCSP"]
        m6 = s["modes"]["M6_Phase3_Integrated"]
        m1 = s["modes"]["M1_ExactOracle"]
        print(
            f"{s['sid']:<38} | U={s['total_units']} | "
            f"Base={m0['remaining_count']} | Ph2={m2['remaining_count']} | "
            f"Sheaf0={m3['remaining_count']}(FE={m3['false_exclusions']}) | "
            f"Ph3={m6['remaining_count']}(FE={m6['false_exclusions']}) | Oracle={m1['remaining_count']}"
        )


if __name__ == "__main__":
    main()
