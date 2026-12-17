using FootprintSim.Evidence;
using FootprintSim.Evaluation;
using FootprintSim.Inference;
using FootprintSim.Model;
using FootprintSim.Scenarios;
using Xunit;

namespace FootprintSim.Core.Tests;

// FP-10 v5 (issue #188): priority-zone first place is the full set of
// region-naming target observations at the maximum ObservedTick
// (change 1), its state is Conflicting when the set spans two or more
// regions and otherwise follows the DetermineState aggregation rule
// (change 2), and the second place is the full set of located target
// observations at their maximum ObservedTick minus the first-place
// regions, with its state judged on the full located latest set
// (change 3, reading F). AvailableTick and ObservationId never decide
// set membership. The shapes below are synthetic evidence variants over
// the bundled s0 scenario (regions and radius unchanged), built to the
// expectations fixed in the v3/v4/v5 proposals; the reviewer's original
// probes ran on public main, so these are equivalent-shape reconstructions,
// not the reviewer's probe code.
public sealed class Fp10Tests
{
    // Test 1 (48-case shape): the newest report is a region-only
    // contactFailure naming building-entry at tick 30; the only located
    // observation is at outdoor-plaza at tick 3.
    [Fact]
    public void Test1RegionOnlyLatestIsFirstAndLocatedRemainsSecond()
    {
        var scenario = LoadScenario("s0_walking_baseline");
        var summary = Infer(scenario, Evidence(
            scenario,
            Located(scenario, "outdoor-plaza", 3, 3, EvidenceState.Confirmed, "obs-located"),
            RegionOnly(scenario, "building-entry", 30, 30, EvidenceState.SupportedButUncertain, "obs-region")));

        var first = summary.SearchPriorityZones[0];
        Assert.Equal("last-reported-person-observation", first.Basis);
        Assert.Equal(["building-entry"], first.RegionIds);
        Assert.Equal(EvidenceState.SupportedButUncertain, first.EvidenceState);

        var second = summary.SearchPriorityZones[1];
        Assert.Equal("last-located-person-observation", second.Basis);
        Assert.Equal(["outdoor-plaza"], second.RegionIds);
        Assert.Equal(EvidenceState.Confirmed, second.EvidenceState);
    }

    // Test 2 (ID-swap invariance): two region-naming observations at the
    // same ObservedTick; swapping which one carries the larger
    // ObservationId must not change the first-place set or its state.
    [Fact]
    public void Test2ObservationIdSwapInvariance()
    {
        var scenario = LoadScenario("s0_walking_baseline");
        var smallFirst = Infer(scenario, Evidence(
            scenario,
            RegionOnly(scenario, "building-entry", 10, 10, EvidenceState.SupportedButUncertain, "a-id"),
            RegionOnly(scenario, "access-road", 10, 10, EvidenceState.Conflicting, "z-id")));
        var largeFirst = Infer(scenario, Evidence(
            scenario,
            RegionOnly(scenario, "building-entry", 10, 10, EvidenceState.SupportedButUncertain, "z-id"),
            RegionOnly(scenario, "access-road", 10, 10, EvidenceState.Conflicting, "a-id")));

        Assert.Equal(smallFirst.SearchPriorityZones[0].RegionIds, largeFirst.SearchPriorityZones[0].RegionIds);
        Assert.Equal(smallFirst.SearchPriorityZones[0].EvidenceState, largeFirst.SearchPriorityZones[0].EvidenceState);
        Assert.Equal(["access-road", "building-entry"], smallFirst.SearchPriorityZones[0].RegionIds);
    }

    // Test 3: a Conflicting observation never sits alone above the
    // non-Conflicting same-tick observation; both share the first place
    // and the zone state is Conflicting.
    [Fact]
    public void Test3ConflictingDoesNotSitAloneOnTop()
    {
        var scenario = LoadScenario("s0_walking_baseline");
        var summary = Infer(scenario, Evidence(
            scenario,
            RegionOnly(scenario, "building-entry", 10, 10, EvidenceState.SupportedButUncertain, "a-id"),
            RegionOnly(scenario, "access-road", 10, 10, EvidenceState.Conflicting, "z-id")));

        var first = summary.SearchPriorityZones[0];
        Assert.Equal(2, first.RegionIds.Count);
        Assert.Contains("access-road", first.RegionIds);
        Assert.Contains("building-entry", first.RegionIds);
        Assert.Equal(EvidenceState.Conflicting, first.EvidenceState);
    }

    // Test 4: preferred is always a subset of the outer-plausible set,
    // and every first-place region is inside the summary outer set.
    [Fact]
    public void Test4PreferredSubsetOfOuter()
    {
        var scenario = LoadScenario("s0_walking_baseline");
        var evidenceSets = new[]
        {
            Evidence(
                scenario,
                Located(scenario, "outdoor-plaza", 3, 3, EvidenceState.Confirmed, "o1"),
                RegionOnly(scenario, "building-entry", 30, 30, EvidenceState.SupportedButUncertain, "o2")),
            Evidence(
                scenario,
                RegionOnly(scenario, "building-entry", 10, 10, EvidenceState.SupportedButUncertain, "o1"),
                RegionOnly(scenario, "access-road", 10, 10, EvidenceState.Conflicting, "o2")),
            Evidence(
                scenario,
                Located(scenario, "building-entry", 8, 8, EvidenceState.Confirmed, "o1"),
                Located(scenario, "access-road", 8, 8, EvidenceState.SupportedButUncertain, "o2"),
                RegionOnly(scenario, "building-entry", 12, 12, EvidenceState.SupportedButUncertain, "o3"))
        };
        foreach (var evidence in evidenceSets)
        {
            var summary = Infer(scenario, evidence);
            Assert.All(
                summary.SearchPriorityZones[0].RegionIds,
                regionId => Assert.Contains(regionId, summary.OuterMovementRegionIds));
            foreach (var strategy in new ISearchStrategy[]
            {
                new HazardAwareStrategy(),
                new EvidenceAwareCurrentStrategy()
            })
            {
                var result = strategy.Evaluate(Input(scenario, evidence, 30));
                Assert.All(
                    result.PreferredCandidateRegionIds,
                    regionId => Assert.Contains(regionId, result.OuterPlausibleCandidateRegionIds));
            }
        }
    }

    // Test 5 (arrival-delay swap invariance, variants A/C shape): same
    // ObservedTick, AvailableTick values swapped between the two
    // observations; the first-place set and state must not change and
    // both regions must remain in the first place.
    [Fact]
    public void Test5AvailableTickSwapInvariance()
    {
        var scenario = LoadScenario("s0_walking_baseline");
        var variantA = Infer(scenario, Evidence(
            scenario,
            RegionOnly(scenario, "building-entry", 10, 12, EvidenceState.SupportedButUncertain, "o1"),
            RegionOnly(scenario, "access-road", 10, 11, EvidenceState.Conflicting, "o2")));
        var variantC = Infer(scenario, Evidence(
            scenario,
            RegionOnly(scenario, "building-entry", 10, 11, EvidenceState.SupportedButUncertain, "o1"),
            RegionOnly(scenario, "access-road", 10, 12, EvidenceState.Conflicting, "o2")));

        Assert.Equal(variantA.SearchPriorityZones[0].RegionIds, variantC.SearchPriorityZones[0].RegionIds);
        Assert.Equal(variantA.SearchPriorityZones[0].EvidenceState, variantC.SearchPriorityZones[0].EvidenceState);
        Assert.Equal(["access-road", "building-entry"], variantA.SearchPriorityZones[0].RegionIds);
        Assert.Equal(EvidenceState.Conflicting, variantA.SearchPriorityZones[0].EvidenceState);
    }

    // Test 6 (variant E shape): same-tick Confirmed and
    // SupportedButUncertain observations naming different regions, with
    // no Conflicting tag anywhere; the zone state is still Conflicting
    // (value-level disagreement) and both regions are in the first place.
    [Fact]
    public void Test6VariantEDifferentRegionsSameTickIsConflicting()
    {
        var scenario = LoadScenario("s0_walking_baseline");
        var summary = Infer(scenario, Evidence(
            scenario,
            RegionOnly(scenario, "building-entry", 10, 10, EvidenceState.Confirmed, "o1"),
            RegionOnly(scenario, "access-road", 10, 10, EvidenceState.SupportedButUncertain, "o2")));

        var first = summary.SearchPriorityZones[0];
        Assert.Equal(["access-road", "building-entry"], first.RegionIds);
        Assert.Equal(EvidenceState.Conflicting, first.EvidenceState);
    }

    // Test 7 (second-place ID / arrival-delay swap invariance, reviewer
    // variants V1-V3 shapes): V1/V3 expect second = [outdoor-plaza] with
    // state Conflicting; V2 expects second = [building-entry|outdoor-plaza]
    // with state Conflicting. The first place is fixed by a newer
    // region-only report so the located latest set straddles both places.
    [Fact]
    public void Test7SecondPlaceSwapInvariance()
    {
        var scenario = LoadScenario("s0_walking_baseline");

        // V1 shape: located pair at tick 8 (building-entry Confirmed with
        // the smaller id, outdoor-plaza SupportedButUncertain with the
        // larger id); a newer region-only report fixes first place to
        // building-entry.
        var v1 = SecondZone(Infer(scenario, Evidence(
            scenario,
            Located(scenario, "building-entry", 8, 8, EvidenceState.Confirmed, "a-id"),
            Located(scenario, "outdoor-plaza", 8, 8, EvidenceState.SupportedButUncertain, "z-id"),
            RegionOnly(scenario, "building-entry", 12, 12, EvidenceState.SupportedButUncertain, "r1"))));
        Assert.Equal(["outdoor-plaza"], v1.RegionIds);
        Assert.Equal(EvidenceState.Conflicting, v1.EvidenceState);

        // V1 with the located pair's ids swapped: identical second place.
        var v1Swapped = SecondZone(Infer(scenario, Evidence(
            scenario,
            Located(scenario, "building-entry", 8, 8, EvidenceState.Confirmed, "z-id"),
            Located(scenario, "outdoor-plaza", 8, 8, EvidenceState.SupportedButUncertain, "a-id"),
            RegionOnly(scenario, "building-entry", 12, 12, EvidenceState.SupportedButUncertain, "r1"))));
        Assert.Equal(v1.RegionIds, v1Swapped.RegionIds);
        Assert.Equal(v1.EvidenceState, v1Swapped.EvidenceState);

        // V2 shape: first place fixed to access-road, so both located
        // regions remain for the second place.
        var v2 = SecondZone(Infer(scenario, Evidence(
            scenario,
            Located(scenario, "building-entry", 8, 8, EvidenceState.Confirmed, "a-id"),
            Located(scenario, "outdoor-plaza", 8, 8, EvidenceState.SupportedButUncertain, "z-id"),
            RegionOnly(scenario, "access-road", 12, 12, EvidenceState.SupportedButUncertain, "r1"))));
        Assert.Equal(["building-entry", "outdoor-plaza"], v2.RegionIds);
        Assert.Equal(EvidenceState.Conflicting, v2.EvidenceState);

        // V3 shape: like V1 but the located pair's AvailableTick values
        // are the swapped pair; the second place must be identical.
        var v3 = SecondZone(Infer(scenario, Evidence(
            scenario,
            Located(scenario, "building-entry", 8, 9, EvidenceState.Confirmed, "a-id"),
            Located(scenario, "outdoor-plaza", 8, 7, EvidenceState.SupportedButUncertain, "z-id"),
            RegionOnly(scenario, "building-entry", 12, 12, EvidenceState.SupportedButUncertain, "r1"))));
        Assert.Equal(["outdoor-plaza"], v3.RegionIds);
        Assert.Equal(EvidenceState.Conflicting, v3.EvidenceState);
    }

    // Test 8 (W shape, distinguishes reading F from reading R): the
    // located latest set spans building-entry (Confirmed) and
    // access-road (SupportedButUncertain); the first place is
    // building-entry, so the remainder is [access-road]. Under reading R
    // the second state would be SupportedButUncertain (the remainder's
    // only tag); under reading F it is Conflicting because the full
    // located latest set spans two regions.
    [Fact]
    public void Test8WSecondStateJudgedOnFullLocatedSet()
    {
        var scenario = LoadScenario("s0_walking_baseline");
        var second = SecondZone(Infer(scenario, Evidence(
            scenario,
            Located(scenario, "building-entry", 8, 8, EvidenceState.Confirmed, "o1"),
            Located(scenario, "access-road", 8, 8, EvidenceState.SupportedButUncertain, "o2"),
            RegionOnly(scenario, "building-entry", 12, 12, EvidenceState.SupportedButUncertain, "o3"))));
        Assert.Equal(["access-road"], second.RegionIds);
        Assert.Equal(EvidenceState.Conflicting, second.EvidenceState);
    }

    // X4 shape (sibling of test 8, expectation fixed by this
    // implementation record): the remainder region's only located
    // observation is Confirmed, yet under reading F the second state is
    // Conflicting because the full located latest set also contains a
    // different region. This is the behaviour the reviewer flagged as a
    // non-blocking observation; v5's reading F determines it uniquely.
    [Fact]
    public void TestX4ConfirmedRemainderStillConflictingUnderReadingF()
    {
        var scenario = LoadScenario("s0_walking_baseline");
        var second = SecondZone(Infer(scenario, Evidence(
            scenario,
            Located(scenario, "building-entry", 8, 8, EvidenceState.Confirmed, "o1"),
            Located(scenario, "access-road", 8, 8, EvidenceState.SupportedButUncertain, "o2"),
            RegionOnly(scenario, "access-road", 12, 12, EvidenceState.SupportedButUncertain, "o3"))));
        Assert.Equal(["building-entry"], second.RegionIds);
        Assert.Equal(EvidenceState.Conflicting, second.EvidenceState);
    }

    private static SearchPriorityZone SecondZone(SearchZoneSummary summary) =>
        summary.SearchPriorityZones.Single(zone => zone.Basis == "last-located-person-observation");

    private static RescueContext Context(ScenarioDefinition scenario) => new()
    {
        ScenarioId = scenario.Id,
        TargetPersonId = scenario.TargetPersonId,
        NormalWalkingRadius = scenario.NormalWalkingRadius,
        PublicRegions = scenario.Regions,
        DeclaredHazardEnvelopeRegionIds = scenario.HazardTransportEnvelopeRegionIds,
        PublicDeviceIds = scenario.Entities.Devices.Select(device => device.Id).ToArray()
    };

    private static SearchZoneSummary Infer(ScenarioDefinition scenario, ObservationSet evidence) =>
        new BasicRescueInference().Infer(Context(scenario), evidence);

    private static SearchStrategyInput Input(
        ScenarioDefinition scenario,
        ObservationSet evidence,
        long tick) => new()
        {
            ScenarioId = scenario.Id,
            Seed = 0,
            CurrentTick = tick,
            PublicContext = Context(scenario),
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

    private static ObservationRecord Located(
        ScenarioDefinition scenario,
        string regionId,
        long observedTick,
        long availableTick,
        EvidenceState state,
        string observationId)
    {
        var position = scenario.Regions.Single(region => region.Id == regionId).Center;
        return new ObservationRecord
        {
            ObservationId = observationId,
            ObservedTick = observedTick,
            AvailableTick = availableTick,
            EvidenceType = "fp10-located",
            SubjectIds = [scenario.TargetPersonId],
            ReportedPosition = position,
            ReportedRegionId = regionId,
            State = state
        };
    }

    private static ObservationRecord RegionOnly(
        ScenarioDefinition scenario,
        string regionId,
        long observedTick,
        long availableTick,
        EvidenceState state,
        string observationId) => new()
        {
            ObservationId = observationId,
            ObservedTick = observedTick,
            AvailableTick = availableTick,
            EvidenceType = "contactFailure",
            SubjectIds = [scenario.TargetPersonId],
            ReportedPosition = null,
            ReportedRegionId = regionId,
            State = state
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
