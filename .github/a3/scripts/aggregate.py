#!/usr/bin/env python3
"""P5 remeasurement aggregation (identical definitions to P2).

Reads results/<variant>/runs.csv for all 27 variants and produces:
- cell_summary.csv : one row per variant x scenario x strategy
- cell_gate.csv    : one row per variant with safety/effect/info gate inputs
- info_pairs.csv   : per-seed judgment-change detail for weft scenarios
- summary.json     : headline numbers incl. the pre-registered middle-cell check

Gate strategies (fixed before the sweep; see RUN_RECORD.md):
  evidence strategies = all except the two naive baselines
  (last-confirmed-only, voluntary-reachability), which falsely exclude by
  design at baseline and are reported but not gated.
"""
import csv, json, os, sys
from collections import defaultdict

BASE = os.environ.get("FOOTPRINT_P5_BASE", os.path.expanduser("~/workspace/footprint/p5-remeasurement"))
RESULTS = os.path.join(BASE, "results")
OUT = os.path.join(BASE, "aggregation")
os.makedirs(OUT, exist_ok=True)

NAIVE = {"last-confirmed-only", "voluntary-reachability"}
WEFT_PAIRS = [
    ("s3-cross-thread-encounter", "cross-thread-constrained", "own-evidence-constrained"),
    ("s4-multi-weft-tracing", "multi-weft-tracing", "own-evidence-constrained"),
]

def b(v):
    return v == "true"

def f(v):
    try:
        return float(v)
    except (TypeError, ValueError):
        return None

variants = sorted(d for d in os.listdir(RESULTS)
                  if os.path.isdir(os.path.join(RESULTS, d)))
cell_rows = []
gate_rows = []
info_rows = []
all_runs = {}  # (variant, scenario, seed, strategy) -> row

for variant in variants:
    path = os.path.join(RESULTS, variant, "runs.csv")
    with open(path, newline="") as fh:
        rows = list(csv.DictReader(fh))
    for r in rows:
        all_runs[(variant, r["scenario_id"], int(r["seed"]), r["strategy_id"])] = r
    groups = defaultdict(list)
    for r in rows:
        groups[(r["scenario_id"], r["strategy_id"])].append(r)
    for (scen, strat), rs in sorted(groups.items()):
        fe = [b(r["false_exclusion_value"]) for r in rs if b(r["false_exclusion_available"])]
        efe = [b(r["explicit_false_exclusion_value"]) for r in rs if b(r["explicit_false_exclusion_available"])]
        red = [f(r["search_space_reduction_value"]) for r in rs if b(r["search_space_reduction_available"])]
        red = [x for x in red if x is not None]
        cand = [f(r["candidate_region_count_value"]) for r in rs if b(r["candidate_region_count_available"])]
        cand = [x for x in cand if x is not None]
        viol = sum(1 for r in rs if b(r["device_only_promotion_violation_available"]) and b(r["device_only_promotion_violation_value"]))
        states = defaultdict(int)
        for r in rs:
            states[r["evidence_boundary_state"]] += 1
        cell_rows.append({
            "variant": variant, "scenario_id": scen, "strategy_id": strat,
            "gate_strategy": strat not in NAIVE,
            "runs": len(rs),
            "false_exclusion_count": sum(fe), "false_exclusion_available": len(fe),
            "false_exclusion_rate": (sum(fe) / len(fe)) if fe else "",
            "explicit_false_exclusion_count": sum(efe),
            "reduction_mean": (sum(red) / len(red)) if red else "",
            "reduction_runs_over_0": sum(1 for x in red if x > 0),
            "reduction_available": len(red),
            "reduction_case_fraction": (sum(1 for x in red if x > 0) / len(red)) if red else "",
            "candidate_count_mean": (sum(cand) / len(cand)) if cand else "",
            "device_only_promotion_violations": viol,
            "evidence_states": "|".join(f"{k}={v}" for k, v in sorted(states.items())),
        })

    # cell-level gate inputs: gate strategies only, pooled across scenarios
    grows = [r for r in rows if r["strategy_id"] not in NAIVE]
    fe_any = [(r["scenario_id"], r["strategy_id"], int(r["seed"]))
              for r in grows if b(r["false_exclusion_available"]) and b(r["false_exclusion_value"])]
    efe_any = [(r["scenario_id"], r["strategy_id"], int(r["seed"]))
               for r in grows if b(r["explicit_false_exclusion_available"]) and b(r["explicit_false_exclusion_value"])]
    red = [f(r["search_space_reduction_value"]) for r in grows if b(r["search_space_reduction_available"])]
    red = [x for x in red if x is not None]
    gate_rows.append({
        "variant": variant,
        "gate_runs": len(grows),
        "gate_false_exclusion_count": len(fe_any),
        "gate_false_exclusion_detail": ";".join(f"{s}/{t}/seed{z}" for s, t, z in fe_any),
        "gate_explicit_false_exclusion_count": len(efe_any),
        "gate_explicit_false_exclusion_detail": ";".join(f"{s}/{t}/seed{z}" for s, t, z in efe_any),
        "gate_reduction_mean": (sum(red) / len(red)) if red else "",
        "gate_reduction_case_fraction": (sum(1 for x in red if x > 0) / len(red)) if red else "",
        "gate_reduction_available": len(red),
    })

# info metric: paired judgment change (weft strategy vs own-evidence baseline)
info_summary = {}
for scen, weft, own in WEFT_PAIRS:
    for variant in variants:
        changed = 0
        total = 0
        for seed in range(20):
            a = all_runs.get((variant, scen, seed, weft))
            c = all_runs.get((variant, scen, seed, own))
            if a is None or c is None:
                continue
            total += 1
            cand_diff = a["candidate_regions"] != c["candidate_regions"]
            cont_diff = a["ground_truth_containment_value"] != c["ground_truth_containment_value"]
            if cand_diff or cont_diff:
                changed += 1
            info_rows.append({
                "variant": variant, "scenario_id": scen, "seed": seed,
                "candidate_set_changed": cand_diff, "containment_changed": cont_diff,
                "judgment_changed": cand_diff or cont_diff,
            })
        info_summary.setdefault(scen, {})[variant] = {
            "changed": changed, "total": total,
            "fraction": (changed / total) if total else None,
        }

def write_csv(name, rows, fields):
    with open(os.path.join(OUT, name), "w", newline="") as fh:
        w = csv.DictWriter(fh, fieldnames=fields)
        w.writeheader()
        for r in rows:
            w.writerow({k: r.get(k, "") for k in fields})

write_csv("cell_summary.csv", cell_rows, list(cell_rows[0].keys()))
write_csv("cell_gate.csv", gate_rows, list(gate_rows[0].keys()))
write_csv("info_pairs.csv", info_rows, list(info_rows[0].keys()))

MID = "drop0.5_delay1-2_sep0.5"
mid_gate = next(g for g in gate_rows if g["variant"] == MID)
mid_info = {scen: info_summary[scen][MID] for scen, _, _ in WEFT_PAIRS if MID in info_summary.get(scen, {})}
summary = {
    "variants_completed": len(variants),
    "total_strategy_runs": sum(160 * 7 for _ in variants),
    "danger_cells": [g["variant"] for g in gate_rows if g["gate_false_exclusion_count"] > 0],
    "middle_cell": MID,
    "middle_cell_gate": mid_gate,
    "middle_cell_info": mid_info,
    "preregistered_floor": {
        "mean_reduction_at_least_0.20": (mid_gate["gate_reduction_mean"] != "" and mid_gate["gate_reduction_mean"] >= 0.20),
        "info_judgment_change_at_least_0.10_any_weft_scenario": any(
            (v["fraction"] is not None and v["fraction"] >= 0.10) for v in mid_info.values()),
        "false_exclusion_zero_in_middle_cell": mid_gate["gate_false_exclusion_count"] == 0,
    },
}
with open(os.path.join(OUT, "summary.json"), "w") as fh:
    json.dump(summary, fh, indent=2, ensure_ascii=False)
print(json.dumps(summary, indent=2, ensure_ascii=False))
