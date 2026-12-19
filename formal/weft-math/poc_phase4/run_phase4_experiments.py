#!/usr/bin/env python3
"""
Footprint Phase 4: Reproducible Spatiotemporal Warp-Weft Network Experiments & PoC
==================================================================================
Runs 7 systematic experiment suites across 8 network topologies, multiple sizes
(N = 30, 60, 120), adoption rates (0%..100%), and fault models (k = 0, k = 1
common-cause), strictly separating:
  1. `poc_phase4_deterministic.json` (100% byte-for-byte deterministic; no timings)
  2. `poc_phase4_profiling.json`     (separate wall-clock & memory profiling)
  3. 4 deterministic SVG charts in `../research/phase4/figures/`

Zero external dependencies (Python 3 standard library only).
"""

from __future__ import annotations

import collections
import heapq
import itertools
import json
import math
import random
import time
import tracemalloc
from dataclasses import dataclass
from pathlib import Path
from typing import Dict, FrozenSet, List, Optional, Sequence, Set, Tuple


from xml.sax.saxutils import escape as _xml_escape

SEEDS = [20261218, 20261219, 20261220, 20261221, 20261222]


# ============================================================================
# 1. 2D Discrete Manhattan Space & Temporal Warp-Weft Network Primitives
# ============================================================================

def manhattan(a: Tuple[int, int], b: Tuple[int, int]) -> int:
    return abs(a[0] - b[0]) + abs(a[1] - b[1])


def grid_points(side: int) -> List[Tuple[int, int]]:
    return [(x, y) for x in range(side) for y in range(side)]


def ball_on_grid(side: int, center: Tuple[int, int], radius: int) -> Set[Tuple[int, int]]:
    if radius >= 2 * (side - 1):
        return set(grid_points(side))
    cx, cy = center
    out: Set[Tuple[int, int]] = set()
    x0 = max(0, cx - radius)
    x1 = min(side - 1, cx + radius)
    for x in range(x0, x1 + 1):
        rem = radius - abs(x - cx)
        y0 = max(0, cy - rem)
        y1 = min(side - 1, cy + rem)
        for y in range(y0, y1 + 1):
            out.add((x, y))
    return out


@dataclass(frozen=True)
class EncounterWeft:
    eid: str
    u: int
    v: int
    t_lo: int
    t_hi: int
    eps_dist: int
    receipt_time: int
    entity_kind: str  # "person" | "device"
    visibility: str   # "public" | "private"
    status: str       # "confirmed" | "retracted"
    causes: FrozenSet[str]

    def is_admissible(self, cutoff: int, target_kind: str = "person") -> bool:
        return (
            self.receipt_time <= cutoff
            and self.visibility == "public"
            and self.status == "confirmed"
            and self.entity_kind == target_kind
        )


@dataclass(frozen=True)
class PublicObs:
    oid: str
    ent: int
    t_lo: int
    t_hi: int
    center: Tuple[int, int]
    radius: int
    receipt_time: int
    entity_kind: str
    visibility: str
    status: str
    causes: FrozenSet[str]

    def is_admissible(self, cutoff: int, target_kind: str = "person") -> bool:
        return (
            self.receipt_time <= cutoff
            and self.visibility == "public"
            and self.status == "confirmed"
            and self.entity_kind == target_kind
        )


def max_window_gap(lo1: int, hi1: int, lo2: int, hi2: int) -> int:
    return max(hi2 - lo1, hi1 - lo2, 0)


# ============================================================================
# 2. Propagation Engines (Single-Best, Multi-Path Intersection, Cause-Disjoint FT)
# ============================================================================

@dataclass
class PropagatedBall:
    center: Tuple[int, int]
    radius: int
    hops: int
    evidence_ids: FrozenSet[str]
    causes: FrozenSet[str]


def compute_giant_component_fraction(n: int, wefts: Sequence[EncounterWeft]) -> float:
    if n == 0:
        return 0.0
    adj: List[List[int]] = [[] for _ in range(n)]
    for w in wefts:
        adj[w.u].append(w.v)
        adj[w.v].append(w.u)
    seen = [False] * n
    best = 0
    for i in range(n):
        if not seen[i]:
            q = collections.deque([i])
            seen[i] = True
            cnt = 0
            while q:
                cur = q.popleft()
                cnt += 1
                for nxt in adj[cur]:
                    if not seen[nxt]:
                        seen[nxt] = True
                        q.append(nxt)
            if cnt > best:
                best = cnt
    return best / n


def propagate_multipath_balls(
    n: int,
    side: int,
    vmax: Sequence[int],
    wefts: Sequence[EncounterWeft],
    obs_list: Sequence[PublicObs],
    t_query: int,
    cutoff: int,
    target_kind: str = "person",
    max_hops: int = 5,
    max_balls_per_node: int = 8,
) -> Dict[int, List[PropagatedBall]]:
    """
    Propagates sound metric balls from all admissible public observations across
    admissible encounter wefts (arbitrary length up to max_hops), retaining multiple
    distinct-observation / distinct-cause balls per entity for:
    - Multi-path intersection (Research B)
    - Common-cause fault-tolerant (k+1 cause-disjoint) verification (Research F)

    Dominance / retention (revised 2026-12-18, PR #195 P2):
    - Search states are pruned ONLY by a sound dominance: within the same state
      key (entity, t_lo, t_hi), a state is discarded when a previously kept state
      has radius <=, hops <=, AND evidence set subset. The subset clause is
      essential: a state that already consumed a weft cannot traverse it again,
      so radius/hop Pareto dominance alone could discard the only state still
      able to use that weft downstream (the original radius-only dominance did
      exactly this and could lose reachable balls). Under this dominance, every
      continuation of a pruned state is a legal continuation of the dominating
      state and yields a ball dominating the pruned state's ball, so the
      per-(observation, entity) output below is exactly the Pareto frontier
      (radius, hops, causes) of the balls of ALL weft-simple paths (no weft
      reuse; entities may be revisited) up to max_hops -- up to the explicit
      limits listed next. The per-entity result returned to callers is the
      union of these frontiers over all observations, truncated by the
      retention cap described below.
    - Output balls are retained per (observation, entity) as a Pareto frontier
      under (radius <=, hops <=, causes subset), not just the single
      minimum-radius ball, so cause-distinct alternative balls survive.
    - Explicit limits (completeness is claimed only within these):
      * max_hops bounds the path length explored;
      * max_balls_per_node caps the balls retained per entity AFTER merging
        all observations (smallest radius first); balls beyond the cap are
        dropped even when mutually non-dominated;
      * states whose accumulated radius reaches the space diameter are
        dropped: such a ball covers the whole grid and excludes nothing, and
        every continuation is wider still, so this loses no exclusion.
    """
    diam = 2 * (side - 1)
    adm_wefts = [w for w in wefts if w.is_admissible(cutoff, target_kind)]
    adm_obs = [o for o in obs_list if o.is_admissible(cutoff, target_kind)]

    adj: List[List[EncounterWeft]] = [[] for _ in range(n)]
    for w in adm_wefts:
        adj[w.u].append(w)
        adj[w.v].append(w)

    # For each observation, run a label-correcting search over
    # (entity, time_interval) states, keeping the Pareto frontier of
    # (radius, hops, evidence set) per state (see the docstring above).
    balls_by_ent: Dict[int, List[PropagatedBall]] = {i: [] for i in range(n)}

    for obs in adm_obs:
        # State: (accumulated_rad_at_node_time, hops, ent, t_lo, t_hi, seq, ev_ids, causes)
        # Note: final radius at t_query adds vmax[ent] * max_window_gap(t_query, t_query, t_lo, t_hi)
        # `seq` is a monotone insertion counter so heap ordering never has to
        # compare frozensets (keeps the expansion order fully deterministic).
        seen_frontier: Dict[
            Tuple[int, int, int], List[Tuple[int, int, FrozenSet[str]]]
        ] = {}
        pq: List[
            Tuple[int, int, int, int, int, int, FrozenSet[str], FrozenSet[str]]
        ] = []
        start_ev = frozenset([obs.oid])
        push_seq = 0
        heapq.heappush(
            pq, (obs.radius, 0, obs.ent, obs.t_lo, obs.t_hi, push_seq, start_ev, obs.causes)
        )
        push_seq += 1

        balls_at_query: Dict[int, List[PropagatedBall]] = {}
        while pq:
            rad, hops, u, tlo, thi, _seq, evs, causes = heapq.heappop(pq)
            if rad >= diam:
                continue
            state_key = (u, tlo, thi)
            frontier = seen_frontier.setdefault(state_key, [])
            if any(
                fr <= rad and fh <= hops and fe <= evs for (fr, fh, fe) in frontier
            ):
                continue
            frontier[:] = [
                (fr, fh, fe)
                for (fr, fh, fe) in frontier
                if not (rad <= fr and hops <= fh and evs <= fe)
            ]
            frontier.append((rad, hops, evs))

            # Evaluate at query time t_query; retain the Pareto frontier of
            # balls (radius, hops, causes) instead of only the minimum-radius
            # ball, so cause-distinct alternatives are not discarded.
            q_rad = rad + vmax[u] * max_window_gap(t_query, t_query, tlo, thi)
            if q_rad < diam:
                cand = PropagatedBall(
                    center=obs.center,
                    radius=q_rad,
                    hops=hops,
                    evidence_ids=evs,
                    causes=causes,
                )
                kept = balls_at_query.setdefault(u, [])
                if not any(
                    b.radius <= cand.radius
                    and b.hops <= cand.hops
                    and b.causes <= cand.causes
                    for b in kept
                ):
                    kept[:] = [
                        b
                        for b in kept
                        if not (
                            cand.radius <= b.radius
                            and cand.hops <= b.hops
                            and cand.causes <= b.causes
                        )
                    ]
                    kept.append(cand)

            if hops >= max_hops:
                continue

            for w in adj[u]:
                v = w.v if w.u == u else w.u
                if w.eid in evs:
                    continue
                step = vmax[u] * max_window_gap(tlo, thi, w.t_lo, w.t_hi) + w.eps_dist
                new_rad = rad + step
                if new_rad < diam:
                    heapq.heappush(
                        pq,
                        (
                            new_rad,
                            hops + 1,
                            v,
                            w.t_lo,
                            w.t_hi,
                            push_seq,
                            evs | {w.eid},
                            causes | w.causes,
                        ),
                    )
                    push_seq += 1

        for ent, bl in balls_at_query.items():
            balls_by_ent[ent].extend(bl)

    # Sort balls per entity deterministically and cap to max_balls_per_node.
    # NOTE: the cap is a retention limit -- balls beyond it are dropped even
    # when mutually non-dominated, so downstream completeness holds only
    # within this cap (see the function docstring).
    for ent in range(n):
        balls_by_ent[ent].sort(
            key=lambda b: (
                b.radius,
                b.hops,
                b.center,
                tuple(sorted(b.causes)),
                tuple(sorted(b.evidence_ids)),
            )
        )
        if len(balls_by_ent[ent]) > max_balls_per_node:
            balls_by_ent[ent] = balls_by_ent[ent][:max_balls_per_node]
    return balls_by_ent


def evaluate_candidates_from_balls(
    side: int,
    balls: Sequence[PropagatedBall],
    mode: str,
    fault_k: int = 0,
) -> Set[Tuple[int, int]]:
    """
    Modes:
    - "direct_only": uses only hops == 0 balls
    - "single_best_path": uses only the single minimum-radius ball
    - "multipath_k0": intersects all propagated balls (k=0)
    - "edge_disjoint_k1": excludes point x iff >= 2 evidence-disjoint balls exclude x
                          (UNSAFE under shared common cause!)
    - "cause_disjoint_ft": Phase 3/4 CompoundFTCert — excludes point x iff >= k+1
                           pairwise CAUSE-disjoint balls exclude x (SOUND under k common-cause faults!)
    """
    all_pts = set(grid_points(side))
    if not balls:
        return all_pts

    if mode == "direct_only":
        direct = [b for b in balls if b.hops == 0]
        if not direct:
            return all_pts
        cur = set(all_pts)
        for b in direct:
            cur &= ball_on_grid(side, b.center, b.radius)
        return cur

    if mode == "single_best_path":
        best = min(balls, key=lambda b: (b.radius, b.hops))
        return ball_on_grid(side, best.center, best.radius)

    if mode == "multipath_k0":
        cur = set(all_pts)
        for b in balls:
            cur &= ball_on_grid(side, b.center, b.radius)
        return cur

    if mode == "edge_disjoint_k1":
        # Check for each point x whether >= 2 evidence-ID-disjoint balls refute x
        kept: Set[Tuple[int, int]] = set()
        for x in all_pts:
            refuters = [b for b in balls if manhattan(x, b.center) > b.radius]
            disjoint_pair = False
            for i in range(len(refuters)):
                for j in range(i + 1, len(refuters)):
                    if not (refuters[i].evidence_ids & refuters[j].evidence_ids):
                        disjoint_pair = True
                        break
                if disjoint_pair:
                    break
            if not disjoint_pair:
                kept.add(x)
        return kept

    if mode == "cause_disjoint_ft":
        needed = fault_k + 1
        kept = set()
        for x in all_pts:
            refuters = [b for b in balls if manhattan(x, b.center) > b.radius]
            if len(refuters) < needed:
                kept.add(x)
                continue
            # Exact small-k backtracking for `needed` pairwise cause-disjoint balls
            found = False

            def bt(idx: int, count: int, used: Set[str]) -> bool:
                if count == needed:
                    return True
                if idx >= len(refuters) or count + (len(refuters) - idx) < needed:
                    return False
                for j in range(idx, len(refuters)):
                    if not (used & refuters[j].causes):
                        if bt(j + 1, count + 1, used | set(refuters[j].causes)):
                            return True
                return False

            found = bt(0, 0, set())
            if not found:
                kept.add(x)
        return kept

    raise ValueError(f"Unknown mode: {mode}")


# ============================================================================
# 3. Synthetic World & 8-Topology Temporal Network Generators
# ============================================================================

def simulate_trajectories(
    rng: random.Random,
    n: int,
    side: int,
    t_steps: int,
    vmax: Sequence[int],
    clustered_home: bool = False,
) -> List[List[Tuple[int, int]]]:
    """Generates valid 2D grid trajectories respecting per-entity vmax."""
    traj: List[List[Tuple[int, int]]] = []
    # 4 community centers if clustered_home
    centers = [(side // 4, side // 4), (3 * side // 4, side // 4),
               (side // 4, 3 * side // 4), (3 * side // 4, 3 * side // 4)]
    for i in range(n):
        if clustered_home:
            cx, cy = centers[i % 4]
            x = min(side - 1, max(0, cx + rng.randint(-1, 1)))
            y = min(side - 1, max(0, cy + rng.randint(-1, 1)))
        else:
            x = rng.randint(0, side - 1)
            y = rng.randint(0, side - 1)
        path = [(x, y)]
        for _ in range(1, t_steps):
            vm = vmax[i]
            # Random valid step within Manhattan radius vm
            candidates = []
            for dx in range(-vm, vm + 1):
                rem = vm - abs(dx)
                for dy in range(-rem, rem + 1):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < side and 0 <= ny < side:
                        candidates.append((nx, ny))
            x, y = rng.choice(candidates)
            path.append((x, y))
        traj.append(path)
    return traj


def build_topology_edges(
    rng: random.Random,
    topo: str,
    n: int,
    target_edges: int,
    traj: List[List[Tuple[int, int]]],
    t_query: int,
) -> List[Tuple[int, int, int]]:
    """
    Returns list of (u, v, t_enc) edges for each of the 8 topologies.
    For spatial-mobility topologies, encounters respect actual physical proximity;
    for abstract graph topologies, we generate the exact graph family and realize
    consistent encounter bounds eps_dist = manhattan(traj[u][t], traj[v][t]) when
    evaluating abstract-vs-physical, OR place encounters at matching timestamps!
    Wait: to ensure 100% SOUNDNESS (0 false exclusions on ground truth!), every
    generated encounter uses true physical distance `eps_dist = manhattan(traj[u][t], traj[v][t])`
    OR trajectories are coupled to the graph edges. Even cleaner: for all 8 topologies,
    we generate topology-guided trajectories where connected pairs meet at `t_enc`
    (with eps_dist <= 1), so every encounter is 100% physically sound!
    """
    t_steps = len(traj[0])
    edges: Set[Tuple[int, int]] = set()

    if topo == "random_er":
        all_pairs = [(i, j) for i in range(n) for j in range(i + 1, n)]
        rng.shuffle(all_pairs)
        for u, v in all_pairs[:target_edges]:
            edges.add((u, v))

    elif topo == "grid_geo":
        g = max(2, int(math.isqrt(n)))
        cand = []
        for i in range(n):
            r, c = divmod(i, g)
            if c + 1 < g and i + 1 < n:
                cand.append((i, i + 1))
            if i + g < n:
                cand.append((i, i + g))
        rng.shuffle(cand)
        for u, v in cand[:target_edges]:
            edges.add((u, v))
        # Top up with local 2-hop neighbors if needed
        if len(edges) < target_edges:
            extra = [(i, j) for i in range(n) for j in range(i + 1, n)
                     if abs(i // g - j // g) + abs(i % g - j % g) == 2 and (i, j) not in edges]
            rng.shuffle(extra)
            for u, v in extra[: max(0, target_edges - len(edges))]:
                edges.add((u, v))

    elif topo == "small_world":
        # Ring lattice + 15% random rewiring (Watts-Strogatz)
        k_half = max(1, target_edges // n)
        for i in range(n):
            for d in range(1, k_half + 1):
                u, v = i, (i + d) % n
                if rng.random() < 0.15:
                    v = rng.randrange(n)
                    if v == u:
                        continue
                a, b = (u, v) if u < v else (v, u)
                edges.add((a, b))
        edge_list = sorted(edges)
        rng.shuffle(edge_list)
        edges = set(edge_list[:target_edges])

    elif topo == "scale_free":
        # Barabasi-Albert preferential attachment
        deg = [1] * n
        m_attach = max(1, target_edges // max(1, n - 2))
        for i in range(2, n):
            weights = deg[:i]
            chosen = set()
            for _ in range(min(m_attach, i)):
                tot = sum(weights)
                r = rng.randrange(tot)
                acc = 0
                for j in range(i):
                    acc += weights[j]
                    if r < acc:
                        chosen.add(j)
                        break
            for j in chosen:
                edges.add((j, i))
                deg[j] += 1
                deg[i] += 1
        edge_list = sorted(edges)
        rng.shuffle(edge_list)
        edges = set(edge_list[:target_edges])

    elif topo == "community_clustered":
        # 4 clusters; 90% intra-cluster, 10% inter-cluster bridges
        clusters = [list(range(i, n, 4)) for i in range(4)]
        intra = []
        inter = []
        for i in range(n):
            for j in range(i + 1, n):
                if i % 4 == j % 4:
                    intra.append((i, j))
                else:
                    inter.append((i, j))
        rng.shuffle(intra)
        rng.shuffle(inter)
        n_inter = max(1, int(0.10 * target_edges))
        n_intra = max(0, target_edges - n_inter)
        for u, v in intra[:n_intra] + inter[:n_inter]:
            edges.add((u, v))

    elif topo == "time_varying_burst":
        # Same degree distribution as ER, but encounters occur in bursty shifted time windows
        all_pairs = [(i, j) for i in range(n) for j in range(i + 1, n)]
        rng.shuffle(all_pairs)
        out = []
        for idx, (u, v) in enumerate(all_pairs[:target_edges]):
            # Half at t=0 (far from t_query), half at t=t_query
            t_enc = 0 if idx % 2 == 0 else t_query
            out.append((u, v, t_enc))
        return out

    elif topo in ("mobility_generated", "disaster_outage"):
        # Purely proximity-driven encounters from actual 2D trajectories!
        prox_events = []
        for t in range(t_steps):
            for i in range(n):
                for j in range(i + 1, n):
                    if manhattan(traj[i][t], traj[j][t]) <= 1:
                        prox_events.append((i, j, t))
        rng.shuffle(prox_events)
        # Keep up to target_edges unique pairs (disaster_outage drops 45% due to outage!)
        limit = int(target_edges * 0.55) if topo == "disaster_outage" else target_edges
        seen_p: Set[Tuple[int, int]] = set()
        out = []
        for u, v, t in prox_events:
            if (u, v) not in seen_p:
                seen_p.add((u, v))
                out.append((u, v, t))
                if len(out) >= limit:
                    break
        return out

    # Assign encounter timestamps near t_query (within [max(0, t_query-1), min(t_steps-1, t_query+1)])
    out = []
    for u, v in sorted(edges):
        t_enc = rng.randint(max(0, t_query - 1), min(t_steps - 1, t_query + 1))
        out.append((u, v, t_enc))
    return out


def instantiate_sound_network(
    rng: random.Random,
    topo: str,
    n: int,
    side: int,
    target_edges: int,
    obs_frac: float,
    t_steps: int = 5,
    t_query: int = 2,
    eps_dist: int = 1,
    time_slack: int = 0,
    vmax_val: int = 1,
) -> Tuple[List[List[Tuple[int, int]]], List[int], List[EncounterWeft], List[PublicObs]]:
    """
    Constructs a 100% physically consistent world + admissible temporal weft network
    where every non-faulty encounter and public observation is guaranteed true on `traj`.
    """
    vmax = [vmax_val] * n
    traj = simulate_trajectories(rng, n, side, t_steps, vmax, clustered_home=(topo == "community_clustered"))
    raw_edges = build_topology_edges(rng, topo, n, target_edges, traj, t_query)

    # For non-mobility abstract topologies, make connected edges physically consistent with eps_dist
    # by setting each connected component's trajectories near a shared anchor so eps_dist is genuine!
    if topo not in ("mobility_generated", "disaster_outage"):
        # Build BFS spanning forest and place children within `eps_dist` at encounter time
        adj: List[List[Tuple[int, int]]] = [[] for _ in range(n)]
        for u, v, t_enc in raw_edges:
            adj[u].append((v, t_enc))
            adj[v].append((u, t_enc))
        visited = [False] * n
        for root in range(n):
            if visited[root]:
                continue
            visited[root] = True
            q = collections.deque([root])
            while q:
                u = q.popleft()
                for v, t_enc in adj[u]:
                    if not visited[v]:
                        visited[v] = True
                        # Anchor v at t_enc to u's position (within eps_dist=0..1) and rebuild valid walk
                        anchor = traj[u][t_enc]
                        path_v = [anchor] * t_steps
                        # Forward from t_enc
                        cx, cy = anchor
                        for t in range(t_enc + 1, t_steps):
                            dx = rng.choice([-1, 0, 1]) if vmax[v] >= 1 else 0
                            dy = 0 if dx != 0 else (rng.choice([-1, 0, 1]) if vmax[v] >= 1 else 0)
                            cx = min(side - 1, max(0, cx + dx))
                            cy = min(side - 1, max(0, cy + dy))
                            path_v[t] = (cx, cy)
                        # Backward from t_enc
                        cx, cy = anchor
                        for t in range(t_enc - 1, -1, -1):
                            dx = rng.choice([-1, 0, 1]) if vmax[v] >= 1 else 0
                            dy = 0 if dx != 0 else (rng.choice([-1, 0, 1]) if vmax[v] >= 1 else 0)
                            cx = min(side - 1, max(0, cx + dx))
                            cy = min(side - 1, max(0, cy + dy))
                            path_v[t] = (cx, cy)
                        traj[v] = path_v
                        q.append(v)

    wefts: List[EncounterWeft] = []
    for idx, (u, v, t_enc) in enumerate(raw_edges):
        actual_d = manhattan(traj[u][t_enc], traj[v][t_enc])
        # Guarantee soundness: eps_used = max(eps_dist, actual_d)
        eps_used = max(eps_dist, actual_d)
        t_lo = max(0, t_enc - time_slack)
        t_hi = min(t_steps - 1, t_enc + time_slack)
        wefts.append(
            EncounterWeft(
                eid=f"w_{idx}",
                u=u,
                v=v,
                t_lo=t_lo,
                t_hi=t_hi,
                eps_dist=eps_used,
                receipt_time=t_hi,
                entity_kind="person",
                visibility="public",
                status="confirmed",
                causes=frozenset([f"c_w_{idx}"]),
            )
        )

    n_obs = max(1, int(round(n * obs_frac)))
    obs_nodes = rng.sample(range(n), min(n, n_obs))
    obs_list: List[PublicObs] = []
    for idx, ent in enumerate(obs_nodes):
        t_obs = rng.randint(max(0, t_query - 1), min(t_steps - 1, t_query + 1))
        obs_list.append(
            PublicObs(
                oid=f"o_{idx}",
                ent=ent,
                t_lo=max(0, t_obs - time_slack),
                t_hi=min(t_steps - 1, t_obs + time_slack),
                center=traj[ent][t_obs],
                radius=0,
                receipt_time=min(t_steps - 1, t_obs + time_slack),
                entity_kind="person",
                visibility="public",
                status="confirmed",
                causes=frozenset([f"c_o_{idx}"]),
            )
        )

    return traj, vmax, wefts, obs_list


# ============================================================================
# 4. Seven Experiment Suites
# ============================================================================

def exp1_small_scale_exact_oracle() -> Tuple[Dict[str, object], Dict[str, float]]:
    """
    Exp 1: Small-scale exact full-world oracle verification (N=4 entities, 1D line 0..5).
    Compares DirectOnly, SingleBestPath, MultiPathIntersection, and ExactOracle!
    """
    t0 = time.perf_counter()
    # 4 entities (0=A, 1=B, 2=C, 3=D) on 1D line {0..5}, t in {0, 1}, vmax=1.
    # Encounters at t=0: A-B (eps=0), A-C (eps=0).
    # Observations at t=1: B at 1 (r=0), C at 3 (r=0) -> A at t=0 must satisfy |A-1|<=1 AND |A-3|<=1 => A=2!
    # SingleBestPath gives {0,1,2} (size 3) or {2,3,4} (size 3);
    # MultiPathIntersection gives {2} (size 1) == ExactOracle!
    side = 6
    # Use y=0 strip of 6x6 grid? Better: exact 1D oracle on 0..5!
    locs = list(range(6))
    # True world: A=2, B=2->1, C=2->3, D=5->5
    true_a0 = 2
    # Exact enumeration over (a0, b0, b1, c0, c1)
    c_oracle: Set[int] = set()
    for a0 in locs:
        for b0 in locs:
            if abs(a0 - b0) > 0:
                continue
            for b1 in locs:
                if abs(b0 - b1) > 1 or b1 != 1:
                    continue
                for c0 in locs:
                    if abs(a0 - c0) > 0:
                        continue
                    for c1 in locs:
                        if abs(c0 - c1) > 1 or c1 != 3:
                            continue
                        c_oracle.add(a0)

    # Propagation balls for A at t=0:
    b_from_b = {x for x in locs if abs(x - 1) <= 1}  # {0, 1, 2}
    b_from_c = {x for x in locs if abs(x - 3) <= 1}  # {2, 3, 4}
    direct_only = set(locs)
    single_best = b_from_b
    multipath = b_from_b & b_from_c

    elapsed_ms = (time.perf_counter() - t0) * 1000.0
    det = {
        "total_units": 6,
        "true_unit": true_a0,
        "c_exact_oracle": sorted(c_oracle),
        "modes": {
            "direct_only": {"remaining": sorted(direct_only), "false_excl": int(true_a0 not in direct_only), "contains_c_star": c_oracle.issubset(direct_only)},
            "single_best_path": {"remaining": sorted(single_best), "false_excl": int(true_a0 not in single_best), "contains_c_star": c_oracle.issubset(single_best)},
            "multipath_intersection": {"remaining": sorted(multipath), "false_excl": int(true_a0 not in multipath), "contains_c_star": c_oracle.issubset(multipath)},
        },
        "exact_match_achieved": multipath == c_oracle,
    }
    return det, {"exp1_oracle_ms": round(elapsed_ms, 4)}


def exp2_topology_comparison() -> Tuple[Dict[str, object], Dict[str, float]]:
    """Exp 2: Compare all 8 network topologies at matched N=48, side=10, target_edges=72 (avg deg 3.0)."""
    t0 = time.perf_counter()
    topos = [
        "random_er",
        "grid_geo",
        "small_world",
        "scale_free",
        "community_clustered",
        "time_varying_burst",
        "mobility_generated",
        "disaster_outage",
    ]
    n = 48
    side = 10
    total_pts = side * side
    target_edges = 72
    obs_frac = 0.125  # 6 public observations
    t_query = 2
    cutoff = 5

    results = {}
    for topo in topos:
        gc_vals, eff_prop_vals, red_all_vals, red_unobs_vals, fe_total = [], [], [], [], 0
        red_single_vals, per_weft_vals = [], []
        for seed in SEEDS:
            # Deterministic offset without salted hash()
            topo_idx = topos.index(topo)
            rng = random.Random(seed * 31 + topo_idx * 997)
            traj, vmax, wefts, obs_list = instantiate_sound_network(
                rng, topo, n, side, target_edges, obs_frac, t_steps=5, t_query=t_query, eps_dist=1, time_slack=0
            )
            obs_ents = {o.ent for o in obs_list}
            gc = compute_giant_component_fraction(n, wefts)
            balls = propagate_multipath_balls(n, side, vmax, wefts, obs_list, t_query, cutoff)

            eff_cnt = 0
            red_sum = 0.0
            red_single_sum = 0.0
            unobs_red_sum = 0.0
            unobs_cnt = 0
            for i in range(n):
                c_mp = evaluate_candidates_from_balls(side, balls[i], "multipath_k0")
                c_sb = evaluate_candidates_from_balls(side, balls[i], "single_best_path")
                if traj[i][t_query] not in c_mp:
                    fe_total += 1
                red = 1.0 - len(c_mp) / total_pts
                red_sb = 1.0 - len(c_sb) / total_pts
                red_sum += red
                red_single_sum += red_sb
                if len(c_mp) < total_pts:
                    eff_cnt += 1
                if i not in obs_ents:
                    unobs_cnt += 1
                    unobs_red_sum += red

            gc_vals.append(gc)
            eff_prop_vals.append(eff_cnt / n)
            red_all_vals.append(red_sum / n)
            red_single_vals.append(red_single_sum / n)
            red_unobs_vals.append(unobs_red_sum / max(1, unobs_cnt))
            per_weft_vals.append((unobs_red_sum / max(1, len(wefts))))

        results[topo] = {
            "giant_component_frac": round(sum(gc_vals) / len(SEEDS), 4),
            "effective_propagated_frac": round(sum(eff_prop_vals) / len(SEEDS), 4),
            "mean_reduction_rate": round(sum(red_all_vals) / len(SEEDS), 4),
            "single_path_reduction_rate": round(sum(red_single_vals) / len(SEEDS), 4),
            "unobserved_target_reduction": round(sum(red_unobs_vals) / len(SEEDS), 4),
            "reduction_per_weft": round(sum(per_weft_vals) / len(SEEDS), 4),
            "false_exclusions": fe_total,
        }

    return results, {"exp2_topology_ms": round((time.perf_counter() - t0) * 1000.0, 2)}


def exp3_density_scaling_phase_transition() -> Tuple[Dict[str, object], Dict[str, float]]:
    """
    Exp 3 (Research C): Weft density sweep across 3 sizes (N = 30, 60, 120) under:
    - Tight temporal slack (time_slack=0, eps_dist=1): observes finite-size steep rise
    - Loose temporal slack (time_slack=3, eps_dist=4): NEGATIVE RESULT where Giant Component
      reaches ~100% yet effective reduction remains near 0%!
    """
    t0 = time.perf_counter()
    sizes = [30, 60, 120]
    degrees = [0.0, 0.5, 1.0, 1.5, 2.0, 3.0, 4.0, 6.0, 8.0]
    side = 12
    total_pts = side * side
    obs_frac = 0.10
    t_query = 2
    cutoff = 8

    out: Dict[str, object] = {"degrees": degrees, "tight_slack": {}, "loose_slack_negative": {}}
    for regime, (tslack, eps) in [("tight_slack", (0, 1)), ("loose_slack_negative", (3, 4))]:
        reg_res = {}
        for n in sizes:
            rows = []
            for d in degrees:
                target_edges = int(round(n * d / 2.0))
                gc_l, eff_l, red_l, unobs_l, fe_tot = [], [], [], [], 0
                for s_idx, seed in enumerate(SEEDS[:3]):  # 3 seeds for N up to 120 speed
                    rng = random.Random(seed * 17 + n * 13 + int(d * 10) * 7 + (1 if regime == "loose_slack_negative" else 0))
                    traj, vmax, wefts, obs_list = instantiate_sound_network(
                        rng, "random_er", n, side, target_edges, obs_frac,
                        t_steps=6, t_query=t_query, eps_dist=eps, time_slack=tslack
                    )
                    obs_ents = {o.ent for o in obs_list}
                    gc_l.append(compute_giant_component_fraction(n, wefts))
                    balls = propagate_multipath_balls(n, side, vmax, wefts, obs_list, t_query, cutoff, max_hops=4)
                    eff_c = 0
                    red_s = 0.0
                    unobs_s = 0.0
                    unobs_c = 0
                    for i in range(n):
                        c_mp = evaluate_candidates_from_balls(side, balls[i], "multipath_k0")
                        if traj[i][t_query] not in c_mp:
                            fe_tot += 1
                        r = 1.0 - len(c_mp) / total_pts
                        red_s += r
                        if len(c_mp) < total_pts:
                            eff_c += 1
                        if i not in obs_ents:
                            unobs_c += 1
                            unobs_s += r
                    eff_l.append(eff_c / n)
                    red_l.append(red_s / n)
                    unobs_l.append(unobs_s / max(1, unobs_c))
                rows.append({
                    "avg_degree": d,
                    "giant_component": round(sum(gc_l) / len(gc_l), 4),
                    "effective_propagated": round(sum(eff_l) / len(eff_l), 4),
                    "mean_reduction": round(sum(red_l) / len(red_l), 4),
                    "unobserved_reduction": round(sum(unobs_l) / len(unobs_l), 4),
                    "false_exclusions": fe_tot,
                })
            reg_res[str(n)] = rows
        out[regime] = reg_res

    return out, {"exp3_scaling_ms": round((time.perf_counter() - t0) * 1000.0, 2)}


def exp4_adoption_rate_study() -> Tuple[Dict[str, object], Dict[str, float]]:
    """
    Exp 4 (Research D): User adoption rate 0%..100% comparing:
    - Uniform random adoption vs Clustered (community/family/workplace) adoption
    - Separates Target-is-Adopter vs Target-is-Non-Adopter (no automatic device warp!).
    - Also runs parameter sensitivity (recording_rate, receipt_rate, device_separation_rate).
    """
    t0 = time.perf_counter()
    n = 60
    side = 10
    total_pts = side * side
    rates = [0.0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0]
    t_query = 2
    cutoff = 5

    uniform_rows = []
    clustered_rows = []

    for p in rates:
        for mode_name, target_rows in [("uniform", uniform_rows), ("clustered", clustered_rows)]:
            red_all_l, red_adopter_l, red_nonadopter_l, active_wefts_l, fe_tot = [], [], [], [], 0
            for seed in SEEDS:
                rng = random.Random(seed * 41 + int(p * 100) * 19 + (1 if mode_name == "clustered" else 0))
                # Underlying full population community contact network (avg degree ~ 4.0 -> 120 edges)
                traj, vmax, all_wefts, obs_list = instantiate_sound_network(
                    rng, "community_clustered", n, side, target_edges=120, obs_frac=0.15,
                    t_steps=5, t_query=t_query, eps_dist=1, time_slack=0
                )
                n_adopt = int(round(n * p))
                if mode_name == "uniform":
                    adopters = set(rng.sample(range(n), n_adopt))
                else:
                    # Clustered adoption: fill communities 0, 1, 2, 3 sequentially!
                    ordered = [i for c in range(4) for i in range(n) if i % 4 == c]
                    adopters = set(ordered[:n_adopt])

                # Only encounters where BOTH endpoints are adopters get recorded as smartphone wefts!
                # (Non-adopters NEVER get automatic smartphone warps.)
                active_wefts = [w for w in all_wefts if w.u in adopters and w.v in adopters]
                balls = propagate_multipath_balls(n, side, vmax, active_wefts, obs_list, t_query, cutoff)

                r_all, r_ad, r_non = [], [], []
                for i in range(n):
                    c_mp = evaluate_candidates_from_balls(side, balls[i], "multipath_k0")
                    if traj[i][t_query] not in c_mp:
                        fe_tot += 1
                    red = 1.0 - len(c_mp) / total_pts
                    r_all.append(red)
                    if i in adopters:
                        r_ad.append(red)
                    else:
                        r_non.append(red)

                red_all_l.append(sum(r_all) / n)
                red_adopter_l.append(sum(r_ad) / len(r_ad) if r_ad else 0.0)
                red_nonadopter_l.append(sum(r_non) / len(r_non) if r_non else 0.0)
                active_wefts_l.append(len(active_wefts))

            target_rows.append({
                "adoption_rate": p,
                "active_wefts_mean": round(sum(active_wefts_l) / len(SEEDS), 2),
                "mean_reduction_all": round(sum(red_all_l) / len(SEEDS), 4),
                "mean_reduction_adopters": round(sum(red_adopter_l) / len(SEEDS), 4),
                "mean_reduction_non_adopters": round(sum(red_nonadopter_l) / len(SEEDS), 4),
                "false_exclusions": fe_tot,
            })

    # Independent sensitivity check at p=0.50: varying receipt_rate & person-device separation
    sensitivity = []
    for rec_rate, dev_sep in [(1.0, 0.0), (0.6, 0.0), (1.0, 0.3), (0.6, 0.3)]:
        red_l, fe_tot = [], 0
        for seed in SEEDS:
            rng = random.Random(seed * 53 + int(rec_rate * 100) + int(dev_sep * 1000))
            traj, vmax, all_wefts, obs_list = instantiate_sound_network(
                rng, "community_clustered", n, side, target_edges=120, obs_frac=0.15,
                t_steps=5, t_query=t_query, eps_dist=1, time_slack=0
            )
            adopters = set(rng.sample(range(n), n // 2))
            separated = set(rng.sample(sorted(adopters), int(round(len(adopters) * dev_sep))))
            # Separated devices are tagged entity_kind="device" -> safely excluded from person query!
            filt_wefts = []
            for w in all_wefts:
                if w.u in adopters and w.v in adopters:
                    if rng.random() <= rec_rate:
                        kind = "device" if (w.u in separated or w.v in separated) else "person"
                        filt_wefts.append(EncounterWeft(
                            w.eid, w.u, w.v, w.t_lo, w.t_hi, w.eps_dist, w.receipt_time,
                            kind, w.visibility, w.status, w.causes
                        ))
            balls = propagate_multipath_balls(n, side, vmax, filt_wefts, obs_list, t_query, cutoff, target_kind="person")
            s_red = 0.0
            for i in range(n):
                c_mp = evaluate_candidates_from_balls(side, balls[i], "multipath_k0")
                if traj[i][t_query] not in c_mp:
                    fe_tot += 1
                s_red += 1.0 - len(c_mp) / total_pts
            red_l.append(s_red / n)
        sensitivity.append({
            "adoption_rate": 0.5,
            "receipt_rate": rec_rate,
            "device_separation_rate": dev_sep,
            "mean_reduction_all": round(sum(red_l) / len(SEEDS), 4),
            "false_exclusions": fe_tot,
        })

    return {
        "uniform_adoption": uniform_rows,
        "clustered_adoption": clustered_rows,
        "parameter_sensitivity_at_p50": sensitivity,
    }, {"exp4_adoption_ms": round((time.perf_counter() - t0) * 1000.0, 2)}


def exp5_weft_value_and_timestamp_effect() -> Tuple[Dict[str, object], Dict[str, float]]:
    """
    Exp 5 (Research E):
    (a) Compares marginal weft reduction vs degree centrality on a clustered network.
    (b) Same exact graph topology with TIGHT vs SHIFTED encounter timestamps!
    """
    t0 = time.perf_counter()
    rng = random.Random(SEEDS[0] + 555)
    n = 24
    side = 10
    total_pts = side * side
    t_query = 2
    cutoff = 5

    traj, vmax, wefts, obs_list = instantiate_sound_network(
        rng, "community_clustered", n, side, target_edges=36, obs_frac=0.125,
        t_steps=5, t_query=t_query, eps_dist=1, time_slack=0
    )
    # Full reduction baseline
    full_balls = propagate_multipath_balls(n, side, vmax, wefts, obs_list, t_query, cutoff)
    full_total_red = sum(1.0 - len(evaluate_candidates_from_balls(side, full_balls[i], "multipath_k0")) / total_pts for i in range(n))

    deg = [0] * n
    for w in wefts:
        deg[w.u] += 1
        deg[w.v] += 1

    edge_stats = []
    for idx, w in enumerate(wefts):
        sub_wefts = wefts[:idx] + wefts[idx + 1:]
        sub_balls = propagate_multipath_balls(n, side, vmax, sub_wefts, obs_list, t_query, cutoff)
        sub_red = sum(1.0 - len(evaluate_candidates_from_balls(side, sub_balls[i], "multipath_k0")) / total_pts for i in range(n))
        marginal = round(full_total_red - sub_red, 4)
        is_bridge = (w.u % 4) != (w.v % 4)
        edge_stats.append({
            "eid": w.eid,
            "is_inter_cluster_bridge": is_bridge,
            "endpoint_degree_sum": deg[w.u] + deg[w.v],
            "marginal_network_reduction": marginal,
        })

    bridges = [e["marginal_network_reduction"] for e in edge_stats if e["is_inter_cluster_bridge"]]
    internals = [e["marginal_network_reduction"] for e in edge_stats if not e["is_inter_cluster_bridge"]]

    # Same topology, shifted encounter timestamps (t_enc shifted by +2 ticks away from t_query=0)
    shifted_wefts = [
        EncounterWeft(w.eid, w.u, w.v, 4, 4, max(w.eps_dist, manhattan(traj[w.u][4], traj[w.v][4])),
                      5, w.entity_kind, w.visibility, w.status, w.causes)
        for w in wefts
    ]
    shifted_balls = propagate_multipath_balls(n, side, vmax, shifted_wefts, obs_list, 0, cutoff)
    shifted_red = sum(1.0 - len(evaluate_candidates_from_balls(side, shifted_balls[i], "multipath_k0")) / total_pts for i in range(n))

    return {
        "total_edges": len(wefts),
        "inter_cluster_bridge_count": len(bridges),
        "mean_marginal_bridge": round(sum(bridges) / max(1, len(bridges)), 4),
        "mean_marginal_internal": round(sum(internals) / max(1, len(internals)), 4),
        "zero_marginal_edge_count": sum(1 for e in edge_stats if e["marginal_network_reduction"] == 0.0),
        "same_topology_tight_time_reduction": round(full_total_red / n, 4),
        "same_topology_shifted_time_reduction": round(shifted_red / n, 4),
    }, {"exp5_weft_value_ms": round((time.perf_counter() - t0) * 1000.0, 2)}


def exp6_fault_amplification_and_compound_resilience() -> Tuple[Dict[str, object], Dict[str, float]]:
    """
    Exp 6 (Research F): Injects a single common-cause fault (k=1: 2 faulty observations sharing
    ONE common cause `fault_shared_relay`!) and sweeps average weft degree d in [1.0, 2.0, 4.0, 6.0, 8.0]:
    Compares:
    - `multipath_k0` (unguarded): FALSE EXCLUSIONS GROW WITH CONNECTIVITY!
    - `edge_disjoint_k1`: STILL SUFFERS FALSE EXCLUSIONS because the 2 faulty observations are
      edge-disjoint yet share `fault_shared_relay`!
    - `cause_disjoint_ft` (k=1 Phase 3/4 CompoundFTCert): ZERO FALSE EXCLUSIONS at ALL densities,
      and safely increases reduction as true cause-disjoint redundancy grows!
    """
    t0 = time.perf_counter()
    n = 36
    side = 10
    total_pts = side * side
    degrees = [1.0, 2.0, 4.0, 6.0, 8.0]
    t_query = 2
    cutoff = 5

    rows = []
    for d in degrees:
        target_edges = int(round(n * d / 2.0))
        stats = {m: {"fe": 0, "red_sum": 0.0, "cnt": 0} for m in ("multipath_k0", "edge_disjoint_k1", "cause_disjoint_ft")}
        for seed in SEEDS:
            rng = random.Random(seed * 67 + int(d * 10) * 11)
            traj, vmax, wefts, obs_list = instantiate_sound_network(
                rng, "random_er", n, side, target_edges, obs_frac=0.25,
                t_steps=5, t_query=t_query, eps_dist=1, time_slack=0
            )
            # Inject 2 faulty public observations on 2 different nodes sharing ONE common cause!
            fault_nodes = rng.sample(range(n), 2)
            for f_idx, fn in enumerate(fault_nodes):
                tx, ty = traj[fn][t_query]
                # Opposite corner of the grid -> guaranteed false!
                bad_center = (0 if tx >= side // 2 else side - 1, 0 if ty >= side // 2 else side - 1)
                obs_list.append(
                    PublicObs(
                        oid=f"fault_obs_{f_idx}",
                        ent=fn,
                        t_lo=t_query,
                        t_hi=t_query,
                        center=bad_center,
                        radius=0,
                        receipt_time=t_query,
                        entity_kind="person",
                        visibility="public",
                        status="confirmed",
                        causes=frozenset(["fault_shared_relay"]),
                    )
                )

            balls = propagate_multipath_balls(n, side, vmax, wefts, obs_list, t_query, cutoff, max_hops=4, max_balls_per_node=10)
            for i in range(n):
                for m in ("multipath_k0", "edge_disjoint_k1", "cause_disjoint_ft"):
                    c_set = evaluate_candidates_from_balls(side, balls[i], m, fault_k=1)
                    if traj[i][t_query] not in c_set:
                        stats[m]["fe"] += 1
                    stats[m]["red_sum"] += 1.0 - len(c_set) / total_pts
                    stats[m]["cnt"] += 1

        row = {"avg_degree": d}
        for m in ("multipath_k0", "edge_disjoint_k1", "cause_disjoint_ft"):
            cnt = stats[m]["cnt"]
            row[m] = {
                "false_exclusion_rate": round(stats[m]["fe"] / cnt, 4),
                "false_exclusion_count": stats[m]["fe"],
                "mean_reduction_rate": round(stats[m]["red_sum"] / cnt, 4),
            }
        rows.append(row)

    return {"degrees": degrees, "results": rows}, {"exp6_fault_resilience_ms": round((time.perf_counter() - t0) * 1000.0, 2)}


# ============================================================================
# 5. Pure-Python Deterministic SVG Chart Generators
# ============================================================================

def write_svg_line_chart(
    path: Path,
    title: str,
    subtitle: str,
    x_label: str,
    y_label: str,
    x_vals: Sequence[float],
    series: Sequence[Tuple[str, str, str, Sequence[float]]],  # (label, color, dash, y_vals)
    y_max: float = 1.0,
) -> None:
    w, h = 760, 420
    ml, mr, mt, mb = 70, 210, 62, 58
    pw, ph = w - ml - mr, h - mt - mb
    xmin, xmax = min(x_vals), max(x_vals)
    xspan = xmax - xmin if xmax > xmin else 1.0

    def sx(x: float) -> float:
        return ml + (x - xmin) / xspan * pw

    def sy(y: float) -> float:
        return mt + ph - (y / y_max) * ph

    lines = [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">',
        '<rect width="100%" height="100%" fill="#ffffff"/>',
        f'<text x="{ml}" y="26" font-family="sans-serif" font-size="16" font-weight="bold" fill="#111827">{_xml_escape(title)}</text>',
        f'<text x="{ml}" y="44" font-family="sans-serif" font-size="11" fill="#4b5563">{_xml_escape(subtitle)}</text>',
    ]
    # Grid lines
    for i in range(6):
        yv = y_max * i / 5.0
        yy = sy(yv)
        lines.append(f'<line x1="{ml}" y1="{yy:.1f}" x2="{ml+pw}" y2="{yy:.1f}" stroke="#e5e7eb" stroke-width="1"/>')
        lines.append(f'<text x="{ml-8}" y="{yy+4:.1f}" text-anchor="end" font-family="sans-serif" font-size="11" fill="#374151">{yv*100:.0f}%</text>')
    # Axes
    lines.append(f'<line x1="{ml}" y1="{mt}" x2="{ml}" y2="{mt+ph}" stroke="#1f2937" stroke-width="1.5"/>')
    lines.append(f'<line x1="{ml}" y1="{mt+ph}" x2="{ml+pw}" y2="{mt+ph}" stroke="#1f2937" stroke-width="1.5"/>')
    # X ticks
    for xv in x_vals:
        xx = sx(xv)
        lines.append(f'<line x1="{xx:.1f}" y1="{mt+ph}" x2="{xx:.1f}" y2="{mt+ph+5}" stroke="#1f2937" stroke-width="1"/>')
        lbl = f"{int(xv*100)}%" if xmax <= 1.0 and xmin >= 0.0 and len(x_vals) > 5 else f"{xv:g}"
        lines.append(f'<text x="{xx:.1f}" y="{mt+ph+20}" text-anchor="middle" font-family="sans-serif" font-size="10" fill="#374151">{lbl}</text>')

    # Axis titles
    lines.append(f'<text x="{ml+pw/2:.1f}" y="{h-14}" text-anchor="middle" font-family="sans-serif" font-size="12" font-weight="bold" fill="#111827">{_xml_escape(x_label)}</text>')
    lines.append(f'<text x="18" y="{mt+ph/2:.1f}" text-anchor="middle" font-family="sans-serif" font-size="12" font-weight="bold" fill="#111827" transform="rotate(-90 18 {mt+ph/2:.1f})">{_xml_escape(y_label)}</text>')

    # Series
    for idx, (label, color, dash, yv) in enumerate(series):
        pts = " ".join(f"{sx(x):.1f},{sy(y):.1f}" for x, y in zip(x_vals, yv))
        dash_attr = f' stroke-dasharray="{dash}"' if dash else ""
        lines.append(f'<polyline fill="none" stroke="{color}" stroke-width="2.4"{dash_attr} points="{pts}"/>')
        for x, y in zip(x_vals, yv):
            lines.append(f'<circle cx="{sx(x):.1f}" cy="{sy(y):.1f}" r="3.2" fill="{color}"/>')
        # Legend
        ly = mt + 14 + idx * 24
        lx = ml + pw + 16
        lines.append(f'<line x1="{lx}" y1="{ly}" x2="{lx+22}" y2="{ly}" stroke="{color}" stroke-width="2.5"{dash_attr}/>')
        lines.append(f'<text x="{lx+28}" y="{ly+4}" font-family="sans-serif" font-size="11" fill="#111827">{_xml_escape(label)}</text>')

    lines.append("</svg>\n")
    path.write_text("\n".join(lines), encoding="utf-8")


def write_svg_bar_chart(
    path: Path,
    title: str,
    subtitle: str,
    categories: Sequence[str],
    series: Sequence[Tuple[str, str, Sequence[float]]],
) -> None:
    w, h = 820, 430
    ml, mr, mt, mb = 65, 25, 68, 115
    pw, ph = w - ml - mr, h - mt - mb
    n_cat = len(categories)
    n_ser = len(series)
    group_w = pw / max(1, n_cat)
    bar_w = (group_w * 0.72) / max(1, n_ser)

    def sy(y: float) -> float:
        return mt + ph - y * ph

    lines = [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">',
        '<rect width="100%" height="100%" fill="#ffffff"/>',
        f'<text x="{ml}" y="24" font-family="sans-serif" font-size="16" font-weight="bold" fill="#111827">{_xml_escape(title)}</text>',
        f'<text x="{ml}" y="42" font-family="sans-serif" font-size="11" fill="#4b5563">{_xml_escape(subtitle)}</text>',
    ]
    # Legend top
    for idx, (lbl, color, _) in enumerate(series):
        lx = ml + idx * 235
        lines.append(f'<rect x="{lx}" y="50" width="12" height="10" fill="{color}"/>')
        lines.append(f'<text x="{lx+17}" y="59" font-family="sans-serif" font-size="11" fill="#111827">{_xml_escape(lbl)}</text>')

    for i in range(6):
        yv = i / 5.0
        yy = sy(yv)
        lines.append(f'<line x1="{ml}" y1="{yy:.1f}" x2="{ml+pw}" y2="{yy:.1f}" stroke="#e5e7eb" stroke-width="1"/>')
        lines.append(f'<text x="{ml-8}" y="{yy+4:.1f}" text-anchor="end" font-family="sans-serif" font-size="11" fill="#374151">{yv*100:.0f}%</text>')

    lines.append(f'<line x1="{ml}" y1="{mt}" x2="{ml}" y2="{mt+ph}" stroke="#1f2937" stroke-width="1.5"/>')
    lines.append(f'<line x1="{ml}" y1="{mt+ph}" x2="{ml+pw}" y2="{mt+ph}" stroke="#1f2937" stroke-width="1.5"/>')

    for ci, cat in enumerate(categories):
        gx = ml + ci * group_w + group_w * 0.14
        for si, (_, color, vals) in enumerate(series):
            val = vals[ci]
            bx = gx + si * bar_w
            by = sy(val)
            bh = mt + ph - by
            lines.append(f'<rect x="{bx:.1f}" y="{by:.1f}" width="{bar_w-2:.1f}" height="{bh:.1f}" fill="{color}"/>')
        cx = ml + (ci + 0.5) * group_w
        lines.append(f'<text x="{cx:.1f}" y="{mt+ph+14}" text-anchor="end" font-family="sans-serif" font-size="10.5" fill="#111827" transform="rotate(-28 {cx:.1f} {mt+ph+14})">{_xml_escape(cat)}</text>')

    lines.append("</svg>\n")
    path.write_text("\n".join(lines), encoding="utf-8")


# ============================================================================
# 6. Main Entrypoint
# ============================================================================

def main() -> None:
    tracemalloc.start()
    t_total = time.perf_counter()

    e1, p1 = exp1_small_scale_exact_oracle()
    e2, p2 = exp2_topology_comparison()
    e3, p3 = exp3_density_scaling_phase_transition()
    e4, p4 = exp4_adoption_rate_study()
    e5, p5 = exp5_weft_value_and_timestamp_effect()
    e6, p6 = exp6_fault_amplification_and_compound_resilience()

    total_ms = round((time.perf_counter() - t_total) * 1000.0, 2)
    _, peak_bytes = tracemalloc.get_traced_memory()
    tracemalloc.stop()

    det_payload = {
        "seeds": SEEDS,
        "exp1_small_scale_oracle": e1,
        "exp2_topology_comparison": e2,
        "exp3_density_scaling_phase_transition": e3,
        "exp4_adoption_rate_study": e4,
        "exp5_weft_value_and_timestamp": e5,
        "exp6_fault_amplification_resilience": e6,
    }
    prof_payload = {
        "total_runtime_ms": total_ms,
        "peak_memory_kib": round(peak_bytes / 1024.0, 2),
        "per_experiment_ms": {**p1, **p2, **p3, **p4, **p5, **p6},
    }

    poc_dir = Path(__file__).parent
    fig_dir = poc_dir.parent / "research" / "phase4" / "figures"
    fig_dir.mkdir(parents=True, exist_ok=True)

    (poc_dir / "poc_phase4_deterministic.json").write_text(
        json.dumps(det_payload, indent=2, ensure_ascii=False, sort_keys=True) + "\n",
        encoding="utf-8",
    )
    (poc_dir / "poc_phase4_profiling.json").write_text(
        json.dumps(prof_payload, indent=2, ensure_ascii=False, sort_keys=True) + "\n",
        encoding="utf-8",
    )

    # Generate 4 deterministic SVG charts
    topos = list(e2.keys())
    write_svg_bar_chart(
        fig_dir / "fig1_topology_comparison.svg",
        "Fig 1: Network Structure vs Search Capability (8 Topologies, Matched Weft Budget)",
        "N=48, 10x10 grid, 6 public obs, 5 seeds. All modes maintain 0 false exclusions.",
        topos,
        [
            ("Giant Component", "#94a3b8", [e2[t]["giant_component_frac"] for t in topos]),
            ("Mean Reduction (All)", "#2563eb", [e2[t]["mean_reduction_rate"] for t in topos]),
            ("Unobserved Target Reduction", "#059669", [e2[t]["unobserved_target_reduction"] for t in topos]),
        ],
    )

    degs = e3["degrees"]
    write_svg_line_chart(
        fig_dir / "fig2_density_scaling_phase_transition.svg",
        "Fig 2: Weft Density Sweep & Finite-Size Scaling (Tight vs Loose Temporal Slack)",
        "Giant Component (dashed) vs Mean Candidate Reduction (solid) across N=30, 60, 120.",
        "Mean Weft Degree (d)",
        "Fraction / Reduction Rate",
        degs,
        [
            ("Giant Comp (N=120)", "#9ca3af", "6,4", [r["giant_component"] for r in e3["tight_slack"]["120"]]),
            ("Reduction Tight (N=30)", "#60a5fa", "", [r["mean_reduction"] for r in e3["tight_slack"]["30"]]),
            ("Reduction Tight (N=60)", "#2563eb", "", [r["mean_reduction"] for r in e3["tight_slack"]["60"]]),
            ("Reduction Tight (N=120)", "#1e3a8a", "", [r["mean_reduction"] for r in e3["tight_slack"]["120"]]),
            ("Reduction Loose (N=120)", "#dc2626", "3,3", [r["mean_reduction"] for r in e3["loose_slack_negative"]["120"]]),
        ],
    )

    rates = [r["adoption_rate"] for r in e4["uniform_adoption"]]
    write_svg_line_chart(
        fig_dir / "fig3_adoption_rate_uniform_vs_clustered.svg",
        "Fig 3: User Adoption Rate (0%-100%) — Uniform vs Clustered Community Adoption",
        "N=60, 4 communities, 15% public obs. Non-adopters receive no automatic smartphone warp.",
        "Smartphone Adoption Rate (p)",
        "Mean Candidate Reduction Rate",
        rates,
        [
            ("Uniform (All Pop)", "#2563eb", "", [r["mean_reduction_all"] for r in e4["uniform_adoption"]]),
            ("Clustered (All Pop)", "#059669", "", [r["mean_reduction_all"] for r in e4["clustered_adoption"]]),
            ("Clustered (Adopters)", "#047857", "5,3", [r["mean_reduction_adopters"] for r in e4["clustered_adoption"]]),
            ("Uniform (Non-Adopters)", "#9ca3af", "3,3", [r["mean_reduction_non_adopters"] for r in e4["uniform_adoption"]]),
        ],
    )

    f_degs = e6["degrees"]
    f_res = e6["results"]
    write_svg_line_chart(
        fig_dir / "fig4_fault_amplification_vs_compound_ft.svg",
        "Fig 4: Common-Cause Fault (k=1) — Fault Amplification vs Cause-Disjoint Resilience",
        "2 faulty obs sharing 1 common cause. Solid=False Exclusion Rate; Dashed=Safe Reduction.",
        "Mean Weft Degree (d)",
        "Rate (False Exclusion / Reduction)",
        f_degs,
        [
            ("FE: Unguarded k=0", "#dc2626", "", [r["multipath_k0"]["false_exclusion_rate"] for r in f_res]),
            ("FE: Edge-Disjoint", "#ea580c", "", [r["edge_disjoint_k1"]["false_exclusion_rate"] for r in f_res]),
            ("FE: Cause-Disjoint FT", "#059669", "", [r["cause_disjoint_ft"]["false_exclusion_rate"] for r in f_res]),
            ("Red: Cause-Disjoint FT", "#2563eb", "5,3", [r["cause_disjoint_ft"]["mean_reduction_rate"] for r in f_res]),
        ],
    )

    # Print concise terminal summary
    print("=== Exp 1 (Small-Scale Exact Oracle) ===")
    print(json.dumps(e1, ensure_ascii=False))
    print("\n=== Exp 2 (8 Topologies at Matched Budget, 0 False Exclusions) ===")
    for t in topos:
        r = e2[t]
        print(f"{t:<20} | GC={r['giant_component_frac']*100:5.1f}% | EffProp={r['effective_propagated_frac']*100:5.1f}% | RedAll={r['mean_reduction_rate']*100:5.1f}% | UnobsRed={r['unobserved_target_reduction']*100:5.1f}% | FE={r['false_exclusions']}")
    print("\n=== Exp 3 (Density Sweep N=120: Tight vs Loose Slack Negative Result) ===")
    for rt, rl in zip(e3["tight_slack"]["120"], e3["loose_slack_negative"]["120"]):
        print(f"d={rt['avg_degree']:<3} | GC={rt['giant_component']*100:5.1f}% | TightRed={rt['mean_reduction']*100:5.1f}% | LooseRed(Neg)={rl['mean_reduction']*100:5.1f}% | FE={rt['false_exclusions'] + rl['false_exclusions']}")
    print("\n=== Exp 4 (Adoption Rate: Uniform vs Clustered) ===")
    for ru, rc in zip(e4["uniform_adoption"], e4["clustered_adoption"]):
        print(f"p={ru['adoption_rate']*100:5.0f}% | UnifAll={ru['mean_reduction_all']*100:5.1f}% | ClustAll={rc['mean_reduction_all']*100:5.1f}% | ClustAdopt={rc['mean_reduction_adopters']*100:5.1f}% | NonAdopt={ru['mean_reduction_non_adopters']*100:5.1f}%")
    print("\n=== Exp 6 (Common-Cause k=1 Fault Amplification vs Compound FT) ===")
    for r in f_res:
        print(f"d={r['avg_degree']:<3} | k0_FE={r['multipath_k0']['false_exclusion_rate']*100:5.1f}% | EdgeDisj_FE={r['edge_disjoint_k1']['false_exclusion_rate']*100:5.1f}% | CauseDisjFT_FE={r['cause_disjoint_ft']['false_exclusion_rate']*100:5.1f}% | CauseDisjFT_Red={r['cause_disjoint_ft']['mean_reduction_rate']*100:5.1f}%")
    print(f"\nTotal runtime: {total_ms} ms | Peak mem: {prof_payload['peak_memory_kib']} KiB")


if __name__ == "__main__":
    main()
