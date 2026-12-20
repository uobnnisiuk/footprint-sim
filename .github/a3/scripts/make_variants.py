import json, os

SRC = os.environ.get("FOOTPRINT_SCENARIOS", os.path.expanduser("~/workspace/footprint/repo/scenarios"))
DST = os.environ.get("FOOTPRINT_VARIANTS", os.path.expanduser("~/workspace/footprint/p2-sweep/variants"))

DROPS = [0.0, 0.5, 1.0]
DELAYS = [(0, 0), (1, 2), (2, 4)]
SEPS = [0.2, 0.5, 0.8]

def exempt_evidence_types(data):
    """Rule R: observations that are recorded sources of past-state constraints
    must stay deterministically materialized (ScenarioValidator:
    ValidatePastStateRecordedSources). Mirror the validator's filter:
    sourceKind != crossThreadObservation, visibility public (null/publicEvidence),
    availableAtTick <= evidenceAvailabilityCutoff, and the evidence type must
    identify exactly one step."""
    ps = data.get("pastStateReconstruction")
    if not isinstance(ps, dict):
        return set()
    cutoff = ps.get("evidenceAvailabilityCutoff")
    keys = set()
    for c in ps.get("constraints", []):
        if c.get("sourceKind") == "crossThreadObservation":
            continue
        if c.get("visibility") not in (None, "publicEvidence"):
            continue
        if cutoff is not None and c.get("availableAtTick", 0) > cutoff:
            continue
        keys.add(c.get("sourceObservationKey"))
    counts = {}
    for step in data.get("steps", []):
        obs = step.get("observation")
        if isinstance(obs, dict):
            et = obs.get("evidenceType")
            counts[et] = counts.get(et, 0) + 1
    return {k for k in keys if counts.get(k) == 1}

def variant_name(drop, delay, sep):
    return f"drop{drop:g}_delay{delay[0]}-{delay[1]}_sep{sep:g}"

exempt_report = {}
count = 0
for drop in DROPS:
    for delay in DELAYS:
        for sep in SEPS:
            name = variant_name(drop, delay, sep)
            vdir = os.path.join(DST, name)
            for scen in sorted(os.listdir(SRC)):
                sdir = os.path.join(SRC, scen)
                if not os.path.isdir(sdir):
                    continue
                odir = os.path.join(vdir, scen)
                os.makedirs(odir, exist_ok=True)
                with open(os.path.join(sdir, "scenario.json")) as f:
                    data = json.load(f)
                exempt = exempt_evidence_types(data)
                if exempt:
                    exempt_report[data["id"]] = sorted(exempt)
                for step in data.get("steps", []):
                    obs = step.get("observation")
                    if isinstance(obs, dict) and obs.get("evidenceType") not in exempt:
                        obs["dropProbability"] = drop
                        obs["emissionProbability"] = 1.0
                        obs["minimumDelayTicks"] = delay[0]
                        obs["maximumDelayTicks"] = delay[1]
                hz = data.get("stochasticHazard")
                if isinstance(hz, dict) and "separationProbability" in hz:
                    hz["separationProbability"] = sep
                with open(os.path.join(odir, "scenario.json"), "w") as f:
                    json.dump(data, f, indent=2, ensure_ascii=False)
                    f.write("\n")
            count += 1
print("variants:", count)
print("rule-R exempt (structural invariants):", json.dumps(exempt_report, indent=1))
