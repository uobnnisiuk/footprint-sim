using FootprintSim.Evidence;
using FootprintSim.Hazards;
using FootprintSim.Model;
using FootprintSim.Interactions;
using FootprintSim.Interactions.CandidateWarps;

namespace FootprintSim.Inference;

public sealed record RescueContext
{
    public required string ScenarioId { get; init; }

    public required string TargetPersonId { get; init; }

    public required double NormalWalkingRadius { get; init; }

    public IReadOnlyList<RegionDefinition> PublicRegions { get; init; } = [];

    public IReadOnlyList<string> DeclaredHazardEnvelopeRegionIds { get; init; } = [];

    public PublicHazardEnvelope? PublicHazardEnvelope { get; init; }

    public IReadOnlyList<string> PublicDeviceIds { get; init; } = [];

    public PublicCandidateWarpDefinition? PublicCandidateWarp { get; init; }

    public PublicCausalTracingModel? PublicCausalTracingModel { get; init; }
}

public sealed record PublicCausalTracingModel
{
    public IReadOnlyList<PublicCandidateWarpStateDefinition> CandidateStates { get; init; } = [];
}

public sealed record PublicCandidateWarpDefinition
{
    public required InteractionTimeWindow HistoricalTimeWindow { get; init; }

    public required long AvailableAtTick { get; init; }

    public IReadOnlyList<string> HistoricalCandidateRegionIds { get; init; } = [];
}

public sealed record SearchZoneSummary
{
    public required string ScenarioId { get; init; }

    public required string TargetPersonId { get; init; }

    public required EvidenceState EvidenceState { get; init; }

    public Position? LastConfirmedPosition { get; init; }

    public Position? LastReportedPosition { get; init; }

    public EvidenceState? LastReportedPositionState { get; init; }

    public required double NormalWalkingRadius { get; init; }

    public IReadOnlyList<string> NormalMovementRegionIds { get; init; } = [];

    // Loop-1 (Stage A A2 correction loop, round 1): the outer-safe movement
    // set. It always contains NormalMovementRegionIds (the radius set, which
    // remains the preferred baseline) and widens it only: radius set union
    // the passable-connection reachability closure, union the region-anchor
    // contribution when the newest received observation carries only a
    // region id, or every public region when no anchor exists at all.
    public IReadOnlyList<string> OuterMovementRegionIds { get; init; } = [];

    // Region id of the newest received target observation that names a
    // region (with or without coordinates), or null when no received target
    // observation names a region. Never promoted to a coordinate.
    public string? RegionAnchorRegionId { get; init; }

    // True when the region anchor observation carries no coordinates, i.e.
    // the region anchor is doing work the located anchor cannot do.
    public bool RegionAnchorLacksPosition { get; init; }

    public IReadOnlyList<string> HazardTransportEnvelopeRegionIds { get; init; } = [];

    public bool HazardTransportExpandsSearchZone { get; init; }

    public IReadOnlyList<SearchPriorityZone> SearchPriorityZones { get; init; } = [];

    public IReadOnlyList<string> Notes { get; init; } = [];
}

public sealed record SearchPriorityZone
{
    public required int Priority { get; init; }

    public required string Basis { get; init; }

    public required EvidenceState EvidenceState { get; init; }

    public IReadOnlyList<string> RegionIds { get; init; } = [];
}

public interface IRescueInference
{
    SearchZoneSummary Infer(RescueContext context, ObservationSet evidence);
}

// Deliberately consumes only public map/context plus ObservationSet; no ground-truth type is accepted.
public sealed class BasicRescueInference : IRescueInference
{
    public SearchZoneSummary Infer(RescueContext context, ObservationSet evidence)
    {
        ArgumentNullException.ThrowIfNull(context);
        ArgumentNullException.ThrowIfNull(evidence);

        if (!string.Equals(context.ScenarioId, evidence.ScenarioId, StringComparison.Ordinal))
        {
            throw new ArgumentException("Rescue context and observation set belong to different scenarios.");
        }

        var relevant = evidence.Observations
            .Where(observation => observation.SubjectIds.Contains(
                context.TargetPersonId,
                StringComparer.Ordinal))
            .ToArray();
        var located = relevant
            .Where(observation => observation.ReportedPosition is not null)
            .OrderBy(observation => observation.ObservedTick)
            .ThenBy(observation => observation.AvailableTick)
            .ThenBy(observation => observation.ObservationId, StringComparer.Ordinal)
            .ToArray();
        var confirmed = located
            .Where(observation => observation.State == EvidenceState.Confirmed)
            .LastOrDefault();
        var lastReported = located.LastOrDefault();

        var state = DetermineState(evidence, relevant);
        var anchor = confirmed?.ReportedPosition ?? lastReported?.ReportedPosition;
        var normalRegions = anchor is null
            ? []
            : context.PublicRegions
                .Where(region => region.Passability > 0 &&
                    region.Center.PlanarDistanceTo(anchor) <= context.NormalWalkingRadius)
                .Select(region => region.Id)
                .OrderBy(id => id, StringComparer.Ordinal)
                .ToArray();
        // Region anchor (loop-1 item (2)): the newest received target
        // observation that names a region, whether or not it carries
        // coordinates. It only ever adds candidates; it never replaces the
        // located anchor's set and is never promoted to a coordinate.
        var regionAnchor = relevant
            .Where(observation => observation.ReportedRegionId is not null)
            .OrderBy(observation => observation.ObservedTick)
            .ThenBy(observation => observation.AvailableTick)
            .ThenBy(observation => observation.ObservationId, StringComparer.Ordinal)
            .LastOrDefault();
        // FP-10 v5, change 1: the priority-zone first place is the full set
        // of target observations that name a region at the maximum
        // ObservedTick. AvailableTick and ObservationId never decide set
        // membership (they are not evidence about which report is right).
        var namedLatest = LatestObservedSet(relevant
            .Where(observation => observation.ReportedRegionId is not null)
            .ToArray());
        var firstRegions = DistinctRegions(
            namedLatest,
            observation => observation.ReportedRegionId!);
        // FP-10 v5, change 2: two or more distinct regions in the set make
        // the zone Conflicting regardless of state tags; a single region
        // uses the same aggregation rule as DetermineState.
        var firstState = firstRegions.Length >= 2
            ? EvidenceState.Conflicting
            : AggregateState(namedLatest);
        // FP-10 v5, change 3: the second place is built from the full set
        // of located target observations at the maximum ObservedTick,
        // keeping only regions absent from the first-place set, ordered by
        // region id. Its state follows reading F: it is judged on the full
        // located latest set (including regions that overlap the first
        // place), never on the remainder alone.
        var locatedLatest = LatestObservedSet(located);
        var locatedRegions = DistinctRegions(
            locatedLatest,
            observation => observation.ReportedRegionId ?? observation.ReportedPosition!.RegionId);
        var secondRegions = locatedRegions
            .Except(firstRegions, StringComparer.Ordinal)
            .OrderBy(id => id, StringComparer.Ordinal)
            .ToArray();
        var secondState = locatedRegions.Length >= 2
            ? EvidenceState.Conflicting
            : AggregateState(locatedLatest);
        var outerRegions = ComputeOuterMovementRegionIds(context, anchor, normalRegions, regionAnchor, firstRegions);
        var hazardRegions = context.DeclaredHazardEnvelopeRegionIds
            .Distinct(StringComparer.Ordinal)
            .OrderBy(id => id, StringComparer.Ordinal)
            .ToArray();
        var expands = hazardRegions.Except(normalRegions, StringComparer.Ordinal).Any();
        var priorityZones = BuildPriorityZones(
            firstRegions, firstState, secondRegions, secondState, normalRegions, hazardRegions);

        var notes = new List<string>
        {
            "Normal movement is a geometric baseline, not a reachability or survival prediction.",
            "Priority zones are candidates, not point predictions; no region is excluded by this M0 summary."
        };
        if (expands)
        {
            notes.Add("The declared hazard envelope includes regions outside the normal walking baseline.");
        }

        if (anchor is null && regionAnchor is null)
        {
            notes.Add("No received anchor: the outer movement set is every public region (absence of evidence does not narrow candidates).");
        }
        else if (regionAnchor is not null)
        {
            notes.Add(regionAnchor.ReportedPosition is null
                ? "The newest received observation names a region without coordinates; that region anchors candidates at region granularity only."
                : "The newest received observation names a region with coordinates; that region anchors candidates at region granularity only.");
        }

        return new SearchZoneSummary
        {
            ScenarioId = context.ScenarioId,
            TargetPersonId = context.TargetPersonId,
            EvidenceState = state,
            LastConfirmedPosition = confirmed?.ReportedPosition,
            LastReportedPosition = lastReported?.ReportedPosition,
            LastReportedPositionState = lastReported?.State,
            NormalWalkingRadius = context.NormalWalkingRadius,
            NormalMovementRegionIds = normalRegions,
            OuterMovementRegionIds = outerRegions,
            RegionAnchorRegionId = regionAnchor?.ReportedRegionId,
            RegionAnchorLacksPosition = regionAnchor is not null && regionAnchor.ReportedPosition is null,
            HazardTransportEnvelopeRegionIds = hazardRegions,
            HazardTransportExpandsSearchZone = expands,
            SearchPriorityZones = priorityZones,
            Notes = notes
        };
    }

    // Loop-1 items (1)-(3). The outer movement set only ever widens the
    // radius set: absence of evidence is never a reason to narrow.
    private static string[] ComputeOuterMovementRegionIds(
        RescueContext context,
        Position? anchor,
        IReadOnlyList<string> radiusRegions,
        ObservationRecord? regionAnchor,
        IReadOnlyList<string> firstPlaceRegions)
    {
        var publicIds = context.PublicRegions
            .Select(region => region.Id)
            .Distinct(StringComparer.Ordinal)
            .OrderBy(id => id, StringComparer.Ordinal)
            .ToArray();
        if (anchor is null && regionAnchor is null)
        {
            // Item (1): no anchor at all. Every public region, with no
            // Passability filter: a Passability of 0 is a walking attribute
            // of the region, not received evidence against it.
            return publicIds;
        }

        var outer = new HashSet<string>(StringComparer.Ordinal);
        if (anchor is not null)
        {
            // Item (3): radius set union its passable-connection closure.
            foreach (var regionId in PassableClosure(context, radiusRegions))
            {
                outer.Add(regionId);
            }
        }

        // Item (2), widened by FP-10 v5: every region of the first-place
        // set anchors the outer set (widening only). When the first-place
        // set is empty this falls back to the single region anchor, which
        // cannot happen for a non-empty named set but keeps the loop-1
        // behaviour for any caller-supplied anchor.
        var anchorRegionIds = firstPlaceRegions.Count > 0
            ? firstPlaceRegions
            : regionAnchor?.ReportedRegionId is { } singleAnchorId
                ? [singleAnchorId]
                : [];
        foreach (var regionAnchorId in anchorRegionIds)
        {
            if (!context.PublicRegions.Any(region =>
                    string.Equals(region.Id, regionAnchorId, StringComparison.Ordinal)))
            {
                continue;
            }

            // Reported region union the item (3) movement set applied
            // from that region (radius around the region centre, seeded
            // with the region itself, then the same closure).
            var regionCenter = context.PublicRegions
                .First(region => string.Equals(region.Id, regionAnchorId, StringComparison.Ordinal))
                .Center;
            var regionRadius = context.PublicRegions
                .Where(region => region.Passability > 0 &&
                    region.Center.PlanarDistanceTo(regionCenter) <= context.NormalWalkingRadius)
                .Select(region => region.Id)
                .Append(regionAnchorId)
                .ToArray();
            foreach (var regionId in PassableClosure(context, regionRadius))
            {
                outer.Add(regionId);
            }
        }

        return outer
            .OrderBy(id => id, StringComparer.Ordinal)
            .ToArray();
    }

    // Reachability closure over passable connections, seeded with the given
    // regions. Connections are a partial description of walking
    // reachability (unlisted means unknown), so the closure is only ever
    // unioned with the seed set, never used to replace it.
    private static string[] PassableClosure(
        RescueContext context,
        IEnumerable<string> seedRegionIds)
    {
        var byId = context.PublicRegions
            .GroupBy(region => region.Id, StringComparer.Ordinal)
            .ToDictionary(group => group.Key, group => group.First(), StringComparer.Ordinal);
        var reached = new HashSet<string>(StringComparer.Ordinal);
        var queue = new Queue<string>();
        foreach (var regionId in seedRegionIds
            .Where(byId.ContainsKey)
            .OrderBy(id => id, StringComparer.Ordinal))
        {
            if (reached.Add(regionId))
            {
                queue.Enqueue(regionId);
            }
        }

        while (queue.Count > 0)
        {
            var current = queue.Dequeue();
            foreach (var connection in byId[current].Connections
                .Where(connection => connection.Passable)
                .OrderBy(connection => connection.ToRegionId, StringComparer.Ordinal))
            {
                if (byId.ContainsKey(connection.ToRegionId) && reached.Add(connection.ToRegionId))
                {
                    queue.Enqueue(connection.ToRegionId);
                }
            }
        }

        return reached
            .OrderBy(id => id, StringComparer.Ordinal)
            .ToArray();
    }

    // All observations at the maximum ObservedTick, cut by ObservedTick
    // alone (the same cut as DetermineState). AvailableTick and
    // ObservationId are never used to decide membership.
    private static ObservationRecord[] LatestObservedSet(IReadOnlyList<ObservationRecord> observations)
    {
        if (observations.Count == 0)
        {
            return [];
        }

        var latestObservedTick = observations.Max(observation => observation.ObservedTick);
        return observations
            .Where(observation => observation.ObservedTick == latestObservedTick)
            .ToArray();
    }

    private static string[] DistinctRegions(
        IEnumerable<ObservationRecord> observations,
        Func<ObservationRecord, string> regionOf) =>
        observations
            .Select(regionOf)
            .Distinct(StringComparer.Ordinal)
            .OrderBy(id => id, StringComparer.Ordinal)
            .ToArray();

    // The DetermineState aggregation rule applied to a given set:
    // Conflicting if any member is Conflicting, else Confirmed if any
    // member is Confirmed, else SupportedButUncertain.
    private static EvidenceState AggregateState(IReadOnlyList<ObservationRecord> observations)
    {
        if (observations.Any(observation => observation.State == EvidenceState.Conflicting))
        {
            return EvidenceState.Conflicting;
        }

        return observations.Any(observation => observation.State == EvidenceState.Confirmed)
            ? EvidenceState.Confirmed
            : EvidenceState.SupportedButUncertain;
    }

    private static IReadOnlyList<SearchPriorityZone> BuildPriorityZones(
        IReadOnlyList<string> firstRegions,
        EvidenceState firstState,
        IReadOnlyList<string> secondRegions,
        EvidenceState secondState,
        IReadOnlyList<string> normalRegions,
        IReadOnlyList<string> hazardRegions)
    {
        var zones = new List<SearchPriorityZone>();
        if (firstRegions.Count > 0)
        {
            zones.Add(new SearchPriorityZone
            {
                Priority = zones.Count + 1,
                Basis = "last-reported-person-observation",
                EvidenceState = firstState,
                RegionIds = firstRegions
            });
        }

        if (secondRegions.Count > 0)
        {
            zones.Add(new SearchPriorityZone
            {
                Priority = zones.Count + 1,
                Basis = "last-located-person-observation",
                EvidenceState = secondState,
                RegionIds = secondRegions
            });
        }

        if (hazardRegions.Count > 0)
        {
            zones.Add(new SearchPriorityZone
            {
                Priority = zones.Count + 1,
                Basis = "declared-hazard-transport-envelope",
                EvidenceState = EvidenceState.SupportedButUncertain,
                RegionIds = hazardRegions
            });
        }

        if (normalRegions.Count > 0)
        {
            zones.Add(new SearchPriorityZone
            {
                Priority = zones.Count + 1,
                Basis = "normal-movement-baseline-from-last-confirmed-position",
                EvidenceState = EvidenceState.SupportedButUncertain,
                RegionIds = normalRegions
            });
        }

        return zones;
    }

    // Spec memo (FP-10 v4 ancillary): the summary state is judged from
    // state tags alone, so a disagreement in region values surfaces only
    // in the priority zones' states, not in this summary state.
    private static EvidenceState DetermineState(
        ObservationSet evidence,
        IReadOnlyCollection<ObservationRecord> relevant)
    {
        if (relevant.Count == 0)
        {
            return evidence.Observations.Count == 0
                ? EvidenceState.Indeterminate
                : EvidenceState.UnsupportedForQuery;
        }

        var latestObservedTick = relevant.Max(observation => observation.ObservedTick);
        var latest = relevant
            .Where(observation => observation.ObservedTick == latestObservedTick)
            .ToArray();

        if (latest.Any(observation => observation.State == EvidenceState.Conflicting))
        {
            return EvidenceState.Conflicting;
        }

        return latest.Any(observation => observation.State == EvidenceState.Confirmed)
            ? EvidenceState.Confirmed
            : EvidenceState.SupportedButUncertain;
    }
}
