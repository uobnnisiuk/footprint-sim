using FootprintSim.Evidence;
using FootprintSim.Inference;
using FootprintSim.Interactions;

namespace FootprintSim.Evaluation;

public static class SearchStrategyIds
{
    public const string LastConfirmedOnly = "last-confirmed-only";
    public const string VoluntaryReachability = "voluntary-reachability";
    public const string HazardAware = "hazard-aware";
    public const string EvidenceAwareCurrent = "evidence-aware-current";
    public const string OwnEvidenceConstrained = "own-evidence-constrained";
    public const string CrossThreadConstrained = "cross-thread-constrained";
    public const string SingleWeft = "single-weft";
    public const string MultiWeftTracing = "multi-weft-tracing";
}

public sealed class LastConfirmedOnlyStrategy : ISearchStrategy
{
    public string Id => SearchStrategyIds.LastConfirmedOnly;

    public SearchStrategyResult Evaluate(SearchStrategyInput input)
    {
        var summary = StrategySupport.Infer(input);
        var confirmed = summary.LastConfirmedPosition?.RegionId;

        return StrategySupport.Result(
            this,
            input,
            confirmed is null ? [] : [confirmed],
            summary.EvidenceState,
            confirmed is null
                ? ["no-confirmed-person-region"]
                : ["last-confirmed-person-region"],
            confirmed is null ? [] : [confirmed],
            confirmed is null
                ? []
                : StrategySupport.LastConfirmedProvenance(input, confirmed));
    }
}

public sealed class VoluntaryReachabilityStrategy : ISearchStrategy
{
    public string Id => SearchStrategyIds.VoluntaryReachability;

    public SearchStrategyResult Evaluate(SearchStrategyInput input)
    {
        var summary = StrategySupport.Infer(input);
        var confirmed = summary.LastConfirmedPosition?.RegionId;
        IReadOnlyList<string> candidates = confirmed is null ? [] : summary.NormalMovementRegionIds;
        IReadOnlyList<string> rationale = confirmed is null
            ? ["no-confirmed-person-region", "normal-movement-unavailable"]
            : ["normal-movement-baseline", "anchored-at-last-confirmed-person-observation"];

        return StrategySupport.Result(
            this,
            input,
            candidates,
            summary.EvidenceState,
            rationale,
            confirmed is null ? [] : [confirmed],
            StrategySupport.VoluntaryProvenance(input, candidates));
    }
}

public sealed class HazardAwareStrategy : ISearchStrategy
{
    public string Id => SearchStrategyIds.HazardAware;

    public SearchStrategyResult Evaluate(SearchStrategyInput input)
    {
        var summary = StrategySupport.Infer(input);
        var confirmed = summary.LastConfirmedPosition?.RegionId;
        var hazardRegions = summary.HazardTransportEnvelopeRegionIds;
        var hazardEvidence = input.AvailableEvidence.Observations
            .Where(observation => observation.SubjectIds.Contains(
                input.PublicContext.TargetPersonId,
                StringComparer.Ordinal))
            .Where(observation => observation.ReportedRegionId is not null)
            .Any(observation => hazardRegions.Contains(
                observation.ReportedRegionId!,
                StringComparer.Ordinal));

        // NEXUS TRIAL T2 / H2 (relational anchor for hazard-aware): when no
        // person point observation attests presence inside the declared
        // hazard envelope, a received encounter (co-presence) constraint may
        // open the envelope instead, provided its observed interval OVERLAPS
        // the historical window (simultaneous existence), it attests a
        // historical candidate region, and the historical candidate set
        // reaches into the declared envelope (its source region). This only
        // ever OPENS the declared envelope exactly as the point-observation
        // branch does; it never narrows it. An encounter that was never
        // received (device-only / unavailable conditions produce no public
        // constraint) cannot anchor anything. Scenarios without a declared
        // candidate-warp definition have no historical window, so the anchor
        // cannot fire there.
        var definition = input.PublicContext.PublicCandidateWarp;
        var anchorConstraint = hazardEvidence || definition is null ||
            input.AvailableCrossThreadConstraints is null
            ? null
            : input.AvailableCrossThreadConstraints.Constraints
                .Where(constraint =>
                    constraint.DerivationKind ==
                        CrossThreadConstraintDerivationKind.PersonEncounterCoLocation &&
                    string.Equals(
                        constraint.TargetEntityId,
                        input.PublicContext.TargetPersonId,
                        StringComparison.Ordinal) &&
                    constraint.Visibility == InteractionVisibility.PublicEvidence &&
                    constraint.AvailableAtTick <= input.CurrentTick &&
                    constraint.SourceObservedTimeWindow.StartTick <=
                        definition.HistoricalTimeWindow.EndTick &&
                    definition.HistoricalTimeWindow.StartTick <=
                        constraint.SourceObservedTimeWindow.EndTick &&
                    constraint.AllowedRegionIds.Any(regionId =>
                        definition.HistoricalCandidateRegionIds.Contains(
                            regionId,
                            StringComparer.Ordinal)) &&
                    definition.HistoricalCandidateRegionIds.Any(regionId =>
                        hazardRegions.Contains(regionId, StringComparer.Ordinal)))
                .OrderBy(constraint => constraint.AvailableAtTick)
                .ThenBy(constraint => constraint.ConstraintId, StringComparer.Ordinal)
                .FirstOrDefault();

        if ((!hazardEvidence && anchorConstraint is null) || hazardRegions.Count == 0)
        {
            // Loop-1 item (4): the fallback outer is the loop-1 movement set
            // (items (1)-(3), via OuterMovementRegionIds) union the declared
            // envelope. "No observation inside the envelope" is absence of
            // evidence, not evidence of absence, so the envelope is never
            // dropped by the fallback. AR-105: when no envelope is declared,
            // the rationale must not claim one.
            var outer = summary.OuterMovementRegionIds
                .Concat(hazardRegions)
                .Distinct(StringComparer.Ordinal)
                .OrderBy(regionId => regionId, StringComparer.Ordinal)
                .ToArray();
            // FP-14 v2: in this fallback branch only, merge the first-place
            // priority zone (basis last-reported-person-observation, the
            // FP-10 v5 region-anchor set) into both the preferred set and
            // the candidate (outer) set, widening only. The warp paths
            // (Weft / CausalTracing direct evaluation) and the envelope
            // branch below are unchanged: there the preferred set is the
            // propagated standing set, and a pre-transport region must not
            // be merged back in directly. When the first-place set adds
            // nothing to the preferred set, this branch behaves exactly
            // as before (same sets, rationale and provenance).
            var firstPlaceRegions = summary.SearchPriorityZones
                .Where(zone => zone.Basis == "last-reported-person-observation")
                .OrderBy(zone => zone.Priority)
                .SelectMany(zone => zone.RegionIds)
                .Distinct(StringComparer.Ordinal)
                .ToArray();
            var mergedPreferred = summary.NormalMovementRegionIds
                .Concat(firstPlaceRegions)
                .Distinct(StringComparer.Ordinal)
                .OrderBy(regionId => regionId, StringComparer.Ordinal)
                .ToArray();
            var mergedOuter = outer
                .Concat(firstPlaceRegions)
                .Distinct(StringComparer.Ordinal)
                .OrderBy(regionId => regionId, StringComparer.Ordinal)
                .ToArray();
            var mergeAddedRegion = mergedPreferred.Any(regionId =>
                !summary.NormalMovementRegionIds.Contains(
                    regionId,
                    StringComparer.Ordinal));
            var rationale = new List<string>
            {
                hazardRegions.Count == 0
                    ? "no-declared-hazard-envelope"
                    : "no-person-observation-in-declared-hazard-envelope",
                "normal-movement-fallback"
            };
            if (mergeAddedRegion)
            {
                rationale.Add("last-reported-region-merged-into-fallback-preferred");
            }

            rationale.AddRange(StrategySupport.OuterAnchorRationale(summary));
            // Provenance follows the candidate-provenance contract
            // (docs/m1b-stochastic-hazard.md): regions that come from the
            // declared hazard envelope carry hazard provenance, never
            // voluntary reachability, mirroring how
            // EvidenceAwareProvenance composes its records. All other
            // regions keep VoluntaryProvenance entries. Merged first-place
            // regions additionally carry provenance derived from the
            // received observations that named them:
            // EvidenceAwareProvenance emits a FromObservation entry
            // (PersonObservation / ConflictingObservation) for every
            // received observation whose reported region is in the merged
            // set.
            var envelopeRegions = mergedOuter
                .Where(regionId => hazardRegions.Contains(
                    regionId,
                    StringComparer.Ordinal))
                .ToArray();
            var voluntaryRegions = mergedOuter
                .Where(regionId => !hazardRegions.Contains(
                    regionId,
                    StringComparer.Ordinal))
                .ToArray();
            var fallbackProvenance = StrategySupport.HazardProvenance(input, envelopeRegions)
                .Concat(StrategySupport.VoluntaryProvenance(input, voluntaryRegions))
                .ToArray();
            var provenance = mergeAddedRegion
                ? fallbackProvenance
                    .Concat(StrategySupport.EvidenceAwareProvenance(
                        input,
                        firstPlaceRegions,
                        []))
                    .ToArray()
                : fallbackProvenance;
            var result = StrategySupport.Result(
                this,
                input,
                mergedOuter,
                summary.EvidenceState,
                rationale,
                confirmed is null ? [] : [confirmed],
                provenance);
            // Preferred is the radius baseline widened by the first-place
            // region set above; the outer set is the candidate
            // (outer-plausible) set.
            return PublicSearchDomainProjection.Apply(input, result with
            {
                PreferredCandidateRegionIds = mergedPreferred
            });
        }

        var candidates = hazardRegions
            .Concat(summary.LastReportedPosition?.RegionId is null
                ? []
                : [summary.LastReportedPosition.RegionId])
            .Distinct(StringComparer.Ordinal)
            .OrderBy(regionId => regionId, StringComparer.Ordinal)
            .ToArray();

        return StrategySupport.Result(
            this,
            input,
            candidates,
            summary.EvidenceState,
            [
                hazardEvidence
                    ? "person-observation-in-declared-hazard-envelope"
                    : "encounter-interval-anchor",
                "declared-hazard-transport-envelope"
            ],
            confirmed is null ? [] : [confirmed],
            StrategySupport.HazardAndObservationProvenance(input, candidates));
    }
}

public sealed class EvidenceAwareCurrentStrategy : ISearchStrategy
{
    public string Id => SearchStrategyIds.EvidenceAwareCurrent;

    public SearchStrategyResult Evaluate(SearchStrategyInput input)
    {
        var summary = StrategySupport.Infer(input);
        var preferred = summary.SearchPriorityZones
            .OrderBy(zone => zone.Priority)
            .SelectMany(zone => zone.RegionIds)
            .Distinct(StringComparer.Ordinal)
            .ToArray();
        // Loop-1 items (1)-(3): the outer candidate set is the priority-zone
        // union widened by the outer movement set; the priority-zone union
        // itself remains the preferred set.
        var candidates = preferred
            .Concat(summary.OuterMovementRegionIds)
            .Distinct(StringComparer.Ordinal)
            .ToArray();
        var rationale = new[] { "m0-current-inference-adapter" }
            .Concat(summary.SearchPriorityZones
                .OrderBy(zone => zone.Priority)
                .Select(zone => $"priority-basis:{zone.Basis}"))
            .Concat(StrategySupport.OuterAnchorRationale(summary))
            .ToArray();
        var confirmed = summary.LastConfirmedPosition?.RegionId;

        var result = StrategySupport.Result(
            this,
            input,
            candidates,
            summary.EvidenceState,
            rationale,
            confirmed is null ? [] : [confirmed],
            StrategySupport.EvidenceAwareProvenance(
                input,
                candidates,
                summary.NormalMovementRegionIds));
        return PublicSearchDomainProjection.Apply(input, result with
        {
            PreferredCandidateRegionIds = preferred
        });
    }
}

public static class SearchStrategyRegistry
{
    public static IReadOnlyList<ISearchStrategy> All { get; } =
    [
        new EvidenceAwareCurrentStrategy(),
        new HazardAwareStrategy(),
        new LastConfirmedOnlyStrategy(),
        new MultiWeftTracingStrategy(),
        new OwnEvidenceConstrainedStrategy(),
        new CrossThreadConstrainedStrategy(),
        new SingleWeftStrategy(),
        new VoluntaryReachabilityStrategy()
    ];

    public static IReadOnlyList<ISearchStrategy> Resolve(IEnumerable<string> identifiers)
    {
        ArgumentNullException.ThrowIfNull(identifiers);
        var requested = identifiers
            .Where(identifier => !string.IsNullOrWhiteSpace(identifier))
            .Distinct(StringComparer.OrdinalIgnoreCase)
            .ToArray();

        if (requested.Length == 1 &&
            string.Equals(requested[0], "all", StringComparison.OrdinalIgnoreCase))
        {
            return All;
        }

        if (requested.Any(identifier =>
            string.Equals(identifier, "all", StringComparison.OrdinalIgnoreCase)))
        {
            throw new ArgumentException("Strategy 'all' cannot be combined with explicit identifiers.");
        }

        var byId = All.ToDictionary(strategy => strategy.Id, StringComparer.OrdinalIgnoreCase);
        var result = new List<ISearchStrategy>();
        foreach (var identifier in requested)
        {
            if (!byId.TryGetValue(identifier, out var strategy))
            {
                throw new ArgumentException($"Unknown strategy '{identifier}'.");
            }

            result.Add(strategy);
        }

        if (result.Count == 0)
        {
            throw new ArgumentException("At least one strategy is required.");
        }

        return result.OrderBy(strategy => strategy.Id, StringComparer.Ordinal).ToArray();
    }
}

internal static class StrategySupport
{
    public static SearchZoneSummary Infer(SearchStrategyInput input)
    {
        Validate(input);
        var publicContext = input.PublicContext.PublicHazardEnvelope is { } envelope
            ? input.PublicContext with
            {
                DeclaredHazardEnvelopeRegionIds = envelope.Regions
                    .Where(region => region.PublishedAtTick <= input.CurrentTick)
                    .Select(region => region.RegionId)
                    .OrderBy(regionId => regionId, StringComparer.Ordinal)
                    .ToArray()
            }
            : input.PublicContext;
        return new BasicRescueInference().Infer(publicContext, input.AvailableEvidence);
    }

    // Loop-1 rationale codes recording which outer-widening anchor applied.
    public static string[] OuterAnchorRationale(SearchZoneSummary summary)
    {
        if (summary.LastConfirmedPosition is null && summary.LastReportedPosition is null)
        {
            return summary.RegionAnchorRegionId is null
                ? ["no-anchor-outer-all-public-regions"]
                : ["region-anchor"];
        }

        return summary.RegionAnchorLacksPosition ? ["region-anchor"] : [];
    }

    public static SearchStrategyResult Result(
        ISearchStrategy strategy,
        SearchStrategyInput input,
        IEnumerable<string> candidates,
        EvidenceState state,
        IEnumerable<string> rationaleCodes,
        IEnumerable<string> confirmedPersonRegions,
        IEnumerable<CandidateRegionProvenance>? provenance = null)
    {
        var publicRegionIds = input.PublicContext.PublicRegions
            .Select(region => region.Id)
            .ToHashSet(StringComparer.Ordinal);
        var orderedCandidates = candidates
            .Distinct(StringComparer.Ordinal)
            .Where(publicRegionIds.Contains)
            .ToArray();
        var candidateIndex = orderedCandidates
            .Select((regionId, index) => (regionId, index))
            .ToDictionary(item => item.regionId, item => item.index, StringComparer.Ordinal);
        var orderedProvenance = (provenance ?? [])
            .Where(item => candidateIndex.ContainsKey(item.RegionId))
            .Distinct()
            .OrderBy(item => candidateIndex[item.RegionId])
            .ThenBy(item => item.SourceKind)
            .ThenBy(item => item.SourceIdentifier, StringComparer.Ordinal)
            .ToList();
        foreach (var candidate in orderedCandidates.Where(candidate =>
            !orderedProvenance.Any(item => string.Equals(
                item.RegionId,
                candidate,
                StringComparison.Ordinal))))
        {
            orderedProvenance.Add(new CandidateRegionProvenance
            {
                RegionId = candidate,
                SourceKind = CandidateSourceKind.Unsupported,
                SourceIdentifier = $"strategy:{strategy.Id}",
                AvailableAtTick = input.CurrentTick,
                IsPersonEvidence = false,
                IsDeviceOnlyEvidence = false,
                EvidenceBoundaryState = EvidenceState.UnsupportedForQuery
            });
        }

        orderedProvenance = orderedProvenance
            .OrderBy(item => candidateIndex[item.RegionId])
            .ThenBy(item => item.SourceKind)
            .ThenBy(item => item.SourceIdentifier, StringComparer.Ordinal)
            .ToList();

        return PublicSearchDomainProjection.Apply(input, new SearchStrategyResult
        {
            StrategyId = strategy.Id,
            ScenarioId = input.ScenarioId,
            Seed = input.Seed,
            ProducedAtTick = input.CurrentTick,
            CandidateRegionIds = orderedCandidates,
            EvidenceBoundaryState = state,
            RationaleCodes = rationaleCodes.Distinct(StringComparer.Ordinal).ToArray(),
            ConfirmedPersonRegionIds = confirmedPersonRegions
                .Distinct(StringComparer.Ordinal)
                .Where(publicRegionIds.Contains)
                .OrderBy(regionId => regionId, StringComparer.Ordinal)
                .ToArray(),
            CandidateRegionProvenance = orderedProvenance,
            PreferredCandidateRegionIds = orderedCandidates,
            OuterPlausibleCandidateRegionIds = orderedCandidates,
            HasCandidateStandingSets = true
        });
    }

    public static IReadOnlyList<CandidateRegionProvenance> LastConfirmedProvenance(
        SearchStrategyInput input,
        string regionId)
    {
        var observation = LocatedPersonObservations(input)
            .Where(item => item.State == EvidenceState.Confirmed)
            .LastOrDefault();
        return observation is null
            ? []
            : [FromObservation(
                regionId,
                observation,
                CandidateSourceKind.LastConfirmed,
                isPersonEvidence: true,
                isDeviceOnlyEvidence: false)];
    }

    public static IReadOnlyList<CandidateRegionProvenance> VoluntaryProvenance(
        SearchStrategyInput input,
        IEnumerable<string> regions)
    {
        var anchor = LocatedPersonObservations(input)
            .Where(item => item.State == EvidenceState.Confirmed)
            .LastOrDefault() ?? LocatedPersonObservations(input).LastOrDefault();
        return regions.Select(regionId => new CandidateRegionProvenance
        {
            RegionId = regionId,
            SourceKind = CandidateSourceKind.VoluntaryReachability,
            SourceIdentifier = anchor?.ObservationId ?? "no-person-anchor",
            AvailableAtTick = anchor?.AvailableTick ?? input.CurrentTick,
            IsPersonEvidence = anchor is not null,
            IsDeviceOnlyEvidence = false,
            EvidenceBoundaryState = anchor?.State ?? EvidenceState.Indeterminate
        }).ToArray();
    }

    public static IReadOnlyList<CandidateRegionProvenance> HazardAndObservationProvenance(
        SearchStrategyInput input,
        IEnumerable<string> regions)
    {
        var result = HazardProvenance(input, regions).ToList();
        var lastReported = LocatedPersonObservations(input).LastOrDefault();
        if (lastReported?.ReportedRegionId is { } regionId && regions.Contains(
            regionId,
            StringComparer.Ordinal))
        {
            result.Add(FromObservation(
                regionId,
                lastReported,
                lastReported.State == EvidenceState.Conflicting
                    ? CandidateSourceKind.ConflictingObservation
                    : CandidateSourceKind.PersonObservation,
                isPersonEvidence: true,
                isDeviceOnlyEvidence: false));
        }

        return result;
    }

    public static IReadOnlyList<CandidateRegionProvenance> EvidenceAwareProvenance(
        SearchStrategyInput input,
        IEnumerable<string> regions,
        IEnumerable<string> voluntaryRegions)
    {
        var candidateSet = regions.ToHashSet(StringComparer.Ordinal);
        var result = HazardProvenance(input, candidateSet)
            .Concat(VoluntaryProvenance(
                input,
                voluntaryRegions.Where(candidateSet.Contains)))
            .ToList();
        foreach (var observation in input.AvailableEvidence.Observations
            .Where(item => item.ReportedRegionId is not null)
            .OrderBy(item => item.AvailableTick)
            .ThenBy(item => item.ObservationId, StringComparer.Ordinal))
        {
            var regionId = observation.ReportedRegionId!;
            if (!candidateSet.Contains(regionId))
            {
                continue;
            }

            var isPerson = observation.SubjectIds.Contains(
                input.PublicContext.TargetPersonId,
                StringComparer.Ordinal);
            var isDeviceOnly = !isPerson && observation.SubjectIds.Any(subjectId =>
                input.PublicContext.PublicDeviceIds.Contains(subjectId, StringComparer.Ordinal));
            result.Add(FromObservation(
                regionId,
                observation,
                observation.State == EvidenceState.Conflicting
                    ? CandidateSourceKind.ConflictingObservation
                    : isPerson
                        ? CandidateSourceKind.PersonObservation
                        : isDeviceOnly
                            ? CandidateSourceKind.DeviceOnlyObservation
                            : CandidateSourceKind.Unsupported,
                isPerson,
                isDeviceOnly));
        }

        return result;
    }

    public static IEnumerable<CandidateRegionProvenance> HazardProvenance(
        SearchStrategyInput input,
        IEnumerable<string> regions)
    {
        var candidateSet = regions.ToHashSet(StringComparer.Ordinal);
        var envelope = input.PublicContext.PublicHazardEnvelope;
        if (envelope is null)
        {
            return input.PublicContext.DeclaredHazardEnvelopeRegionIds
                .Where(candidateSet.Contains)
                .Select(regionId => new CandidateRegionProvenance
                {
                    RegionId = regionId,
                    SourceKind = CandidateSourceKind.PublicHazardEnvelope,
                    SourceIdentifier = "scenario-declared-hazard-envelope",
                    AvailableAtTick = 0,
                    IsPersonEvidence = false,
                    IsDeviceOnlyEvidence = false,
                    EvidenceBoundaryState = EvidenceState.SupportedButUncertain
                });
        }

        if (envelope.PublishedAtTick > input.CurrentTick)
        {
            return [];
        }

        return envelope.Regions
            .Where(region => region.PublishedAtTick <= input.CurrentTick)
            .Where(region => candidateSet.Contains(region.RegionId))
            .SelectMany(region => region.ProvenanceIds.Select(sourceId =>
                new CandidateRegionProvenance
                {
                    RegionId = region.RegionId,
                    SourceKind = CandidateSourceKind.PublicHazardEnvelope,
                    SourceIdentifier = sourceId,
                    AvailableAtTick = region.PublishedAtTick,
                    IsPersonEvidence = false,
                    IsDeviceOnlyEvidence = false,
                    EvidenceBoundaryState = EvidenceState.SupportedButUncertain
                }));
    }

    private static ObservationRecord[] LocatedPersonObservations(SearchStrategyInput input)
    {
        return input.AvailableEvidence.Observations
            .Where(item => item.ReportedRegionId is not null)
            .Where(item => item.SubjectIds.Contains(
                input.PublicContext.TargetPersonId,
                StringComparer.Ordinal))
            .OrderBy(item => item.ObservedTick)
            .ThenBy(item => item.AvailableTick)
            .ThenBy(item => item.ObservationId, StringComparer.Ordinal)
            .ToArray();
    }

    private static CandidateRegionProvenance FromObservation(
        string regionId,
        ObservationRecord observation,
        CandidateSourceKind sourceKind,
        bool isPersonEvidence,
        bool isDeviceOnlyEvidence)
    {
        return new CandidateRegionProvenance
        {
            RegionId = regionId,
            SourceKind = sourceKind,
            SourceIdentifier = observation.ObservationId,
            AvailableAtTick = observation.AvailableTick,
            IsPersonEvidence = isPersonEvidence,
            IsDeviceOnlyEvidence = isDeviceOnlyEvidence,
            EvidenceBoundaryState = observation.State
        };
    }

    private static void Validate(SearchStrategyInput input)
    {
        ArgumentNullException.ThrowIfNull(input);
        if (input.CurrentTick < 0)
        {
            throw new ArgumentOutOfRangeException(nameof(input), "Current tick cannot be negative.");
        }

        if (!string.Equals(input.ScenarioId, input.PublicContext.ScenarioId, StringComparison.Ordinal) ||
            !string.Equals(input.ScenarioId, input.AvailableEvidence.ScenarioId, StringComparison.Ordinal) ||
            input.Seed != input.AvailableEvidence.Seed)
        {
            throw new ArgumentException("Strategy input identifiers do not match.");
        }

        if (input.AvailableEvidence.Observations.Any(observation =>
            observation.AvailableTick > input.CurrentTick))
        {
            throw new ArgumentException("Strategy input contains evidence unavailable at the current tick.");
        }
    }
}
