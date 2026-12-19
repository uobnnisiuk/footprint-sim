using FootprintSim.Evidence;
using FootprintSim.Evaluation;
using FootprintSim.Inference;
using FootprintSim.Model;
using FootprintSim.Scenarios;
using Xunit;

namespace FootprintSim.Core.Tests;

// Stage A A2 correction loop, round 1 (proposal LOOP1_PROPOSAL_DRAFT §5).
// The prerequisite tests T-L1a..T-L1i are built as evidence variants over
// the bundled scenario definitions: the scenario bytes (regions, radius,
// envelope, connections) are unchanged; only the received observation set
// (and, for T-L1i, one region's Passability in the public context) varies,
// which is exactly the axis the S1/S2 variant grid varies. Assertions are
// on the inference summary and on gate-strategy results, never on truth.
public sealed class Loop1Tests
{
    private static readonly string[] AllScenarioDirectories =
    [
        "s0_walking_baseline",
        "s1_debris_transport",
        "s2_branching_debris_transport",
        "s2_intermittent_person_evidence",
        "s3_cross_thread_encounter",
        "s4_multi_weft_tracing",
        "s5_distributed_past_evidence"
    ];

    [Fact]
    public void TL1aNoAnchorOuterIsEveryPublicRegion()
    {
        var scenario = LoadScenario("s0_walking_baseline");
        var summary = Infer(scenario, Evidence(scenario));
        Assert.NotEmpty(summary.OuterMovementRegionIds);
        Assert.Equal(
            scenario.Regions.Select(region => region.Id).OrderBy(id => id, StringComparer.Ordinal),
            summary.OuterMovementRegionIds);

        var hazard = new HazardAwareStrategy().Evaluate(Input(scenario, Evidence(scenario), 30));
        Assert.Equal(summary.OuterMovementRegionIds, hazard.CandidateRegionIds);
        Assert.Contains("no-anchor-outer-all-public-regions", hazard.RationaleCodes);

        // Passability 0 regions are public regions too: s2-branching has
        // two of them and they must not be filtered out.
        var branching = LoadScenario("s2_branching_debris_transport");
        var branchingSummary = Infer(branching, Evidence(branching));
        Assert.Contains("debris-fork", branchingSummary.OuterMovementRegionIds);
        Assert.Contains("river-channel", branchingSummary.OuterMovementRegionIds);
        Assert.Equal(
            branching.Regions.Select(region => region.Id).OrderBy(id => id, StringComparer.Ordinal),
            branchingSummary.OuterMovementRegionIds);
    }

    [Fact]
    public void TL1bRegionOnlyObservationAnchorsAtRegionGranularity()
    {
        var scenario = LoadScenario("s0_walking_baseline");
        var evidence = Evidence(
            scenario,
            RegionOnlyObservation(scenario, "building-entry", observedTick: 30, availableTick: 30));
        var summary = Infer(scenario, evidence);

        // No promotion to coordinates.
        Assert.Null(summary.LastConfirmedPosition);
        Assert.Null(summary.LastReportedPosition);
        Assert.Equal("building-entry", summary.RegionAnchorRegionId);
        Assert.Contains("building-entry", summary.OuterMovementRegionIds);

        var hazard = new HazardAwareStrategy().Evaluate(Input(scenario, evidence, 30));
        Assert.Contains("building-entry", hazard.CandidateRegionIds);
        Assert.Contains("region-anchor", hazard.RationaleCodes);
    }

    [Fact]
    public void TL1cMovementOuterIncludesClosureWhilePreferredStaysRadius()
    {
        var scenario = LoadScenario("s0_walking_baseline");
        var plaza = scenario.Regions.Single(region => region.Id == "outdoor-plaza");
        var evidence = Evidence(
            scenario,
            LocatedObservation(scenario, plaza.Center, observedTick: 3, availableTick: 3, EvidenceState.Confirmed));
        var summary = Infer(scenario, evidence);

        Assert.Contains("access-road", summary.NormalMovementRegionIds);
        Assert.DoesNotContain("building-entry", summary.NormalMovementRegionIds);
        Assert.Contains("building-entry", summary.OuterMovementRegionIds);
        Assert.Contains("building-office", summary.OuterMovementRegionIds);

        var hazard = new HazardAwareStrategy().Evaluate(Input(scenario, evidence, 30));
        Assert.Contains("building-entry", hazard.CandidateRegionIds);
        Assert.Equal(summary.NormalMovementRegionIds, hazard.PreferredCandidateRegionIds);
        Assert.Equal(hazard.CandidateRegionIds, hazard.OuterPlausibleCandidateRegionIds);
    }

    [Fact]
    public void TL1dEnvelopeFallbackOuterIncludesDeclaredEnvelope()
    {
        var scenario = LoadScenario("s2_branching_debris_transport");
        var building = scenario.Regions.Single(region => region.Id == "hillside-building");
        var evidence = Evidence(
            scenario,
            LocatedObservation(scenario, building.Center, observedTick: 3, availableTick: 3, EvidenceState.Confirmed));

        var hazard = new HazardAwareStrategy().Evaluate(Input(scenario, evidence, 30));
        Assert.Contains("normal-movement-fallback", hazard.RationaleCodes);
        foreach (var regionId in scenario.HazardTransportEnvelopeRegionIds)
        {
            Assert.Contains(regionId, hazard.CandidateRegionIds);
        }
    }

    [Fact]
    public void TL1eEnvelopelessFallbackDoesNotClaimDeclaredEnvelope()
    {
        var scenario = LoadScenario("s0_walking_baseline");
        var plaza = scenario.Regions.Single(region => region.Id == "outdoor-plaza");
        var evidence = Evidence(
            scenario,
            LocatedObservation(scenario, plaza.Center, observedTick: 3, availableTick: 3, EvidenceState.Confirmed));

        var hazard = new HazardAwareStrategy().Evaluate(Input(scenario, evidence, 30));
        Assert.Contains("normal-movement-fallback", hazard.RationaleCodes);
        Assert.DoesNotContain("no-person-observation-in-declared-hazard-envelope", hazard.RationaleCodes);
        Assert.Contains("no-declared-hazard-envelope", hazard.RationaleCodes);
    }

    [Fact]
    public void TL1fRidgeEvacuationStaysInOuterFromBuildingAnchor()
    {
        // AR-107 variant V1: confirmed at the building at tick 3, then an
        // unobserved move to safe-ridge at tick 6. A closure-only outer
        // (building -> access-road, then only a non-passable connection)
        // would drop safe-ridge; the radius union must keep it.
        var scenario = LoadScenario("s2_branching_debris_transport");
        var building = scenario.Regions.Single(region => region.Id == "hillside-building");
        var evidence = Evidence(
            scenario,
            LocatedObservation(scenario, building.Center, observedTick: 3, availableTick: 3, EvidenceState.Confirmed));
        var summary = Infer(scenario, evidence);
        Assert.Contains("safe-ridge", summary.OuterMovementRegionIds);

        var hazard = new HazardAwareStrategy().Evaluate(Input(scenario, evidence, 30));
        Assert.Contains("safe-ridge", hazard.CandidateRegionIds);
    }

    [Fact]
    public void TL1gReturnToBuildingStaysInOuterFromAccessRoadAnchor()
    {
        // AR-107 variant V2: anchored at access-road, then an unobserved
        // return to hillside-building at tick 8. Access-road has no
        // passable outgoing connection, so a closure-only outer would drop
        // the building; the radius union must keep it.
        var scenario = LoadScenario("s2_branching_debris_transport");
        var road = scenario.Regions.Single(region => region.Id == "access-road");
        var evidence = Evidence(
            scenario,
            LocatedObservation(scenario, road.Center, observedTick: 6, availableTick: 6, EvidenceState.Confirmed));
        var summary = Infer(scenario, evidence);
        Assert.Contains("hillside-building", summary.OuterMovementRegionIds);

        var hazard = new HazardAwareStrategy().Evaluate(Input(scenario, evidence, 30));
        Assert.Contains("hillside-building", hazard.CandidateRegionIds);
    }

    [Fact]
    public void TL1hRegionAnchorOnlyAddsAndNeverReplacesLocatedAnchorSet()
    {
        // AR-107-derived variant V3: located confirmed at the building at
        // tick 3, a region-only contactFailure naming access-road at
        // tick 6, then an unobserved move to safe-ridge at tick 9. An
        // implementation that replaces the located anchor's set with the
        // region anchor's set drops safe-ridge and fails here.
        var scenario = LoadScenario("s2_branching_debris_transport");
        var building = scenario.Regions.Single(region => region.Id == "hillside-building");
        var evidence = Evidence(
            scenario,
            LocatedObservation(scenario, building.Center, observedTick: 3, availableTick: 3, EvidenceState.Confirmed),
            RegionOnlyObservation(scenario, "access-road", observedTick: 6, availableTick: 6));
        var summary = Infer(scenario, evidence);
        Assert.Equal("access-road", summary.RegionAnchorRegionId);
        Assert.Contains("safe-ridge", summary.OuterMovementRegionIds);
        Assert.Contains("access-road", summary.OuterMovementRegionIds);

        var hazard = new HazardAwareStrategy().Evaluate(Input(scenario, evidence, 30));
        Assert.Contains("safe-ridge", hazard.CandidateRegionIds);
        Assert.Contains("region-anchor", hazard.RationaleCodes);
    }

    [Fact]
    public void TL1iNoAnchorOuterIncludesPassabilityZeroTruthRegion()
    {
        // AR-108 variant V4: deposition-south has Passability 0.0 and every
        // target observation is dropped (dropProbability 1.0), so the
        // received set is empty and the truth region is the Passability 0
        // region. The no-anchor outer must still include it.
        var scenario = LoadScenario("s2_branching_debris_transport");
        var regions = scenario.Regions
            .Select(region => string.Equals(region.Id, "deposition-south", StringComparison.Ordinal)
                ? new RegionDefinition
                {
                    Id = region.Id,
                    Type = region.Type,
                    Center = region.Center,
                    Passability = 0.0,
                    Connections = region.Connections
                }
                : region)
            .ToArray();
        var context = Context(scenario, regions);
        var summary = new BasicRescueInference().Infer(context, Evidence(scenario));
        Assert.Contains("deposition-south", summary.OuterMovementRegionIds);
        Assert.Equal(
            regions.Select(region => region.Id).OrderBy(id => id, StringComparer.Ordinal),
            summary.OuterMovementRegionIds);

        var hazard = new HazardAwareStrategy().Evaluate(Input(scenario, Evidence(scenario), 30, context));
        Assert.Contains("deposition-south", hazard.CandidateRegionIds);
    }

    [Fact]
    public void OuterAlwaysContainsRadiusSetForAllBundledScenariosAndAnchors()
    {
        foreach (var directory in AllScenarioDirectories)
        {
            var scenario = LoadScenario(directory);

            // No anchor.
            var noAnchor = Infer(scenario, Evidence(scenario));
            AssertOuterContainsRadius(noAnchor);

            foreach (var region in scenario.Regions)
            {
                // Located anchor at each region centre.
                var located = Infer(
                    scenario,
                    Evidence(
                        scenario,
                        LocatedObservation(scenario, region.Center, 3, 3, EvidenceState.Confirmed)));
                AssertOuterContainsRadius(located);

                // Region-only anchor naming each region.
                var regionOnly = Infer(
                    scenario,
                    Evidence(scenario, RegionOnlyObservation(scenario, region.Id, 3, 3)));
                AssertOuterContainsRadius(regionOnly);

                // Located anchor plus a newer region-only anchor.
                var mixed = Infer(
                    scenario,
                    Evidence(
                        scenario,
                        LocatedObservation(scenario, region.Center, 3, 3, EvidenceState.Confirmed),
                        RegionOnlyObservation(scenario, region.Id, 6, 6)));
                AssertOuterContainsRadius(mixed);
            }
        }
    }

    [Fact]
    public void PreferredIsAlwaysSubsetOfOuterForMovementStrategies()
    {
        foreach (var directory in AllScenarioDirectories)
        {
            var scenario = LoadScenario(directory);
            var evidenceSets = new[]
            {
                Evidence(scenario),
                Evidence(
                    scenario,
                    LocatedObservation(
                        scenario,
                        scenario.Regions[0].Center,
                        3,
                        3,
                        EvidenceState.Confirmed)),
                Evidence(
                    scenario,
                    RegionOnlyObservation(scenario, scenario.Regions[^1].Id, 3, 3))
            };
            foreach (var evidence in evidenceSets)
            {
                foreach (var strategy in new ISearchStrategy[]
                {
                    new HazardAwareStrategy(),
                    new EvidenceAwareCurrentStrategy()
                })
                {
                    var result = strategy.Evaluate(Input(scenario, evidence, 30));
                    Assert.Equal(result.CandidateRegionIds, result.OuterPlausibleCandidateRegionIds);
                    Assert.All(
                        result.PreferredCandidateRegionIds,
                        regionId => Assert.Contains(regionId, result.OuterPlausibleCandidateRegionIds));
                }
            }
        }
    }

    private static void AssertOuterContainsRadius(SearchZoneSummary summary)
    {
        Assert.All(
            summary.NormalMovementRegionIds,
            regionId => Assert.Contains(regionId, summary.OuterMovementRegionIds));
    }

    private static RescueContext Context(
        ScenarioDefinition scenario,
        IReadOnlyList<RegionDefinition>? regions = null) => new()
        {
            ScenarioId = scenario.Id,
            TargetPersonId = scenario.TargetPersonId,
            NormalWalkingRadius = scenario.NormalWalkingRadius,
            PublicRegions = regions ?? scenario.Regions,
            DeclaredHazardEnvelopeRegionIds = scenario.HazardTransportEnvelopeRegionIds,
            PublicDeviceIds = scenario.Entities.Devices.Select(device => device.Id).ToArray()
        };

    private static SearchZoneSummary Infer(ScenarioDefinition scenario, ObservationSet evidence) =>
        new BasicRescueInference().Infer(Context(scenario), evidence);

    private static SearchStrategyInput Input(
        ScenarioDefinition scenario,
        ObservationSet evidence,
        long tick,
        RescueContext? context = null) => new()
        {
            ScenarioId = scenario.Id,
            Seed = 0,
            CurrentTick = tick,
            PublicContext = context ?? Context(scenario),
            AvailableEvidence = evidence
        };

    private static ObservationSet Evidence(
        ScenarioDefinition scenario,
        params ObservationRecord[] observations) => new()
        {
            ScenarioId = scenario.Id,
            Seed = 0,
            Observations = observations
        };

    private static ObservationRecord LocatedObservation(
        ScenarioDefinition scenario,
        Position position,
        long observedTick,
        long availableTick,
        EvidenceState state) => new()
        {
            ObservationId = $"loop1-located-{observedTick}-{position.RegionId}",
            ObservedTick = observedTick,
            AvailableTick = availableTick,
            EvidenceType = "loop1-located",
            SubjectIds = [scenario.TargetPersonId],
            ReportedPosition = position,
            ReportedRegionId = position.RegionId,
            State = state
        };

    private static ObservationRecord RegionOnlyObservation(
        ScenarioDefinition scenario,
        string regionId,
        long observedTick,
        long availableTick) => new()
        {
            ObservationId = $"loop1-region-only-{observedTick}-{regionId}",
            ObservedTick = observedTick,
            AvailableTick = availableTick,
            EvidenceType = "contactFailure",
            SubjectIds = [scenario.TargetPersonId],
            ReportedPosition = null,
            ReportedRegionId = regionId,
            State = EvidenceState.SupportedButUncertain
        };

    private static ScenarioDefinition LoadScenario(string directory)
    {
        var current = new DirectoryInfo(AppContext.BaseDirectory);
        while (current is not null &&
               !File.Exists(Path.Combine(current.FullName, "FootprintSim.sln")))
        {
            current = current.Parent;
        }

        Assert.NotNull(current);
        return ScenarioLoader.Load(Path.Combine(
            current.FullName,
            "scenarios",
            directory,
            "scenario.json"));
    }
}
