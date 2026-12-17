#!/usr/bin/env python3
"""
Footprint Phase 2 Executable Research PoC:
Proof-Carrying, Common-Cause Fault-Tolerant, Soundly-Approximated Inference Engine.

Compares 5 inference architectures:
  1. OracleExact           : Exact full trajectory enumeration (reference oracle)
  2. ZeroFault             : k=0 joint consistency (no fault tolerance)
  3. CauseFT               : Exact k-cause-fault-tolerant outer set (overlapping CauseModel)
  4. CompactPCE_FT         : Untrusted solver + tiny independent compact verifier (O(|blocks|*k^2), no Ω enum)
  5. AbstractAccel_PCE_FT  : Sound spatial-box abstraction + nested CEGAR + FT proof-carrying pruning

Deterministic (SEED = 20261217). Standard library only.
Strictly isolated from .NET code, Stage A tests, CI, and real personal data.
"""

from __future__ import annotations

import itertools
import json
import sys
import time
import tracemalloc
from dataclasses import dataclass, field
from pathlib import Path
from typing import Callable, Optional


SEED = 20261217


# ---------------------------------------------------------------------------
# 1. Core Domain Model (Aligned with FootprintWeftMath.Basic & Phase2 Lean)
# ---------------------------------------------------------------------------
Coord = tuple[int, int]  # (x, y) confirmation unit on W x H grid
History = tuple[Coord, ...]  # trajectory of length T+1: (p_0, p_1, ..., p_T)


def manhattan(a: Coord, b: Coord) -> int:
    return abs(a[0] - b[0]) + abs(a[1] - b[1])


@dataclass(frozen=True)
class QueryContext:
    model_id: int
    cutoff_time: int
    target_kind: str  # "person" | "device"
    target_time: int
    unit: Coord


@dataclass(frozen=True)
class EvidenceRecord:
    ev_id: str
    obs_time: int
    receipt_time: int
    target_kind: str       # "person" | "device"
    visibility: str        # "public" | "private"
    state: str             # "confirmed" | "unconfirmed" | "unknown"
    role: str              # "joint" | "non_restricting"
    root_source: str       # ancestry / root source ID
    # Constraint semantics: at obs_time, target is within radius `radius` of `center`
    # (or if role == "non_restricting", vacuously true for all histories).
    center: Coord
    radius: int

    def is_admissible(self, cutoff_tau: int, kind: str) -> bool:
        return (
            self.visibility == "public"
            and self.state == "confirmed"
            and self.target_kind == kind
            and self.receipt_time <= cutoff_tau
        )

    def satisfied_by_history(self, h: History) -> bool:
        if self.role == "non_restricting":
            return True
        return manhattan(h[self.obs_time], self.center) <= self.radius

    def unit_impossible_at_t(self, u: Coord, target_time: int, max_speed: int) -> bool:
        """Sound, O(1) unit-level refutation lemma (triangle inequality in Manhattan metric):
        If dist(u, center) > radius + max_speed * |target_time - obs_time|,
        then NO valid trajectory reaching u at target_time can satisfy this evidence."""
        if self.role == "non_restricting":
            return False
        dt = abs(target_time - self.obs_time)
        return manhattan(u, self.center) > self.radius + max_speed * dt


@dataclass(frozen=True)
class CauseModel:
    causes: frozenset[str]
    affects: dict[str, frozenset[str]]  # cause_id -> frozenset of ev_ids it can corrupt

    def pairwise_cause_disjoint(self, witnesses: frozenset[str]) -> bool:
        """Exact Lean `pairwiseCauseDisjointB` check in O(|Causes| * |W|^2)."""
        for c in self.causes:
            aff = self.affects.get(c, frozenset())
            hit = 0
            for w in witnesses:
                if w in aff:
                    hit += 1
                    if hit >= 2:
                        return False
        return True

    def covered_by_at_most_k_causes(self, violated: frozenset[str], k: int) -> bool:
        """Exact Set Cover check for small k (used by reference oracle)."""
        if not violated:
            return True
        if k <= 0:
            return False
        cause_list = sorted(self.causes)
        for r in range(1, min(k, len(cause_list)) + 1):
            for comb in itertools.combinations(cause_list, r):
                cov: set[str] = set()
                for c in comb:
                    cov.update(self.affects.get(c, frozenset()))
                if violated.issubset(cov):
                    return True
        return False


# ---------------------------------------------------------------------------
# 2. Abstract Spatial Box Domain (Theme A + Phase 2 Research 4)
# ---------------------------------------------------------------------------
@dataclass(frozen=True)
class SpatialBox:
    x_min: int
    x_max: int
    y_min: int
    y_max: int

    def contains(self, u: Coord) -> bool:
        return self.x_min <= u[0] <= self.x_max and self.y_min <= u[1] <= self.y_max

    def units(self) -> list[Coord]:
        return [
            (x, y)
            for x in range(self.x_min, self.x_max + 1)
            for y in range(self.y_min, self.y_max + 1)
        ]

    def min_manhattan_to(self, p: Coord) -> int:
        dx = 0 if self.x_min <= p[0] <= self.x_max else min(abs(p[0] - self.x_min), abs(p[0] - self.x_max))
        dy = 0 if self.y_min <= p[1] <= self.y_max else min(abs(p[1] - self.y_min), abs(p[1] - self.y_max))
        return dx + dy

    def refuted_by_evidence(self, ev: EvidenceRecord, target_time: int, max_speed: int) -> bool:
        """Sound O(1) abstract block refutation: if EVERY point in the box is outside
        reachable radius from ev.center, then Disjoint(gamma(box), S(ev)) holds!"""
        if ev.role == "non_restricting":
            return False
        dt = abs(target_time - ev.obs_time)
        return self.min_manhattan_to(ev.center) > ev.radius + max_speed * dt

    def split(self) -> list["SpatialBox"]:
        """Nested CEGAR split: strictly partitions box into smaller sub-boxes."""
        dx = self.x_max - self.x_min
        dy = self.y_max - self.y_min
        if dx == 0 and dy == 0:
            return [self]
        if dx >= dy:
            xm = (self.x_min + self.x_max) // 2
            return [
                SpatialBox(self.x_min, xm, self.y_min, self.y_max),
                SpatialBox(xm + 1, self.x_max, self.y_min, self.y_max),
            ]
        ym = (self.y_min + self.y_max) // 2
        return [
            SpatialBox(self.x_min, self.x_max, self.y_min, ym),
            SpatialBox(self.x_min, self.x_max, ym + 1, self.y_max),
        ]


# ---------------------------------------------------------------------------
# 3. Context-Bound Compact Fault-Tolerant Certificate & Independent Verifier
# ---------------------------------------------------------------------------
@dataclass(frozen=True)
class CompactFTCert:
    ctx: QueryContext
    cert_budget: int
    kind: str  # "direct_unit" | "abstract_box"
    witnesses: frozenset[str]
    box: Optional[SpatialBox] = None

    def serialized_bytes(self) -> int:
        payload = {
            "ctx": [self.ctx.model_id, self.ctx.cutoff_time, self.ctx.target_kind, self.ctx.target_time, list(self.ctx.unit)],
            "k": self.cert_budget,
            "kind": self.kind,
            "W": sorted(self.witnesses),
            "box": [self.box.x_min, self.box.x_max, self.box.y_min, self.box.y_max] if self.box else None,
        }
        return len(json.dumps(payload, separators=(",", ":")).encode("utf-8"))


def verify_compact_ft_cert(
    ev_map: dict[str, EvidenceRecord],
    cm: CauseModel,
    expected_ctx: QueryContext,
    required_budget: int,
    max_speed: int,
    cert: Optional[CompactFTCert],
) -> bool:
    """Tiny, independent, executable verifier mirroring Lean `verifyFTCert`.
    NEVER enumerates histories Ω. Runs in O(|W| + |Causes| * |W|^2)."""
    if cert is None:
        return False
    if cert.ctx != expected_ctx:
        return False
    if required_budget > cert.cert_budget:
        return False
    if len(cert.witnesses) < required_budget + 1:
        return False
    if not cm.pairwise_cause_disjoint(cert.witnesses):
        return False
    for w_id in cert.witnesses:
        ev = ev_map.get(w_id)
        if ev is None:
            return False
        if not ev.is_admissible(expected_ctx.cutoff_time, expected_ctx.target_kind):
            return False
        if cert.kind == "direct_unit":
            if not ev.unit_impossible_at_t(expected_ctx.unit, expected_ctx.target_time, max_speed):
                return False
        elif cert.kind == "abstract_box":
            if cert.box is None or not cert.box.contains(expected_ctx.unit):
                return False
            if not cert.box.refuted_by_evidence(ev, expected_ctx.target_time, max_speed):
                return False
        else:
            return False
    return True


# ---------------------------------------------------------------------------
# 4. Five Inference Engines
# ---------------------------------------------------------------------------
def enumerate_histories(width: int, height: int, T: int, max_speed: int) -> list[History]:
    coords = [(x, y) for x in range(width) for y in range(height)]
    neighbors = {
        u: [v for v in coords if manhattan(u, v) <= max_speed]
        for u in coords
    }
    paths: list[list[Coord]] = [[u] for u in coords]
    for _ in range(T):
        nxt = []
        for p in paths:
            last = p[-1]
            for v in neighbors[last]:
                nxt.append(p + [v])
        paths = nxt
    return [tuple(p) for p in paths]


def run_oracle_exact(
    histories: list[History],
    evidence: list[EvidenceRecord],
    cm: CauseModel,
    cutoff_tau: int,
    target_kind: str,
    target_time: int,
    k: int,
) -> set[Coord]:
    adm = [e for e in evidence if e.is_admissible(cutoff_tau, target_kind)]
    outer: set[Coord] = set()
    for h in histories:
        violated = frozenset(e.ev_id for e in adm if not e.satisfied_by_history(h))
        if cm.covered_by_at_most_k_causes(violated, k):
            outer.add(h[target_time])
    return outer


def run_root_group_ft_oracle(
    histories: list[History],
    evidence: list[EvidenceRecord],
    cutoff_tau: int,
    target_kind: str,
    target_time: int,
    k: int,
) -> set[Coord]:
    """Naive disjoint root-source group fault tolerance (ignores overlapping common causes!)."""
    adm = [e for e in evidence if e.is_admissible(cutoff_tau, target_kind)]
    outer: set[Coord] = set()
    for h in histories:
        violated_roots = {e.root_source for e in adm if not e.satisfied_by_history(h)}
        if len(violated_roots) <= k:
            outer.add(h[target_time])
    return outer


def find_k_plus_1_disjoint_witnesses(
    candidate_ids: list[str], cm: CauseModel, k: int
) -> Optional[frozenset[str]]:
    """Greedy / exact small-k packing search to find (k+1) pairwise cause-disjoint witnesses."""
    need = k + 1
    if len(candidate_ids) < need:
        return None
    for comb in itertools.combinations(candidate_ids, need):
        wset = frozenset(comb)
        if cm.pairwise_cause_disjoint(wset):
            return wset
    return None


def run_compact_pce_ft(
    width: int,
    height: int,
    evidence: list[EvidenceRecord],
    cm: CauseModel,
    model_id: int,
    cutoff_tau: int,
    target_kind: str,
    target_time: int,
    max_speed: int,
    k: int,
    cert_override: Optional[Callable[[Coord, Optional[CompactFTCert]], Optional[CompactFTCert]]] = None,
) -> dict:
    """Compact Proof-Carrying Exclusion Engine (direct unit-level certificates, NO Ω enum)."""
    ev_map = {e.ev_id: e for e in evidence}
    adm = [e for e in evidence if e.is_admissible(cutoff_tau, target_kind)]
    all_units = [(x, y) for x in range(width) for y in range(height)]

    t_gen0 = time.perf_counter()
    proposed: dict[Coord, Optional[CompactFTCert]] = {}
    for u in all_units:
        ctx = QueryContext(model_id, cutoff_tau, target_kind, target_time, u)
        refuters = [e.ev_id for e in adm if e.unit_impossible_at_t(u, target_time, max_speed)]
        wset = find_k_plus_1_disjoint_witnesses(refuters, cm, k)
        cert = CompactFTCert(ctx, k, "direct_unit", wset) if wset is not None else None
        if cert_override is not None:
            cert = cert_override(u, cert)
        proposed[u] = cert
    t_gen_ms = (time.perf_counter() - t_gen0) * 1000.0

    t_ver0 = time.perf_counter()
    retained: set[Coord] = set()
    accepted_certs: dict[Coord, CompactFTCert] = {}
    rejected_count = 0
    for u in all_units:
        ctx = QueryContext(model_id, cutoff_tau, target_kind, target_time, u)
        cert = proposed[u]
        if verify_compact_ft_cert(ev_map, cm, ctx, k, max_speed, cert):
            assert cert is not None
            accepted_certs[u] = cert
        else:
            if cert is not None:
                rejected_count += 1
            retained.add(u)
    t_ver_ms = (time.perf_counter() - t_ver0) * 1000.0
    total_bytes = sum(c.serialized_bytes() for c in accepted_certs.values())

    return {
        "outer_units": retained,
        "certs": accepted_certs,
        "gen_ms": round(t_gen_ms, 4),
        "ver_ms": round(t_ver_ms, 4),
        "cert_count": len(accepted_certs),
        "total_cert_bytes": total_bytes,
        "rejected_certs": rejected_count,
    }


def run_abstract_accel_pce_ft(
    width: int,
    height: int,
    evidence: list[EvidenceRecord],
    cm: CauseModel,
    model_id: int,
    cutoff_tau: int,
    target_kind: str,
    target_time: int,
    max_speed: int,
    k: int,
    max_cegar_depth: int = 8,
) -> dict:
    """Sound Spatial-Box Abstract Acceleration + Nested CEGAR Splitting + FT Proof-Carrying Pruning.
    Prunes entire spatial boxes with a single (k+1)-cause-disjoint certificate without
    enumerating histories or even individual units inside pruned boxes!"""
    ev_map = {e.ev_id: e for e in evidence}
    adm = [e for e in evidence if e.is_admissible(cutoff_tau, target_kind)]

    t_gen0 = time.perf_counter()
    root_box = SpatialBox(0, width - 1, 0, height - 1)
    worklist: list[tuple[SpatialBox, int]] = [(root_box, 0)]
    pruned_box_certs: list[tuple[SpatialBox, frozenset[str]]] = []
    surviving_units: set[Coord] = set()
    boxes_visited = 0

    while worklist:
        box, depth = worklist.pop()
        boxes_visited += 1
        refuters = [e.ev_id for e in adm if box.refuted_by_evidence(e, target_time, max_speed)]
        wset = find_k_plus_1_disjoint_witnesses(refuters, cm, k)
        if wset is not None:
            pruned_box_certs.append((box, wset))
            continue
        # Coarse box cannot be refuted; split via nested CEGAR if possible
        children = box.split()
        if len(children) > 1 and depth < max_cegar_depth:
            for ch in children:
                worklist.append((ch, depth + 1))
        else:
            surviving_units.update(box.units())
    t_gen_ms = (time.perf_counter() - t_gen0) * 1000.0

    # Independent verification of pruned boxes (verifies box-level certs directly!)
    t_ver0 = time.perf_counter()
    verified_pruned_units: set[Coord] = set()
    verified_box_count = 0
    total_bytes = 0
    for box, wset in pruned_box_certs:
        rep_u = (box.x_min, box.y_min)
        ctx = QueryContext(model_id, cutoff_tau, target_kind, target_time, rep_u)
        cert = CompactFTCert(ctx, k, "abstract_box", wset, box=box)
        if verify_compact_ft_cert(ev_map, cm, ctx, k, max_speed, cert):
            verified_box_count += 1
            total_bytes += cert.serialized_bytes()
            verified_pruned_units.update(box.units())
        else:
            surviving_units.update(box.units())
    t_ver_ms = (time.perf_counter() - t_ver0) * 1000.0

    all_units = {(x, y) for x in range(width) for y in range(height)}
    retained = all_units - verified_pruned_units
    return {
        "outer_units": retained,
        "gen_ms": round(t_gen_ms, 4),
        "ver_ms": round(t_ver_ms, 4),
        "boxes_visited": boxes_visited,
        "verified_box_certs": verified_box_count,
        "total_cert_bytes": total_bytes,
    }


# ---------------------------------------------------------------------------
# 5. Comprehensive Scenario Suite (S1–S8)
# ---------------------------------------------------------------------------
def run_all_scenarios() -> dict:
    # Base 4x4 grid, T=3 (4 ticks: t=0,1,2,3), max_speed=1
    W, H, T, VMAX = 4, 4, 3, 1
    total_units = W * H
    t0_enum = time.perf_counter()
    histories_4x4 = enumerate_histories(W, H, T, VMAX)
    enum_ms_4x4 = round((time.perf_counter() - t0_enum) * 1000.0, 3)

    # True person history h* = ((0,0), (0,1), (1,1), (1,1)) -> u* = (1,1) at t=3
    u_star: Coord = (1, 1)

    results: dict = {
        "seed": SEED,
        "base_grid": {"width": W, "height": H, "T": T, "max_speed": VMAX,
                      "n_units": total_units, "n_histories": len(histories_4x4),
                      "history_enum_ms": enum_ms_4x4},
        "scenarios": {},
    }

    # --- S1: Clean nominal (two independent valid observations) ---
    ev_s1 = [
        EvidenceRecord("e_cam1", 1, 2, "person", "public", "confirmed", "joint", "R1", (0, 1), 0),
        EvidenceRecord("e_wit2", 2, 3, "person", "public", "confirmed", "joint", "R2", (1, 1), 0),
    ]
    cm_s1 = CauseModel(frozenset({"C1", "C2"}), {"C1": frozenset({"e_cam1"}), "C2": frozenset({"e_wit2"})})
    o_s1_k0 = run_oracle_exact(histories_4x4, ev_s1, cm_s1, 5, "person", 3, k=0)
    o_s1_k1 = run_oracle_exact(histories_4x4, ev_s1, cm_s1, 5, "person", 3, k=1)
    pce_s1_k0 = run_compact_pce_ft(W, H, ev_s1, cm_s1, 1, 5, "person", 3, VMAX, k=0)
    pce_s1_k1 = run_compact_pce_ft(W, H, ev_s1, cm_s1, 1, 5, "person", 3, VMAX, k=1)
    abs_s1_k1 = run_abstract_accel_pce_ft(W, H, ev_s1, cm_s1, 1, 5, "person", 3, VMAX, k=1)
    results["scenarios"]["S1_clean_nominal"] = {
        "k0_oracle_size": len(o_s1_k0),
        "k0_pce_size": len(pce_s1_k0["outer_units"]),
        "k0_pce_superset_of_oracle": o_s1_k0.issubset(pce_s1_k0["outer_units"]),
        "k0_truth_retained": u_star in pce_s1_k0["outer_units"],
        "k1_oracle_size": len(o_s1_k1),
        "k1_pce_size": len(pce_s1_k1["outer_units"]),
        "k1_abs_size": len(abs_s1_k1["outer_units"]),
        "k1_pce_superset_of_oracle": o_s1_k1.issubset(pce_s1_k1["outer_units"]),
        "k1_abs_superset_of_oracle": o_s1_k1.issubset(abs_s1_k1["outer_units"]),
        "k1_truth_retained": u_star in pce_s1_k1["outer_units"] and u_star in abs_s1_k1["outer_units"],
        "k1_reduction_rate_pce": round(1.0 - len(pce_s1_k1["outer_units"]) / total_units, 4),
    }

    # --- S2: Person-Device Separation Common-Cause Failure across DISTINCT Root Sources ---
    # e_ble (root R_BLE) and e_cell (root R_CELL) BOTH observe the separated Device at (3,3)
    # while true Person is at (1,1)! Both are corrupted by ONE common cause C_PD_SEP.
    # Meanwhile e_cam1 (root R_CAM) and e_wit2 (root R_WIT) are independent valid Person obs.
    ev_s2 = [
        EvidenceRecord("e_cam1", 1, 2, "person", "public", "confirmed", "joint", "R_CAM", (0, 1), 0),
        EvidenceRecord("e_wit2", 2, 3, "person", "public", "confirmed", "joint", "R_WIT", (1, 1), 0),
        # Mislabeled as person-proxy in evidence stream, corrupted by C_PD_SEP
        EvidenceRecord("e_ble", 2, 3, "person", "public", "confirmed", "joint", "R_BLE", (3, 3), 0),
        EvidenceRecord("e_cell", 3, 3, "person", "public", "confirmed", "joint", "R_CELL", (3, 3), 0),
    ]
    cm_s2 = CauseModel(
        frozenset({"C_CAM", "C_WIT", "C_PD_SEP"}),
        {
            "C_CAM": frozenset({"e_cam1"}),
            "C_WIT": frozenset({"e_wit2"}),
            "C_PD_SEP": frozenset({"e_ble", "e_cell"}),
        },
    )
    z_s2 = run_oracle_exact(histories_4x4, ev_s2, cm_s2, 5, "person", 3, k=0)
    rg_s2 = run_root_group_ft_oracle(histories_4x4, ev_s2, 5, "person", 3, k=1)
    cft_s2 = run_oracle_exact(histories_4x4, ev_s2, cm_s2, 5, "person", 3, k=1)
    pce_s2 = run_compact_pce_ft(W, H, ev_s2, cm_s2, 1, 5, "person", 3, VMAX, k=1)
    abs_s2 = run_abstract_accel_pce_ft(W, H, ev_s2, cm_s2, 1, 5, "person", 3, VMAX, k=1)
    results["scenarios"]["S2_person_device_common_cause"] = {
        "zero_fault_truth_retained": u_star in z_s2,
        "zero_fault_outer_size": len(z_s2),
        "naive_root_group_k1_truth_retained": u_star in rg_s2,
        "naive_root_group_k1_outer_size": len(rg_s2),
        "cause_ft_k1_oracle_truth_retained": u_star in cft_s2,
        "cause_ft_k1_oracle_size": len(cft_s2),
        "compact_pce_k1_truth_retained": u_star in pce_s2["outer_units"],
        "compact_pce_k1_size": len(pce_s2["outer_units"]),
        "compact_pce_k1_superset_of_oracle": cft_s2.issubset(pce_s2["outer_units"]),
        "abstract_pce_k1_truth_retained": u_star in abs_s2["outer_units"],
        "abstract_pce_k1_size": len(abs_s2["outer_units"]),
        "abstract_pce_k1_superset_of_oracle": cft_s2.issubset(abs_s2["outer_units"]),
        "key_finding": "ZeroFault and disjoint RootGroup(k=1) BOTH falsely exclude u*=(1,1); CauseFT & CompactPCE(k=1) retain u* safely.",
    }

    # --- S3: Delayed Receipt (> tau), Private, Unknown, NonRestricting ---
    ev_s3 = [
        EvidenceRecord("e_future", 2, 10, "person", "public", "confirmed", "joint", "R1", (3, 3), 0),
        EvidenceRecord("e_priv", 2, 2, "person", "private", "confirmed", "joint", "R2", (3, 3), 0),
        EvidenceRecord("e_unk", 2, 2, "person", "public", "unknown", "joint", "R3", (3, 3), 0),
        EvidenceRecord("e_nonres", 2, 2, "person", "public", "confirmed", "non_restricting", "R4", (3, 3), 0),
    ]
    cm_s3 = CauseModel(frozenset({"C1", "C2", "C3", "C4"}), {f"C{i}": frozenset({e.ev_id}) for i, e in enumerate(ev_s3, 1)})
    pce_s3 = run_compact_pce_ft(W, H, ev_s3, cm_s3, 1, 5, "person", 3, VMAX, k=0)
    results["scenarios"]["S3_delayed_private_unknown"] = {
        "outer_size": len(pce_s3["outer_units"]),
        "all_16_units_retained": len(pce_s3["outer_units"]) == total_units,
        "certs_accepted": pce_s3["cert_count"],
    }

    # --- S4: Evidence Addition (Cert Reuse) vs Retraction (Cert Invalidation) ---
    ev_s4_add = ev_s1 + [
        EvidenceRecord("e_extra", 0, 4, "person", "public", "confirmed", "joint", "R3", (0, 0), 0)
    ]
    ev_map_add = {e.ev_id: e for e in ev_s4_add}
    cm_s4 = CauseModel(frozenset({"C1", "C2", "C3"}), {"C1": frozenset({"e_cam1"}), "C2": frozenset({"e_wit2"}), "C3": frozenset({"e_extra"})})
    reused_valid = sum(
        1 for u, c in pce_s1_k1["certs"].items()
        if verify_compact_ft_cert(ev_map_add, cm_s4, QueryContext(1, 5, "person", 3, u), 1, VMAX, c)
    )
    # Now retract e_wit2
    ev_map_ret = {"e_cam1": ev_s1[0]}
    surviving_after_retract = sum(
        1 for u, c in pce_s1_k1["certs"].items()
        if verify_compact_ft_cert(ev_map_ret, cm_s1, QueryContext(1, 5, "person", 3, u), 1, VMAX, c)
    )
    results["scenarios"]["S4_reuse_and_retraction"] = {
        "initial_k1_certs": pce_s1_k1["cert_count"],
        "reused_valid_after_addition": reused_valid,
        "reuse_rate_after_addition": round(reused_valid / max(1, pce_s1_k1["cert_count"]), 4),
        "valid_after_retracting_e_wit2": surviving_after_retract,
        "all_affected_invalidated_on_retraction": surviving_after_retract == 0,
    }

    # --- S5: Adversarial Forged / Shared-Cause / Wrong-Entity / Wrong-Cutoff Certificates ---
    def adversarial_override(u: Coord, honest_cert: Optional[CompactFTCert]) -> Optional[CompactFTCert]:
        if u == u_star:
            # Forge 1: try to exclude u_star using shared-cause witnesses {e_ble, e_cell}
            return CompactFTCert(QueryContext(1, 5, "person", 3, u), 1, "direct_unit", frozenset({"e_ble", "e_cell"}))
        if u == (0, 1):
            # Forge 2: wrong target_kind ("device")
            return CompactFTCert(QueryContext(1, 5, "device", 3, u), 1, "direct_unit", frozenset({"e_cam1", "e_wit2"}))
        if u == (1, 0):
            # Forge 3: non-existent evidence ID
            return CompactFTCert(QueryContext(1, 5, "person", 3, u), 1, "direct_unit", frozenset({"e_cam1", "e_fake"}))
        if u == (1, 2):
            # Forge 4: insufficient budget cert (k=0 cert submitted for k=1 query)
            return CompactFTCert(QueryContext(1, 5, "person", 3, u), 0, "direct_unit", frozenset({"e_cam1"}))
        return honest_cert

    pce_s5 = run_compact_pce_ft(W, H, ev_s2, cm_s2, 1, 5, "person", 3, VMAX, k=1, cert_override=adversarial_override)
    results["scenarios"]["S5_adversarial_forged_certs"] = {
        "forged_certs_injected": 4,
        "forged_certs_rejected": pce_s5["rejected_certs"],
        "rejection_rate": round(pce_s5["rejected_certs"] / 4.0, 4),
        "truth_retained": u_star in pce_s5["outer_units"],
        "superset_of_oracle": cft_s2.issubset(pce_s5["outer_units"]),
    }

    # --- S6: Solver Timeout / Failure (returns None on 50% of units) ---
    def timeout_override(u: Coord, honest_cert: Optional[CompactFTCert]) -> Optional[CompactFTCert]:
        return None if (u[0] + u[1]) % 2 == 0 else honest_cert

    pce_s6 = run_compact_pce_ft(W, H, ev_s2, cm_s2, 1, 5, "person", 3, VMAX, k=1, cert_override=timeout_override)
    results["scenarios"]["S6_solver_timeout_failsafe"] = {
        "truth_retained": u_star in pce_s6["outer_units"],
        "superset_of_oracle": cft_s2.issubset(pce_s6["outer_units"]),
        "outer_size_with_50pct_timeouts": len(pce_s6["outer_units"]),
    }

    # --- S7: Fault Model Assumption Violation (2 independent causes fail > budget k=1) ---
    ev_s7 = [
        EvidenceRecord("e_bad1", 2, 2, "person", "public", "confirmed", "joint", "R1", (3, 3), 0),
        EvidenceRecord("e_bad2", 3, 3, "person", "public", "confirmed", "joint", "R2", (3, 3), 0),
    ]
    cm_s7 = CauseModel(frozenset({"C1", "C2"}), {"C1": frozenset({"e_bad1"}), "C2": frozenset({"e_bad2"})})
    pce_s7_k1 = run_compact_pce_ft(W, H, ev_s7, cm_s7, 1, 5, "person", 3, VMAX, k=1)
    pce_s7_k2 = run_compact_pce_ft(W, H, ev_s7, cm_s7, 1, 5, "person", 3, VMAX, k=2)
    results["scenarios"]["S7_assumption_violation_exceeds_budget"] = {
        "actual_independent_faults": 2,
        "at_budget_k1_truth_retained": u_star in pce_s7_k1["outer_units"],
        "at_budget_k2_truth_retained": u_star in pce_s7_k2["outer_units"],
        "note": "Honest boundary: when 2 independent causes fail at budget k=1, u* IS excluded; raising budget to k=2 restores u*.",
    }

    # --- S8: Scaling Benchmark (6x6 grid = 36 units, T=5, >100k trajectories!) ---
    W8, H8, T8 = 6, 6, 5
    ev_s8 = [
        EvidenceRecord("e1", 2, 2, "person", "public", "confirmed", "joint", "R1", (0, 0), 0),
        EvidenceRecord("e2", 4, 4, "person", "public", "confirmed", "joint", "R2", (1, 0), 0),
        EvidenceRecord("e3", 5, 5, "person", "public", "confirmed", "joint", "R3", (1, 1), 0),
    ]
    cm_s8 = CauseModel(frozenset({"C1", "C2", "C3"}), {"C1": frozenset({"e1"}), "C2": frozenset({"e2"}), "C3": frozenset({"e3"})})

    tracemalloc.start()
    t0 = time.perf_counter()
    h8 = enumerate_histories(W8, H8, T8, 1)
    o8 = run_oracle_exact(h8, ev_s8, cm_s8, 10, "person", 5, k=1)
    t_oracle8_ms = (time.perf_counter() - t0) * 1000.0
    _, peak_oracle_kb = tracemalloc.get_traced_memory()
    tracemalloc.stop()

    tracemalloc.start()
    pce8 = run_compact_pce_ft(W8, H8, ev_s8, cm_s8, 1, 10, "person", 5, 1, k=1)
    _, peak_pce_kb = tracemalloc.get_traced_memory()
    tracemalloc.stop()

    tracemalloc.start()
    abs8 = run_abstract_accel_pce_ft(W8, H8, ev_s8, cm_s8, 1, 10, "person", 5, 1, k=1)
    _, peak_abs_kb = tracemalloc.get_traced_memory()
    tracemalloc.stop()

    results["scenarios"]["S8_scaling_6x6_T5"] = {
        "n_units": W8 * H8,
        "n_histories_enumerated_by_oracle": len(h8),
        "oracle_total_ms": round(t_oracle8_ms, 3),
        "oracle_peak_kb": round(peak_oracle_kb / 1024.0, 1),
        "oracle_outer_size": len(o8),
        "compact_pce_gen_ms": pce8["gen_ms"],
        "compact_pce_ver_ms": pce8["ver_ms"],
        "compact_pce_peak_kb": round(peak_pce_kb / 1024.0, 1),
        "compact_pce_outer_size": len(pce8["outer_units"]),
        "compact_pce_certs": pce8["cert_count"],
        "compact_pce_bytes": pce8["total_cert_bytes"],
        "compact_pce_superset_of_oracle": o8.issubset(pce8["outer_units"]),
        "abstract_pce_gen_ms": abs8["gen_ms"],
        "abstract_pce_ver_ms": abs8["ver_ms"],
        "abstract_pce_peak_kb": round(peak_abs_kb / 1024.0, 1),
        "abstract_pce_outer_size": len(abs8["outer_units"]),
        "abstract_pce_boxes_visited": abs8["boxes_visited"],
        "abstract_pce_box_certs": abs8["verified_box_certs"],
        "abstract_pce_bytes": abs8["total_cert_bytes"],
        "abstract_pce_superset_of_oracle": o8.issubset(abs8["outer_units"]),
        "speedup_abstract_vs_oracle": round(t_oracle8_ms / max(abs8["gen_ms"] + abs8["ver_ms"], 1e-6), 1),
    }

    return results


def main() -> None:
    res = run_all_scenarios()
    out_path = Path(__file__).resolve().parent / "poc_results.json"
    out_path.write_text(json.dumps(res, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(json.dumps(res, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
