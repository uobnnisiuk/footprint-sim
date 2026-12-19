#!/usr/bin/env python3
"""
Footprint Phase 4: Additional Experiments for Independent Verification (2026-12-18)
==================================================================================
Added during the independent verification of Phase 4 (owner-directed stage 2).
These suites are SEPARATE from the original 6 experiment suites in
`run_phase4_experiments.py` and do not modify their results. Both suites
share the propagation implementation in `run_phase4_experiments.py`; its
dominance relation was revised on 2026-12-18 (hop-aware Pareto retention,
see test_propagation_dominance.py), and Exp 1-9 were all re-measured after
that revision:

  Exp 7: Common-cause fault cases beyond the original minimal configuration
         (clock-synchronization faults across many wefts, multiple paths from
         one faulty origin observation, relay/device-shared evidence,
         overlapping causes, missing cause tags, budget-exceeding faults,
         and the insufficient-cause-disjoint-paths retention case).
         Each case is labelled with whether it stays INSIDE the guarantee
         conditions (faults registered in the cause model, complete tags,
         number of active causes <= k) or deliberately BREAKS them.
  Exp 8: Density / phase-transition sensitivity analysis with additional
         seeds and dispersion statistics (mean, sample std, min, max,
         median, quartiles), plus independent variation of observation
         density, time slack, and space diameter.
  Exp 9: Fair clustered-adoption comparison. Unlike the original Exp 4,
         ALL adoption modes share the SAME underlying world per seed
         (same trajectories, same potential encounter structure, same
         public observations); only the adopter selection differs.
         Results are reported for 4 strata with explicit denominators:
         all population / adopters only / non-adopters only /
         directly-unobserved only.

Output: `poc_phase4_additional_deterministic.json` (byte-for-byte
deterministic; timings are printed to stdout only and never stored).

Zero external dependencies (Python 3 standard library only).
"""

from __future__ import annotations

import json
import random
import statistics
import sys
import time
from pathlib import Path
from typing import Dict, List, Sequence, Set, Tuple

sys.path.insert(0, str(Path(__file__).parent))

from run_phase4_experiments import (  # noqa: E402
    EncounterWeft,
    PublicObs,
    SEEDS,
    compute_giant_component_fraction,
    evaluate_candidates_from_balls,
    instantiate_sound_network,
    manhattan,
    propagate_multipath_balls,
)

EXTRA_SEEDS = [20261223, 20261224, 20261225, 20261226, 20261227]


def r4(x: float) -> float:
    return round(x, 4)


def stats_block(vals: Sequence[float]) -> Dict[str, object]:
    """Dispersion statistics for a per-seed value list."""
    vals = list(vals)
    out: Dict[str, object] = {
        "n_seeds": len(vals),
        "per_seed": [r4(v) for v in vals],
        "mean": r4(statistics.mean(vals)),
        "std_sample": r4(statistics.stdev(vals)) if len(vals) > 1 else 0.0,
        "min": r4(min(vals)),
        "max": r4(max(vals)),
        "median": r4(statistics.median(vals)),
    }
    if len(vals) >= 4:
        q = statistics.quantiles(vals, n=4, method="inclusive")
        out["q1"] = r4(q[0])
        out["q3"] = r4(q[2])
    return out


# ============================================================================
# Exp 7 helpers: falsification and mode evaluation
# ============================================================================

def falsify_wefts(
    wefts: Sequence[EncounterWeft],
    traj: Sequence[Sequence[Tuple[int, int]]],
    selector,
    cause_name: str,
) -> Tuple[List[EncounterWeft], int]:
    """Make selected wefts FALSE in the true world and ADD a shared cause
    tag. A weft is falsified by shrinking `eps_dist` to (true minimum
    distance over its window) - 1, so its stated bound holds at NO time in
    its window. The shared cause is UNIONED with the weft's existing tags
    (never replacing them), so applying two falsifications in sequence
    (case (d)) keeps BOTH shared causes on wefts hit by both faults.
    Wefts whose true minimum distance is 0 cannot be falsified this way
    and are left unchanged (and uncounted)."""
    out: List[EncounterWeft] = []
    cnt = 0
    for w in wefts:
        if selector(w):
            dmin = min(
                manhattan(traj[w.u][t], traj[w.v][t])
                for t in range(w.t_lo, w.t_hi + 1)
            )
            if dmin >= 1:
                out.append(
                    EncounterWeft(
                        w.eid, w.u, w.v, w.t_lo, w.t_hi, dmin - 1,
                        w.receipt_time, w.entity_kind, w.visibility,
                        w.status, w.causes | {cause_name},
                    )
                )
                cnt += 1
                continue
        out.append(w)
    return out, cnt


def retag_wefts_unique_causes(
    wefts: Sequence[EncounterWeft],
    traj: Sequence[Sequence[Tuple[int, int]]],
    selector,
) -> Tuple[List[EncounterWeft], int]:
    """Same falsification as `falsify_wefts`, but each falsified weft ADDS
    its OWN unique cause tag and the shared cause is never added: the cause
    model then UNDER-COUNTS the true dependency (the shared fault is
    modelled as many independent causes)."""
    out: List[EncounterWeft] = []
    cnt = 0
    for w in wefts:
        if selector(w):
            dmin = min(
                manhattan(traj[w.u][t], traj[w.v][t])
                for t in range(w.t_lo, w.t_hi + 1)
            )
            if dmin >= 1:
                out.append(
                    EncounterWeft(
                        w.eid, w.u, w.v, w.t_lo, w.t_hi, dmin - 1,
                        w.receipt_time, w.entity_kind, w.visibility,
                        w.status, w.causes | {f"c_split_{w.eid}"},
                    )
                )
                cnt += 1
                continue
        out.append(w)
    return out, cnt


def inject_faulty_obs(
    obs_list: Sequence[PublicObs],
    traj: Sequence[Sequence[Tuple[int, int]]],
    nodes: Sequence[int],
    cause_name: str,
    t_query: int,
    side: int,
    tag_prefix: str,
) -> List[PublicObs]:
    """Append faulty public observations (opposite-corner, radius 0) on the
    given nodes, all sharing `cause_name`."""
    out = list(obs_list)
    for i, fn in enumerate(nodes):
        tx, ty = traj[fn][t_query]
        bad = (0 if tx >= side // 2 else side - 1,
               0 if ty >= side // 2 else side - 1)
        out.append(
            PublicObs(
                oid=f"{tag_prefix}_{i}", ent=fn, t_lo=t_query, t_hi=t_query,
                center=bad, radius=0, receipt_time=t_query,
                entity_kind="person", visibility="public", status="confirmed",
                causes=frozenset([cause_name]),
            )
        )
    return out


MODES_K = [
    ("multipath_k0", 0),
    ("edge_disjoint_k1", 1),
    ("cause_disjoint_ft", 1),
    ("cause_disjoint_ft", 2),
]


def eval_modes(
    side: int,
    balls_by_ent: Dict[int, list],
    traj: Sequence[Sequence[Tuple[int, int]]],
    t_query: int,
    n: int,
) -> Dict[str, Dict[str, float]]:
    total_pts = side * side
    acc = {f"{m}@k{k}": {"fe": 0, "red": 0.0, "cnt": 0} for m, k in MODES_K}
    for i in range(n):
        balls = balls_by_ent[i]
        for m, k in MODES_K:
            key = f"{m}@k{k}"
            c_set = evaluate_candidates_from_balls(side, balls, m, fault_k=k)
            if traj[i][t_query] not in c_set:
                acc[key]["fe"] += 1
            acc[key]["red"] += 1.0 - len(c_set) / total_pts
            acc[key]["cnt"] += 1
    return {
        key: {
            "false_exclusion_count": v["fe"],
            "false_exclusion_rate": r4(v["fe"] / v["cnt"]),
            "mean_reduction_rate": r4(v["red"] / v["cnt"]),
            "denominator_subjects_x_seeds": v["cnt"],
        }
        for key, v in acc.items()
    }


def highest_degree_node(wefts: Sequence[EncounterWeft], n: int) -> int:
    deg = [0] * n
    for w in wefts:
        deg[w.u] += 1
        deg[w.v] += 1
    return max(range(n), key=lambda i: deg[i])


# ============================================================================
# Exp 7: Common-cause fault cases (separate from the original Exp 6)
# ============================================================================

def exp7_common_cause_cases() -> Dict[str, object]:
    n = 36
    side = 10
    t_query = 2
    cutoff = 5

    def base_world(seed: int, degree: float):
        rng = random.Random(seed * 67 + int(degree * 10) * 11)
        target_edges = int(round(n * degree / 2.0))
        return instantiate_sound_network(
            rng, "random_er", n, side, target_edges, obs_frac=0.25,
            t_steps=5, t_query=t_query, eps_dist=1, time_slack=0,
        )

    def run_case(degree: float, transform, modes_note: str) -> Dict[str, object]:
        per_mode_runs: List[Dict[str, Dict[str, float]]] = []
        n_faulty_runs: List[float] = []
        for seed in SEEDS:
            traj, vmax, wefts, obs_list = base_world(seed, degree)
            wefts2, obs2, n_faulty = transform(traj, wefts, obs_list, seed)
            n_faulty_runs.append(float(n_faulty))
            balls = propagate_multipath_balls(
                n, side, vmax, wefts2, obs2, t_query, cutoff,
                max_hops=4, max_balls_per_node=10,
            )
            per_mode_runs.append(eval_modes(side, balls, traj, t_query, n))
        # Aggregate counts across seeds (rates recomputed from totals).
        agg: Dict[str, Dict[str, object]] = {}
        for key in per_mode_runs[0]:
            fe = sum(r[key]["false_exclusion_count"] for r in per_mode_runs)
            cnt = sum(r[key]["denominator_subjects_x_seeds"] for r in per_mode_runs)
            red = sum(
                r[key]["mean_reduction_rate"] * r[key]["denominator_subjects_x_seeds"]
                for r in per_mode_runs
            ) / cnt
            agg[key] = {
                "false_exclusion_count": fe,
                "false_exclusion_rate": r4(fe / cnt),
                "mean_reduction_rate": r4(red),
                "denominator_subjects_x_seeds": cnt,
            }
        return {
            "modes": agg,
            "mean_faulty_items": r4(sum(n_faulty_runs) / len(n_faulty_runs)),
            "note": modes_note,
        }

    cases: Dict[str, object] = {}

    # (a) Clock-synchronization fault shared by ALL wefts in the later time
    # window (t_lo >= 2). One registered cause, complete tags, k=1 covers it.
    def t_clock(traj, wefts, obs_list, seed):
        w2, c = falsify_wefts(wefts, traj, lambda w: w.t_lo >= 2, "fault_clock_sync")
        return w2, obs_list, c

    cases["case_a_clock_sync_shared_across_wefts"] = {
        "within_guarantee_for_k1": True,
        "description": "All encounter wefts in the later time window are falsified by one shared clock-synchronization cause (registered, completely tagged).",
        **run_case(4.0, t_clock, "1 active cause <= k=1; tags complete."),
    }

    # (b) Many propagation paths originate from ONE faulty public observation.
    def t_origin(traj, wefts, obs_list, seed):
        hub = highest_degree_node(wefts, n)
        o2 = inject_faulty_obs(obs_list, traj, [hub], "fault_origin_obs",
                                t_query, side, "fault_origin")
        return wefts, o2, 1

    cases["case_b_single_faulty_origin_observation"] = {
        "within_guarantee_for_k1": True,
        "description": "A single faulty public observation on the highest-degree node; many paths share this one origin (and its single cause).",
        **run_case(4.0, t_origin, "1 faulty observation, 1 cause <= k=1."),
    }

    # (c) Many wefts depend on one relay node (shared infrastructure cause).
    def t_relay(traj, wefts, obs_list, seed):
        relay = highest_degree_node(wefts, n)
        w2, c = falsify_wefts(
            wefts, traj, lambda w: w.u == relay or w.v == relay, "fault_relay"
        )
        return w2, obs_list, c

    cases["case_c_shared_relay_device"] = {
        "within_guarantee_for_k1": True,
        "description": "All wefts incident to one relay node are falsified by the relay's single shared cause (registered, completely tagged).",
        **run_case(4.0, t_relay, "1 active cause <= k=1; tags complete."),
    }

    # (d) TWO independent common causes active at once (clock sync + relay).
    # k=1 is exceeded (out of guarantee for k=1); k=2 covers both causes.
    def t_two(traj, wefts, obs_list, seed):
        relay = highest_degree_node(wefts, n)
        w2, c1 = falsify_wefts(wefts, traj, lambda w: w.t_lo >= 2, "fault_clock_sync")
        w3, c2 = falsify_wefts(w2, traj, lambda w: w.u == relay or w.v == relay, "fault_relay")
        return w3, obs_list, c1 + c2

    cases["case_d_two_overlapping_causes"] = {
        "within_guarantee_for_k1": False,
        "within_guarantee_for_k2": True,
        "description": "Clock-sync fault and relay fault active simultaneously (2 independent causes). Exceeds budget k=1; covered by k=2.",
        **run_case(4.0, t_two, "2 active causes: k=1 exceeded, k=2 sufficient."),
    }

    # (e) Missing cause tags: the clock-sync fault of case (a) is modelled
    # with a UNIQUE cause per weft (dependency under-estimation).
    def t_split(traj, wefts, obs_list, seed):
        w2, c = retag_wefts_unique_causes(wefts, traj, lambda w: w.t_lo >= 2)
        return w2, obs_list, c

    cases["case_e_missing_shared_cause_tags"] = {
        "within_guarantee_for_k1": False,
        "description": "Same physical fault as case (a), but the shared cause is NOT modelled: every falsified weft carries a unique cause tag (cause-model under-estimation). Guarantee void by construction.",
        **run_case(4.0, t_split, "Model violation: shared cause split into unique tags."),
    }

    # (f) Budget exceeded on the observation side: 2 independent causes,
    # each corrupting 2 public observations (4 faulty observations total).
    def t_budget(traj, wefts, obs_list, seed):
        rng = random.Random(seed * 71 + 5)
        nodes = rng.sample(range(n), 4)
        o2 = inject_faulty_obs(obs_list, traj, nodes[:2], "fault_group_1",
                               t_query, side, "fault_g1")
        o3 = inject_faulty_obs(o2, traj, nodes[2:], "fault_group_2",
                                t_query, side, "fault_g2")
        return wefts, o3, 4

    cases["case_f_budget_exceeded_two_cause_groups"] = {
        "within_guarantee_for_k1": False,
        "within_guarantee_for_k2": True,
        "description": "Four faulty observations in two independent cause groups (2 active causes). Exceeds budget k=1; covered by k=2.",
        **run_case(4.0, t_budget, "2 active causes: k=1 exceeded, k=2 sufficient."),
    }

    # (g) Sparse network: too few cause-disjoint paths exist, so the FT mode
    # must RETAIN candidates (safety by retention, reduction collapses).
    def t_sparse(traj, wefts, obs_list, seed):
        hub = highest_degree_node(wefts, n)
        o2 = inject_faulty_obs(obs_list, traj, [hub], "fault_origin_obs",
                                t_query, side, "fault_origin")
        return wefts, o2, 1

    cases["case_g_sparse_insufficient_disjoint_paths"] = {
        "within_guarantee_for_k1": True,
        "description": "Sparse network (avg degree 1.0) with one faulty origin observation: cause-disjoint refutation pairs rarely exist, so the FT mode retains almost everything.",
        **run_case(1.0, t_sparse, "1 cause <= k=1; safety by retention."),
    }

    return {
        "config": {
            "n": n, "side": side, "topology": "random_er",
            "obs_frac": 0.25, "seeds": SEEDS, "t_query": t_query,
            "modes": [f"{m}@k{k}" for m, k in MODES_K],
        },
        "cases": cases,
    }


# ============================================================================
# Exp 8: Density sensitivity analysis (separate from the original Exp 3)
# ============================================================================

def _exp8_cell(
    n: int, side: int, degree: float, obs_frac: float,
    t_slack: int, eps: int, seeds: Sequence[int],
) -> Dict[str, object]:
    total_pts = side * side
    t_query = 2
    cutoff = 8
    target_edges = int(round(n * degree / 2.0))
    red_vals: List[float] = []
    gc_vals: List[float] = []
    fe_tot = 0
    for s_idx, seed in enumerate(seeds):
        rng = random.Random(seed * 17 + n * 13 + int(degree * 10) * 7 + s_idx * 104729)
        traj, vmax, wefts, obs_list = instantiate_sound_network(
            rng, "random_er", n, side, target_edges, obs_frac,
            t_steps=6, t_query=t_query, eps_dist=eps, time_slack=t_slack,
        )
        gc_vals.append(compute_giant_component_fraction(n, wefts))
        balls = propagate_multipath_balls(
            n, side, vmax, wefts, obs_list, t_query, cutoff, max_hops=4
        )
        red_s = 0.0
        for i in range(n):
            c_mp = evaluate_candidates_from_balls(side, balls[i], "multipath_k0")
            if traj[i][t_query] not in c_mp:
                fe_tot += 1
            red_s += 1.0 - len(c_mp) / total_pts
        red_vals.append(red_s / n)
    return {
        "mean_reduction": stats_block(red_vals),
        "giant_component_mean": r4(sum(gc_vals) / len(gc_vals)),
        "false_exclusions": fe_tot,
    }


def exp8_density_sensitivity() -> Dict[str, object]:
    seeds10 = SEEDS + EXTRA_SEEDS
    degrees = [0.5, 1.0, 1.5, 2.0, 3.0]

    main: Dict[str, object] = {}
    for n in (30, 60, 120):
        main[str(n)] = {
            str(d): _exp8_cell(n, 12, d, 0.10, 0, 1, seeds10) for d in degrees
        }

    vary_obs = {
        f"obs_frac={of}": {
            str(d): _exp8_cell(120, 12, d, of, 0, 1, SEEDS) for d in (1.0, 2.0)
        }
        for of in (0.05, 0.20)
    }
    vary_slack = {
        f"slack={s},eps={e}": {
            str(d): _exp8_cell(120, 12, d, 0.10, s, e, SEEDS) for d in (1.0, 2.0)
        }
        for (s, e) in ((1, 1), (2, 2), (3, 4))
    }
    vary_side = {
        f"side={sd}": {
            str(d): _exp8_cell(120, sd, d, 0.10, 0, 1, SEEDS) for d in (1.0, 2.0)
        }
        for sd in (8, 16)
    }

    return {
        "config": {
            "topology": "random_er", "side_default": 12, "obs_frac_default": 0.10,
            "tight_slack": {"time_slack": 0, "eps_dist": 1},
            "main_seeds": seeds10, "variation_seeds": SEEDS,
            "degrees": degrees,
            "note": "Main grid uses 10 seeds (original Exp 3 used 3 seeds, means only). Seed values differ from Exp 3 (extra index offset), so absolute values are not expected to be identical; the shape is what is being tested.",
        },
        "main_tight": main,
        "vary_obs_frac_n120": vary_obs,
        "vary_slack_n120": vary_slack,
        "vary_side_n120": vary_side,
    }


# ============================================================================
# Exp 9: Fair clustered-adoption comparison (separate from the original Exp 4)
# ============================================================================

def _bfs_dist_to_obs(n: int, wefts: Sequence[EncounterWeft], obs_ents: Set[int]) -> List[int]:
    adj: List[List[int]] = [[] for _ in range(n)]
    for w in wefts:
        adj[w.u].append(w.v)
        adj[w.v].append(w.u)
    dist = [-1] * n
    q: List[int] = []
    for e in obs_ents:
        dist[e] = 0
        q.append(e)
    head = 0
    while head < len(q):
        cur = q[head]
        head += 1
        for nxt in adj[cur]:
            if dist[nxt] < 0:
                dist[nxt] = dist[cur] + 1
                q.append(nxt)
    return dist


def _select_adopters(
    mode: str, n: int, n_adopt: int, rng: random.Random,
    obs_ents: Set[int], all_wefts: Sequence[EncounterWeft],
) -> Set[int]:
    communities = [[i for i in range(n) if i % 4 == c] for c in range(4)]
    if mode == "uniform":
        return set(rng.sample(range(n), n_adopt))
    if mode == "clustered_aligned":
        ordered = [i for c in range(4) for i in communities[c]]
        return set(ordered[:n_adopt])
    if mode == "clustered_partial":
        # 60% concentrated in community 0, remaining 40% spread uniformly
        # over the other communities (partial alignment).
        k_in = int(round(0.6 * n_adopt))
        inside = communities[0][:k_in]
        rest_pool = [i for i in range(n) if i not in set(communities[0])]
        rest = rng.sample(rest_pool, n_adopt - len(inside))
        return set(inside) | set(rest)
    if mode == "clustered_misaligned":
        # Tight cluster in INDEX blocks, which are uncorrelated with the
        # i%4 contact communities: a spatially/socially arbitrary cluster.
        block = max(1, n // 4)
        ordered = [i for b in range(4) for i in range(b * block, min(n, (b + 1) * block))]
        return set(ordered[:n_adopt])
    if mode == "low_obs_concentration":
        # Adopters concentrated in the population FARTHEST (in contact-graph
        # hops) from any public observation.
        dist = _bfs_dist_to_obs(n, all_wefts, obs_ents)
        ordered = sorted(range(n), key=lambda i: (-(dist[i] if dist[i] >= 0 else 999), i))
        return set(ordered[:n_adopt])
    if mode == "dispersed_multicommunity":
        adopters: Set[int] = set()
        quota = n_adopt // 4
        for c in range(4):
            adopters |= set(rng.sample(communities[c], min(quota, len(communities[c]))))
        if len(adopters) < n_adopt:
            rest_pool = [i for i in range(n) if i not in adopters]
            adopters |= set(rng.sample(rest_pool, n_adopt - len(adopters)))
        return adopters
    raise ValueError(mode)


def exp9_cluster_adoption_fair() -> Dict[str, object]:
    n = 60
    side = 10
    total_pts = side * side
    t_query = 2
    cutoff = 5
    rates = [0.1, 0.2, 0.3, 0.5]
    modes = [
        "uniform",
        "clustered_aligned",
        "clustered_partial",
        "clustered_misaligned",
        "low_obs_concentration",
        "dispersed_multicommunity",
    ]

    results: Dict[str, object] = {}
    for p in rates:
        n_adopt = int(round(n * p))
        per_mode: Dict[str, object] = {}
        for mode in modes:
            strata_vals = {"all": [], "adopters": [], "non_adopters": [], "unobserved": []}
            active_counts: List[float] = []
            fe_tot = 0
            denom = {"all": n, "adopters": n_adopt,
                     "non_adopters": n - n_adopt, "unobserved": 0}
            for seed in SEEDS:
                # ONE underlying world per seed, shared by ALL modes:
                # same trajectories, same potential encounters, same obs.
                rng_world = random.Random(seed * 41 + int(p * 100) * 19)
                traj, vmax, all_wefts, obs_list = instantiate_sound_network(
                    rng_world, "community_clustered", n, side,
                    target_edges=120, obs_frac=0.15,
                    t_steps=5, t_query=t_query, eps_dist=1, time_slack=0,
                )
                obs_ents = {o.ent for o in obs_list}
                rng_mode = random.Random(seed * 97 + int(p * 100) * 13 + modes.index(mode) * 7)
                adopters = _select_adopters(mode, n, n_adopt, rng_mode, obs_ents, all_wefts)
                active_wefts = [w for w in all_wefts if w.u in adopters and w.v in adopters]
                active_counts.append(float(len(active_wefts)))
                balls = propagate_multipath_balls(
                    n, side, vmax, active_wefts, obs_list, t_query, cutoff
                )
                sums = {"all": 0.0, "adopters": 0.0, "non_adopters": 0.0, "unobserved": 0.0}
                cnts = {"all": 0, "adopters": 0, "non_adopters": 0, "unobserved": 0}
                for i in range(n):
                    c_mp = evaluate_candidates_from_balls(side, balls[i], "multipath_k0")
                    if traj[i][t_query] not in c_mp:
                        fe_tot += 1
                    red = 1.0 - len(c_mp) / total_pts
                    sums["all"] += red
                    cnts["all"] += 1
                    if i in adopters:
                        sums["adopters"] += red
                        cnts["adopters"] += 1
                    else:
                        sums["non_adopters"] += red
                        cnts["non_adopters"] += 1
                    if i not in obs_ents:
                        sums["unobserved"] += red
                        cnts["unobserved"] += 1
                for sname in strata_vals:
                    strata_vals[sname].append(
                        sums[sname] / cnts[sname] if cnts[sname] else 0.0
                    )
                denom["unobserved"] = cnts["unobserved"]
            per_mode[mode] = {
                "active_wefts_mean": r4(sum(active_counts) / len(active_counts)),
                "false_exclusions": fe_tot,
                "strata": {
                    sname: {
                        "mean_reduction": r4(sum(v) / len(v)),
                        "per_seed": [r4(x) for x in v],
                        "denominator_subjects_per_seed": denom[sname],
                    }
                    for sname, v in strata_vals.items()
                },
            }
        results[str(p)] = per_mode

    return {
        "config": {
            "n": n, "side": side, "topology": "community_clustered",
            "target_edges": 120, "obs_frac": 0.15, "seeds": SEEDS,
            "rates": rates, "modes": modes,
            "fairness_note": "Per seed, all modes share the SAME generated world (identical seed for world generation); only adopter selection differs. This removes the original Exp 4 confound where uniform and clustered modes used different underlying worlds.",
            "strata_definitions": {
                "all": "all n subjects",
                "adopters": "the n_adopt adopter subjects only",
                "non_adopters": "the n - n_adopt non-adopter subjects only",
                "unobserved": "subjects with no direct public observation on themselves",
            },
        },
        "results": results,
    }


# ============================================================================
# Main
# ============================================================================

def main() -> None:
    t0 = time.perf_counter()
    e7 = exp7_common_cause_cases()
    print(f"Exp 7 done ({time.perf_counter() - t0:.1f}s)")
    e8 = exp8_density_sensitivity()
    print(f"Exp 8 done ({time.perf_counter() - t0:.1f}s)")
    e9 = exp9_cluster_adoption_fair()
    print(f"Exp 9 done ({time.perf_counter() - t0:.1f}s)")

    payload = {
        "meta": {
            "suite": "phase4_additional_experiments_independent_verification",
            "date": "2026-12-18",
            "base_suite": "run_phase4_experiments.py (Exp 1-6)",
            "deterministic": True,
        },
        "exp7_common_cause_additional_cases": e7,
        "exp8_density_sensitivity": e8,
        "exp9_cluster_adoption_fair_comparison": e9,
    }
    out = Path(__file__).parent / "poc_phase4_additional_deterministic.json"
    out.write_text(
        json.dumps(payload, indent=2, ensure_ascii=False, sort_keys=True) + "\n",
        encoding="utf-8",
    )
    print(f"Wrote {out} ({time.perf_counter() - t0:.1f}s total)")


if __name__ == "__main__":
    main()
