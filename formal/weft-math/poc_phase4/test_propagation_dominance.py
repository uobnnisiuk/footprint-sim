#!/usr/bin/env python3
"""
Regression tests for the propagation dominance in `propagate_multipath_balls`
(PR #195, GitHub Codex auto-review P2, fixed 2026-12-18).

Background: the original dominance kept, per (entity, time window), only the
minimum accumulated radius. A low-radius / many-hop arrival therefore pruned a
higher-radius / fewer-hop arrival at the same entity and window, even when
only the pruned arrival had enough remaining hop budget to reach downstream
entities. The fix retains a Pareto frontier: states are pruned only by a
state with radius <=, hops <=, AND evidence set subset (the subset clause
protects states whose unused-weft set is larger), and output balls are
retained per (observation, entity) as a Pareto frontier under
(radius <=, hops <=, causes subset).

Tests:
  1. The reviewer's minimal counterexample: with max_hops=3, entity 4 must
     receive the ball of the valid 3-hop route 0-2-3-4.
  2. Evidence-reuse / cause-alternative case: a state that already consumed
     the only onward weft must not prune a slightly worse state that has not
     consumed it; the latter's cause-distinct ball must survive.
  3. Randomized comparison against a brute-force reference that enumerates
     ALL weft-simple paths (no weft reuse; entities may be revisited) and
     computes the exact Pareto frontier
     of balls per (observation, entity): the propagation output must match
     the reference frontier (compared as (center, radius, hops, causes)
     classes) and yield identical candidate sets for the order-insensitive
     evaluation modes.

Run: python3 test_propagation_dominance.py   (exit code 0 = all pass)
Standard library only.
"""

from __future__ import annotations

import random
import sys
from pathlib import Path
from typing import Dict, FrozenSet, List, Sequence, Set, Tuple

sys.path.insert(0, str(Path(__file__).resolve().parent))

from run_phase4_experiments import (  # noqa: E402
    EncounterWeft,
    PropagatedBall,
    PublicObs,
    ball_on_grid,
    evaluate_candidates_from_balls,
    grid_points,
    max_window_gap,
    propagate_multipath_balls,
)

BIG_CAP = 10 ** 6


def W(eid, u, v, eps, causes, t_lo=0, t_hi=0):
    return EncounterWeft(
        eid=eid, u=u, v=v, t_lo=t_lo, t_hi=t_hi, eps_dist=eps,
        receipt_time=0, entity_kind="person", visibility="public",
        status="confirmed", causes=frozenset(causes),
    )


def O(oid, ent, radius, causes, center=(0, 0), t_lo=0, t_hi=0):
    return PublicObs(
        oid=oid, ent=ent, t_lo=t_lo, t_hi=t_hi, center=center, radius=radius,
        receipt_time=0, entity_kind="person", visibility="public",
        status="confirmed", causes=frozenset(causes),
    )


# ---------------------------------------------------------------------------
# Test 1: the reviewer's minimal counterexample (PR #195 discussion)
# ---------------------------------------------------------------------------

def test_codex_minimal() -> None:
    n, side = 5, 5
    vmax = [0] * n
    wefts = [
        W("w01", 0, 1, 0, ["c_w01"]),
        W("w12", 1, 2, 0, ["c_w12"]),
        W("w23", 2, 3, 0, ["c_w23"]),
        W("w34", 3, 4, 0, ["c_w34"]),
        W("w02", 0, 2, 1, ["c_w02"]),
    ]
    obs = [O("o0", 0, 0, ["c_o0"])]
    balls = propagate_multipath_balls(
        n, side, vmax, wefts, obs, t_query=0, cutoff=5,
        max_hops=3, max_balls_per_node=BIG_CAP,
    )
    assert balls[4], "entity 4 received no ball (P2 regression)"
    got = {(b.radius, b.hops, b.evidence_ids) for b in balls[4]}
    expect = (1, 3, frozenset({"o0", "w02", "w23", "w34"}))
    assert expect in got, f"expected ball {expect} at entity 4, got {got}"
    # The radius-only frontier at entity 2 must keep BOTH arrivals.
    at2 = {(b.radius, b.hops) for b in balls[2]}
    assert (0, 2) in at2 and (1, 1) in at2, f"entity 2 arrivals lost: {at2}"
    # Candidate set at entity 4 is the radius-1 ball around the obs center.
    cand = evaluate_candidates_from_balls(side, balls[4], "multipath_k0")
    assert cand == ball_on_grid(side, (0, 0), 1), f"entity 4 candidates: {cand}"
    print("test 1 (Codex minimal counterexample): PASS")


# ---------------------------------------------------------------------------
# Test 2: evidence-reuse / cause-distinct alternative must survive
# ---------------------------------------------------------------------------

def test_evidence_reuse_alternative() -> None:
    # Arrival A at entity 2 (radius 0, 2 hops) has already consumed w23, the
    # only onward weft to entity 3 within budget. Arrival B at entity 2
    # (radius 1, 2 hops) has not consumed w23. Radius/hops Pareto dominance
    # alone would prune B and lose its cause-distinct ball at entity 3;
    # evidence-subset dominance must keep B.
    n, side = 4, 5
    vmax = [0] * n
    wefts = [
        W("w03", 0, 3, 0, ["c_w03"]),
        W("w23", 2, 3, 0, ["c_w23"]),
        W("w01", 0, 1, 0, ["c_w01"]),
        W("w12", 1, 2, 1, ["c_w12"]),
    ]
    obs = [O("o0", 0, 0, ["c_o0"])]
    balls = propagate_multipath_balls(
        n, side, vmax, wefts, obs, t_query=0, cutoff=5,
        max_hops=3, max_balls_per_node=BIG_CAP,
    )
    ev_at_3 = {b.evidence_ids for b in balls[3]}
    want = frozenset({"o0", "w01", "w12", "w23"})
    assert want in ev_at_3, (
        f"cause-distinct alternative ball lost at entity 3: {ev_at_3}"
    )
    b = next(b for b in balls[3] if b.evidence_ids == want)
    assert (b.radius, b.hops) == (1, 3), f"unexpected ball {(b.radius, b.hops)}"
    assert b.causes == frozenset({"c_o0", "c_w01", "c_w12", "c_w23"})
    print("test 2 (evidence-reuse / cause-distinct alternative): PASS")


# ---------------------------------------------------------------------------
# Test 3: brute-force reference comparison on randomized small instances
# ---------------------------------------------------------------------------

def reference_frontier(
    n: int,
    side: int,
    vmax: Sequence[int],
    wefts: Sequence[EncounterWeft],
    obs: PublicObs,
    t_query: int,
    cutoff: int,
    target_kind: str,
    max_hops: int,
) -> Dict[int, List[PropagatedBall]]:
    """Enumerate ALL weft-simple paths (no weft reuse) from one observation and
    return the exact Pareto frontier (radius, hops, causes) of balls per
    entity. Mirrors the propagation semantics step by step."""
    diam = 2 * (side - 1)
    adm_wefts = [w for w in wefts if w.is_admissible(cutoff, target_kind)]
    adj: Dict[int, List[EncounterWeft]] = {i: [] for i in range(n)}
    for w in adm_wefts:
        adj[w.u].append(w)
        adj[w.v].append(w)
    raw: Dict[int, List[PropagatedBall]] = {i: [] for i in range(n)}

    def dfs(u, tlo, thi, rad, hops, evs, causes):
        if rad >= diam:
            return
        q_rad = rad + vmax[u] * max_window_gap(t_query, t_query, tlo, thi)
        if q_rad < diam:
            raw[u].append(
                PropagatedBall(
                    center=obs.center, radius=q_rad, hops=hops,
                    evidence_ids=evs, causes=causes,
                )
            )
        if hops >= max_hops:
            return
        for w in adj[u]:
            if w.eid in evs:
                continue
            v = w.v if w.u == u else w.u
            step = vmax[u] * max_window_gap(tlo, thi, w.t_lo, w.t_hi) + w.eps_dist
            if rad + step < diam:
                dfs(v, w.t_lo, w.t_hi, rad + step, hops + 1,
                    evs | {w.eid}, causes | w.causes)

    if obs.is_admissible(cutoff, target_kind):
        dfs(obs.ent, obs.t_lo, obs.t_hi, obs.radius, 0,
            frozenset({obs.oid}), obs.causes)

    out: Dict[int, List[PropagatedBall]] = {}
    for ent, bl in raw.items():
        kept: List[PropagatedBall] = []
        for cand in bl:
            if any(
                b.radius <= cand.radius and b.hops <= cand.hops
                and b.causes <= cand.causes
                for b in kept
            ):
                continue
            kept[:] = [
                b for b in kept
                if not (cand.radius <= b.radius and cand.hops <= b.hops
                        and cand.causes <= b.causes)
            ]
            kept.append(cand)
        out[ent] = kept
    return out


def ball_classes(balls: Sequence[PropagatedBall]):
    return {
        (b.center, b.radius, b.hops, b.causes) for b in balls
    }


def test_randomized_reference(trials: int = 60) -> None:
    rng = random.Random(20261218)
    cause_pool = ["c1", "c2", "c3"]
    modes = ["direct_only", "multipath_k0", "cause_disjoint_ft"]
    for trial in range(trials):
        side = rng.choice([3, 4])
        n = rng.choice([4, 5, 6])
        vmax = [rng.choice([0, 0, 1, 2]) for _ in range(n)]
        n_wefts = rng.randint(3, 9)
        wefts = []
        for i in range(n_wefts):
            u = rng.randrange(n)
            v = rng.randrange(n)
            if u == v:
                continue
            t_lo = rng.choice([0, 0, 1, 2])
            t_hi = t_lo + rng.choice([0, 0, 1])
            causes = frozenset(rng.sample(cause_pool, rng.choice([0, 1, 1, 2])))
            wefts.append(
                W(f"w{i}", u, v, rng.choice([0, 0, 1, 2]), causes, t_lo, t_hi)
            )
        obs_list = []
        for j in range(rng.choice([1, 1, 2])):
            causes = frozenset(rng.sample(cause_pool, rng.choice([1, 1, 2])))
            obs_list.append(
                O(
                    f"o{j}", rng.randrange(n), rng.choice([0, 0, 1]), causes,
                    center=(rng.randrange(side), rng.randrange(side)),
                )
            )
        t_query = rng.choice([0, 1, 2])
        max_hops = rng.choice([2, 3, 4])

        # Per-observation frontier + candidate sets must match the reference.
        for obs in obs_list:
            got = propagate_multipath_balls(
                n, side, vmax, wefts, [obs], t_query=t_query, cutoff=5,
                max_hops=max_hops, max_balls_per_node=BIG_CAP,
            )
            ref = reference_frontier(
                n, side, vmax, wefts, obs, t_query, 5, "person", max_hops
            )
            for ent in range(n):
                assert ball_classes(got[ent]) == ball_classes(ref[ent]), (
                    f"trial {trial} obs {obs.oid} ent {ent}: frontier mismatch\n"
                    f" got={sorted(map(str, ball_classes(got[ent])))}\n"
                    f" ref={sorted(map(str, ball_classes(ref[ent])))}"
                )
                for mode in modes:
                    for k in ([0, 1] if mode == "cause_disjoint_ft" else [0]):
                        cg = evaluate_candidates_from_balls(
                            side, got[ent], mode, fault_k=k
                        )
                        cr = evaluate_candidates_from_balls(
                            side, ref[ent], mode, fault_k=k
                        )
                        assert cg == cr, (
                            f"trial {trial} obs {obs.oid} ent {ent} mode {mode} "
                            f"k={k}: candidate mismatch"
                        )
        # Determinism: identical repeat run, byte-identical repr.
        a = propagate_multipath_balls(
            n, side, vmax, wefts, obs_list, t_query=t_query, cutoff=5,
            max_hops=max_hops, max_balls_per_node=BIG_CAP,
        )
        b = propagate_multipath_balls(
            n, side, vmax, wefts, obs_list, t_query=t_query, cutoff=5,
            max_hops=max_hops, max_balls_per_node=BIG_CAP,
        )
        assert repr(a) == repr(b), f"trial {trial}: nondeterministic output"
    print(f"test 3 (randomized reference comparison, {trials} instances): PASS")


def main() -> int:
    test_codex_minimal()
    test_evidence_reuse_alternative()
    test_randomized_reference()
    print("ALL TESTS PASSED")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
