#!/usr/bin/env python3
"""
Isolated Computational Verification & Empirical Experiments for Footprint Advanced Math Research
(Issue #190 Themes A–G, Lean 4 Formalization Companion).

Deterministic (fixed seed = 20261217). Pure Python standard library only.
Does NOT touch any .NET code, Stage A tests, or real personal data.
"""

from __future__ import annotations

import itertools
import json
import math
import random
import time
from collections import Counter, defaultdict
from pathlib import Path


SEED = 20261217


# ---------------------------------------------------------------------------
# Experiment 1 (Theme E): k-Fault Tolerance Exact Equivalence & Speedup
# ---------------------------------------------------------------------------
def run_exp1_kfault() -> dict:
    rng = random.Random(SEED + 1)

    # Part 1A: Exact equivalence check across 100 random instances
    n_trials = 100
    exact_matches = 0
    for _ in range(n_trials):
        n_hist = 16
        n_units = 6
        n_ev = 10
        k = rng.randint(0, 3)
        q = [rng.randrange(n_units) for _ in range(n_hist)]
        # sat[e][h] in {True, False}
        sat = [[rng.random() < 0.72 for _ in range(n_hist)] for _ in range(n_ev)]

        # Naive subset-union definition: union_{|F| <= k} C*(G \ F)
        naive_units = set()
        for r in range(k + 1):
            for F in itertools.combinations(range(n_ev), r):
                F_set = set(F)
                for h in range(n_hist):
                    if all(sat[e][h] for e in range(n_ev) if e not in F_set):
                        naive_units.add(q[h])

        # Fast O(|G|) violation-counting theorem (ThemeE.kFaultHistories_iff_violation_count_le)
        fast_units = set()
        for h in range(n_hist):
            viol = sum(1 for e in range(n_ev) if not sat[e][h])
            if viol <= k:
                fast_units.add(q[h])

        if naive_units == fast_units:
            exact_matches += 1

    # Part 1B: Wall-clock benchmark for |G| = 18, k = 3, |Omega| = 64
    n_hist_b, n_units_b, n_ev_b, k_b = 64, 16, 18, 3
    q_b = [rng.randrange(n_units_b) for _ in range(n_hist_b)]
    sat_b = [[rng.random() < 0.80 for _ in range(n_hist_b)] for _ in range(n_ev_b)]

    t0 = time.perf_counter()
    naive_b = set()
    subset_count = 0
    for r in range(k_b + 1):
        for F in itertools.combinations(range(n_ev_b), r):
            subset_count += 1
            F_set = set(F)
            for h in range(n_hist_b):
                if all(sat_b[e][h] for e in range(n_ev_b) if e not in F_set):
                    naive_b.add(q_b[h])
    t_naive_ms = (time.perf_counter() - t0) * 1000.0

    t1 = time.perf_counter()
    fast_b = set()
    for h in range(n_hist_b):
        viol = sum(1 for e in range(n_ev_b) if not sat_b[e][h])
        if viol <= k_b:
            fast_b.add(q_b[h])
    t_fast_ms = (time.perf_counter() - t1) * 1000.0

    # Part 1C: Safety vs Candidate Size Trade-off under injected faults (|G|=12, |Omega|=40, |U|=12)
    tradeoff = {}
    for k_budget in [0, 1, 2, 3]:
        truth_retained_by_faults = {}
        avg_outer_size = 0.0
        n_sim = 200
        for f_actual in [0, 1, 2, 3]:
            retained = 0
            sizes = []
            for _ in range(n_sim):
                n_h, n_u, n_e = 40, 12, 12
                h_star = 0
                q_s = [rng.randrange(n_u) for _ in range(n_h)]
                u_star = q_s[h_star]
                sat_s = [[rng.random() < 0.70 for _ in range(n_h)] for _ in range(n_e)]
                # Make h_star satisfy all except exactly f_actual faulty items
                fault_ids = set(rng.sample(range(n_e), f_actual))
                for e in range(n_e):
                    sat_s[e][h_star] = (e not in fault_ids)
                c_k = {
                    q_s[h]
                    for h in range(n_h)
                    if sum(1 for e in range(n_e) if not sat_s[e][h]) <= k_budget
                }
                if u_star in c_k:
                    retained += 1
                sizes.append(len(c_k))
            truth_retained_by_faults[f"actual_faults={f_actual}"] = retained / n_sim
            if f_actual == 1:
                avg_outer_size = sum(sizes) / len(sizes)
        tradeoff[f"k={k_budget}"] = {
            "truth_retention_rate": truth_retained_by_faults,
            "avg_outer_unit_count_at_1_fault": round(avg_outer_size, 3),
        }

    return {
        "equivalence_trials": n_trials,
        "exact_matches": exact_matches,
        "benchmark_G18_k3_Omega64": {
            "subsets_enumerated_naive": subset_count,
            "naive_ms": round(t_naive_ms, 3),
            "fast_ms": round(t_fast_ms, 3),
            "speedup_factor": round(t_naive_ms / max(t_fast_ms, 1e-6), 1),
            "outputs_identical": naive_b == fast_b,
        },
        "safety_vs_size_tradeoff": tradeoff,
    }


# ---------------------------------------------------------------------------
# Experiment 2 (Theme C): Sheaf Local Consistency vs Global Obstruction
# ---------------------------------------------------------------------------
def has_global_2coloring(n: int, edges: list[tuple[int, int]]) -> bool:
    adj = defaultdict(list)
    for u, v in edges:
        adj[u].append(v)
        adj[v].append(u)
    color = {}
    for start in range(n):
        if start in color:
            continue
        color[start] = 0
        stack = [start]
        while stack:
            u = stack.pop()
            for v in adj[u]:
                if v not in color:
                    color[v] = 1 - color[u]
                    stack.append(v)
                elif color[v] == color[u]:
                    return False
    return True


def run_exp2_sheaf_obstruction() -> dict:
    rng = random.Random(SEED + 2)
    # Every edge asserts x_u != x_v over Bool stalks {0, 1}, so EVERY edge is locally consistent
    # (as long as there are no self-loops). Global consistency <=> graph is bipartite (no odd cycle).
    cycle_checks = {}
    for n in [3, 4, 5, 6]:
        edges = [(i, (i + 1) % n) for i in range(n)]
        cycle_checks[f"C_{n}"] = {
            "all_edges_locally_consistent": True,
            "has_global_section": has_global_2coloring(n, edges),
        }

    # Random Erdős–Rényi graphs G(n=12, p)
    er_stats = {}
    for p in [0.10, 0.20, 0.30, 0.40]:
        n_graphs = 300
        n_nodes = 12
        global_obstructions = 0
        for _ in range(n_graphs):
            edges = [
                (i, j)
                for i in range(n_nodes)
                for j in range(i + 1, n_nodes)
                if rng.random() < p
            ]
            # Every non-self-loop edge has a local section (0,1)
            if not has_global_2coloring(n_nodes, edges):
                global_obstructions += 1
        er_stats[f"p={p:.2f}"] = {
            "n_graphs": n_graphs,
            "all_locally_consistent": n_graphs,
            "globally_inconsistent_rate": round(global_obstructions / n_graphs, 4),
        }

    return {
        "cycle_holonomy_checks": cycle_checks,
        "random_graph_local_vs_global": er_stats,
    }


# ---------------------------------------------------------------------------
# Experiment 3 (Theme D): Set-Theoretic Complementarity vs Williams–Beer I_min PID
# ---------------------------------------------------------------------------
def entropy_bits(probs: list[float]) -> float:
    return -sum(p * math.log2(p) for p in probs if p > 0.0)


def mutual_info(joint: dict[tuple, float]) -> float:
    px = defaultdict(float)
    py = defaultdict(float)
    for (x, y), p in joint.items():
        px[x] += p
        py[y] += p
    mi = 0.0
    for (x, y), p in joint.items():
        if p > 0.0:
            mi += p * math.log2(p / (px[x] * py[y]))
    return mi


def williams_beer_pid(joint_u_e1_e2: dict[tuple[int, int, int], float]) -> dict:
    """Exact Williams–Beer (2010) I_min PID for target U and two binary sources E1, E2."""
    p_u = defaultdict(float)
    p_e1 = defaultdict(float)
    p_e2 = defaultdict(float)
    p_u_e1 = defaultdict(float)
    p_u_e2 = defaultdict(float)
    p_u_e12 = defaultdict(float)
    for (u, e1, e2), p in joint_u_e1_e2.items():
        if p <= 0.0:
            continue
        p_u[u] += p
        p_e1[e1] += p
        p_e2[e2] += p
        p_u_e1[(u, e1)] += p
        p_u_e2[(u, e2)] += p
        p_u_e12[(u, (e1, e2))] += p

    # Specific information I_spec(U=u; E_i) = sum_{e} P(e|u) * log2(P(u|e)/P(u))
    def i_spec(u_val: int, p_joint: dict, p_e: dict) -> float:
        total = 0.0
        for e_val, pe in p_e.items():
            pue = p_joint.get((u_val, e_val), 0.0)
            if pue > 0.0:
                p_e_given_u = pue / p_u[u_val]
                p_u_given_e = pue / pe
                total += p_e_given_u * math.log2(p_u_given_e / p_u[u_val])
        return total

    i1 = mutual_info(p_u_e1)
    i2 = mutual_info(p_u_e2)
    i12 = mutual_info(p_u_e12)
    redundancy = sum(
        pu * min(i_spec(u, p_u_e1, p_e1), i_spec(u, p_u_e2, p_e2))
        for u, pu in p_u.items()
    )
    unique1 = i1 - redundancy
    unique2 = i2 - redundancy
    synergy = i12 - i1 - i2 + redundancy
    return {
        "I(U;E1)": round(i1, 6),
        "I(U;E2)": round(i2, 6),
        "I(U;E1,E2)": round(i12, 6),
        "Redundancy": round(redundancy, 6),
        "Unique1": round(unique1, 6),
        "Unique2": round(unique2, 6),
        "Synergy": round(synergy, 6),
    }


def run_exp3_pid_vs_complementarity() -> dict:
    # Case 3A: Footprint 4-history / 2-unit strict complementarity instance (uniform prior)
    # h0 -> u=0 (e1=1, e2=1); h1 -> u=0 (e1=0, e2=0); h2 -> u=1 (e1=1, e2=0); h3 -> u=1 (e1=0, e2=1)
    # Here U = (E1 == E2) ? 0 : 1 — literally an XOR / XNOR relation!
    joint_3a = {
        (0, 1, 1): 0.25,
        (0, 0, 0): 0.25,
        (1, 1, 0): 0.25,
        (1, 0, 1): 0.25,
    }
    pid_3a = williams_beer_pid(joint_3a)

    # Case 3B: Counterexample — PID Synergy > 0 WITHOUT set-theoretic strict complementarity
    # Suppose support of (U, E1, E2) has full support on all 8 cells (every unit remains possible
    # under any single or pair of evidence outcomes, so set-theoretic elimination is ALWAYS 0!),
    # yet the distribution is noisy XOR (p_match = 0.20, p_mismatch = 0.05).
    joint_3b = {}
    for e1 in (0, 1):
        for e2 in (0, 1):
            xor_u = e1 ^ e2
            joint_3b[(xor_u, e1, e2)] = 0.20
            joint_3b[(1 - xor_u, e1, e2)] = 0.05
    pid_3b = williams_beer_pid(joint_3b)

    # Case 3C: Counterexample — Set-theoretic strict complementarity on the observed outcome (e1=1, e2=1)
    # while individual evidences ALREADY carry non-zero mutual information I(U;E1) > 0, I(U;E2) > 0
    # (and even small or varying synergy depending on the unobserved outcomes (e1=0 or e2=0))!
    # h0 -> u=0 (1,1) p=0.40; h1 -> u=0 (0,0) p=0.10; h2 -> u=1 (1,0) p=0.25; h3 -> u=1 (0,1) p=0.25
    # On outcome (1,1): C*(e1=1)={0,1}, C*(e2=1)={0,1}, C*(e1=1,e2=1)={0} (strict complementarity!).
    joint_3c = {
        (0, 1, 1): 0.40,
        (0, 0, 0): 0.10,
        (1, 1, 0): 0.25,
        (1, 0, 1): 0.25,
    }
    pid_3c = williams_beer_pid(joint_3c)

    return {
        "case_3a_footprint_4hist_2unit_uniform": {
            "set_theoretic_strict_complementarity_on_1_1": True,
            "pid": pid_3a,
        },
        "case_3b_noisy_xor_full_support": {
            "set_theoretic_strict_complementarity": False,
            "set_theoretic_elimination_count_for_all_outcomes": 0,
            "pid": pid_3b,
            "conclusion": "PID Synergy > 0 does NOT imply set-theoretic candidate elimination.",
        },
        "case_3c_skewed_4hist_2unit": {
            "set_theoretic_strict_complementarity_on_1_1": True,
            "pid": pid_3c,
            "conclusion": "Strict complementarity on a realized outcome can coexist with I(U;E1)>0 and I(U;E2)>0.",
        },
    }


# ---------------------------------------------------------------------------
# Experiment 4 (Theme D & G): Greedy vs Optimal Weft Selection
# ---------------------------------------------------------------------------
def elim_count(H: list[int], q: list[int], sat: list[list[bool]], subset: tuple[int, ...]) -> int:
    base_units = {q[h] for h in H}
    rem_units = {q[h] for h in H if all(sat[e][h] for e in subset)}
    return len(base_units) - len(rem_units)


def greedy_select(H: list[int], q: list[int], sat: list[list[bool]], n_ev: int, budget: int) -> int:
    chosen: list[int] = []
    for _ in range(budget):
        best_e = None
        best_val = -1
        for e in range(n_ev):
            if e in chosen:
                continue
            val = elim_count(H, q, sat, tuple(chosen + [e]))
            if val > best_val:
                best_val = val
                best_e = e
        if best_e is not None:
            chosen.append(best_e)
    return elim_count(H, q, sat, tuple(chosen))


def optimal_select(H: list[int], q: list[int], sat: list[list[bool]], n_ev: int, budget: int) -> int:
    best = 0
    for comb in itertools.combinations(range(n_ev), budget):
        val = elim_count(H, q, sat, comb)
        if val > best:
            best = val
    return best


def run_exp4_greedy_vs_optimal() -> dict:
    rng = random.Random(SEED + 4)

    # Case 4A: Injective q (f(h) = h) -> submodular, guaranteed >= (1 - 1/e)
    n_trials = 200
    min_ratio_inj = 1.0
    ratios_inj = []
    for _ in range(n_trials):
        n_h = 12
        n_ev = 8
        budget = 3
        H = list(range(n_h))
        q = list(range(n_h))  # injective!
        sat = [[rng.random() < 0.70 for _ in range(n_h)] for _ in range(n_ev)]
        g_val = greedy_select(H, q, sat, n_ev, budget)
        o_val = optimal_select(H, q, sat, n_ev, budget)
        if o_val > 0:
            r = g_val / o_val
            ratios_inj.append(r)
            if r < min_ratio_inj:
                min_ratio_inj = r

    # Case 4B: Many-to-one q (adversarial complementarity family, fiber size = 2)
    # 2k non-true histories mapped to k units (2 histories per unit), plus 1 true history h=0 -> u=0.
    # Two complementary wefts e0, e1 eliminate ALL k non-true units together, while 6 distractor wefts
    # eliminate 0 units individually and together.
    k_units = 5
    n_h_m2o = 1 + 2 * k_units
    H_m = list(range(n_h_m2o))
    q_m = [0] + [1 + (i // 2) for i in range(2 * k_units)]
    # 6 distractor wefts (0..5) that satisfy all histories, plus complementary pair (6, 7)
    n_ev_m = 8
    sat_m = [[True for _ in range(n_h_m2o)] for _ in range(n_ev_m)]
    # e6 kills odd-indexed non-true histories; e7 kills even-indexed non-true histories
    for i in range(2 * k_units):
        h = 1 + i
        if i % 2 == 0:
            sat_m[6][h] = False
        else:
            sat_m[7][h] = False

    # Note: because every single weft has elim_count == 0, deterministic tie-breaking picks e0, e1 (distractors)!
    g_m2o = greedy_select(H_m, q_m, sat_m, n_ev_m, budget=2)
    o_m2o = optimal_select(H_m, q_m, sat_m, n_ev_m, budget=2)

    return {
        "case_4a_injective_submodular": {
            "n_trials": n_trials,
            "min_greedy_to_opt_ratio": round(min_ratio_inj, 4),
            "mean_greedy_to_opt_ratio": round(sum(ratios_inj) / len(ratios_inj), 4),
            "theoretical_lower_bound_1_minus_1_over_e": round(1.0 - 1.0 / math.e, 4),
            "all_above_theoretical_bound": min_ratio_inj >= (1.0 - 1.0 / math.e) - 1e-9,
        },
        "case_4b_many_to_one_adversarial": {
            "n_histories": n_h_m2o,
            "n_units": 1 + k_units,
            "budget": 2,
            "greedy_eliminated_units": g_m2o,
            "optimal_eliminated_units": o_m2o,
            "greedy_to_opt_ratio": round(g_m2o / o_m2o, 4),
            "conclusion": "Under fiber multiplicity >= 2, myopic 1-step greedy ratio collapses to 0.0.",
        },
    }


def main() -> None:
    results = {
        "seed": SEED,
        "exp1_kfault_tolerance": run_exp1_kfault(),
        "exp2_sheaf_local_vs_global": run_exp2_sheaf_obstruction(),
        "exp3_pid_vs_complementarity": run_exp3_pid_vs_complementarity(),
        "exp4_greedy_vs_optimal": run_exp4_greedy_vs_optimal(),
    }
    out_path = Path(__file__).resolve().parent / "results.json"
    out_path.write_text(json.dumps(results, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(json.dumps(results, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
