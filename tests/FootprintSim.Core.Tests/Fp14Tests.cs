using System.Security.Cryptography;
using FootprintSim.Evidence;
using FootprintSim.Evaluation;
using FootprintSim.Inference;
using FootprintSim.Model;
using FootprintSim.Scenarios;
using Xunit;

namespace FootprintSim.Core.Tests;

// FP-14 v2 (issue #188): in the hazard-aware fallback branch only, the
// first-place priority zone (basis last-reported-person-observation, the
// FP-10 v5 region-anchor set) is merged into both the preferred set
// (= NormalMovementRegionIds) and the candidate/outer set, widening only.
// The warp paths (Weft / CausalTracing direct evaluation), the baselines
// and the hazard envelope branch are unchanged. When the merge adds no
// region to the preferred set, behaviour is identical to before (no new
// rationale code). These are the prerequisite tests 1-9 of the v2
// proposal §4; test 5 (main metric) is verified by the remeasurement on
// the main dataset and is represented here by its per-run outer
// containment proxy on the test-1 fixture.
public sealed class Fp14Tests
{
    private const string MergeCode = "last-reported-region-merged-into-fallback-preferred";

    private static readonly ISearchStrategy[] FallbackStrategies =
    [
        new HazardAwareStrategy(),
        new CrossThreadConstrainedStrategy(),
        new OwnEvidenceConstrainedStrategy(),
        new SingleWeftStrategy(),
        new MultiWeftTracingStrategy()
    ];

    // Test 1 (48-case shape): located outdoor-plaza tick 3 Confirmed plus
    // region-only building-entry tick 30 SupportedButUncertain. All five
    // fallback strategies must include building-entry in preferred, and
    // the rationale codes must prove the fallback path was taken.
    [Fact]
    public void Test1FallbackMergeIncludesLatestRegionInPreferred()
    {
        var scenario = LoadScenario("s0_walking_baseline");
        var evidence = Evidence(
            scenario,
            Located(scenario, "outdoor-plaza", 3, 3, EvidenceState.Confirmed, "obs-located"),
            RegionOnly(scenario, "building-entry", 30, 30, EvidenceState.SupportedButUncertain, "obs-region"));

        foreach (var strategy in FallbackStrategies)
        {
            var result = strategy.Evaluate(Input(scenario, evidence, 30));
            Assert.Contains("building-entry", result.PreferredCandidateRegionIds);
            Assert.Contains("normal-movement-fallback", result.RationaleCodes);
            Assert.Contains(MergeCode, result.RationaleCodes);
            if (strategy is CrossThreadConstrainedStrategy or OwnEvidenceConstrainedStrategy)
            {
                Assert.Contains("weft-evaluation-unavailable", result.RationaleCodes);
            }

            if (strategy is SingleWeftStrategy or MultiWeftTracingStrategy)
            {
                Assert.Contains("causal-tracing-model-unavailable", result.RationaleCodes);
            }
        }
    }

    // Test 2: preferred stays a subset of the outer-plausible set.
    [Fact]
    public void Test2PreferredSubsetOfOuter()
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
            foreach (var strategy in FallbackStrategies)
            {
                var result = strategy.Evaluate(Input(scenario, evidence, 30));
                Assert.All(
                    result.PreferredCandidateRegionIds,
                    regionId => Assert.Contains(regionId, result.OuterPlausibleCandidateRegionIds));
            }
        }
    }

    // Test 3 (monotonicity, formula form): the new preferred set is the
    // radius baseline union the first-place set, and the new outer set is
    // the old outer formula (OuterMovement union envelope) union the
    // first-place set; nothing is ever narrowed. (The run-level old/new
    // comparison over the full gate pool is part of the remeasurement.)
    [Fact]
    public void Test3MonotonicWideningOnly()
    {
        var scenario = LoadScenario("s0_walking_baseline");
        var evidence = Evidence(
            scenario,
            Located(scenario, "outdoor-plaza", 3, 3, EvidenceState.Confirmed, "o1"),
            RegionOnly(scenario, "building-entry", 30, 30, EvidenceState.SupportedButUncertain, "o2"));
        var summary = Infer(scenario, evidence);
        var firstPlace = summary.SearchPriorityZones
            .Single(zone => zone.Basis == "last-reported-person-observation").RegionIds;
        var expectedPreferred = summary.NormalMovementRegionIds
            .Concat(firstPlace).Distinct(StringComparer.Ordinal)
            .OrderBy(id => id, StringComparer.Ordinal).ToArray();
        var expectedOuter = summary.OuterMovementRegionIds
            .Concat(summary.HazardTransportEnvelopeRegionIds).Concat(firstPlace)
            .Distinct(StringComparer.Ordinal)
            .OrderBy(id => id, StringComparer.Ordinal).ToArray();

        var result = new HazardAwareStrategy().Evaluate(Input(scenario, evidence, 30));
        Assert.Equal(expectedPreferred, result.PreferredCandidateRegionIds);
        Assert.Equal(expectedOuter, result.OuterPlausibleCandidateRegionIds);
        Assert.All(
            summary.NormalMovementRegionIds,
            regionId => Assert.Contains(regionId, result.PreferredCandidateRegionIds));
    }

    // Test 4 (permutation invariance): swapping observation ids and
    // arrival ticks between the two same-tick region reports must not
    // change the merged preferred/outer of any fallback strategy.
    [Fact]
    public void Test4PermutationInvariance()
    {
        var scenario = LoadScenario("s0_walking_baseline");
        var variantA = Evidence(
            scenario,
            Located(scenario, "outdoor-plaza", 3, 3, EvidenceState.Confirmed, "loc"),
            RegionOnly(scenario, "building-entry", 10, 12, EvidenceState.SupportedButUncertain, "a-id"),
            RegionOnly(scenario, "access-road", 10, 11, EvidenceState.Conflicting, "z-id"));
        var variantB = Evidence(
            scenario,
            Located(scenario, "outdoor-plaza", 3, 3, EvidenceState.Confirmed, "loc"),
            RegionOnly(scenario, "building-entry", 10, 11, EvidenceState.SupportedButUncertain, "z-id"),
            RegionOnly(scenario, "access-road", 10, 12, EvidenceState.Conflicting, "a-id"));

        foreach (var strategy in FallbackStrategies)
        {
            var a = strategy.Evaluate(Input(scenario, variantA, 30));
            var b = strategy.Evaluate(Input(scenario, variantB, 30));
            Assert.Equal(a.PreferredCandidateRegionIds, b.PreferredCandidateRegionIds);
            Assert.Equal(a.OuterPlausibleCandidateRegionIds, b.OuterPlausibleCandidateRegionIds);
            Assert.Contains("building-entry", a.PreferredCandidateRegionIds);
            Assert.Contains("access-road", a.PreferredCandidateRegionIds);
        }
    }

    // Test 5 (main-metric proxy): on the test-1 fixture the true final
    // region of the 48 cases (building-entry) stays inside the outer set
    // of every fallback strategy, i.e. no false exclusion is introduced.
    // The metric itself (0 / 1,260 cases) is fixed by the remeasurement.
    [Fact]
    public void Test5OuterStillContainsLatestRegion()
    {
        var scenario = LoadScenario("s0_walking_baseline");
        var evidence = Evidence(
            scenario,
            Located(scenario, "outdoor-plaza", 3, 3, EvidenceState.Confirmed, "obs-located"),
            RegionOnly(scenario, "building-entry", 30, 30, EvidenceState.SupportedButUncertain, "obs-region"));
        foreach (var strategy in FallbackStrategies)
        {
            var result = strategy.Evaluate(Input(scenario, evidence, 30));
            Assert.Contains("building-entry", result.OuterPlausibleCandidateRegionIds);
        }
    }

    // Test 6 (AR-120 definition): an observation whose SubjectIds are
    // [target, other] counts as a received person observation under the
    // current extraction rule (SubjectIds.Contains(target)), so its
    // region enters the first-place set and is merged. An observation
    // that does not contain the target changes nothing.
    [Fact]
    public void Test6TwoSubjectObservationEntersMerge()
    {
        var scenario = LoadScenario("s0_walking_baseline");
        var target = scenario.TargetPersonId;
        var withPair = Evidence(
            scenario,
            Located(scenario, "outdoor-plaza", 3, 3, EvidenceState.Confirmed, "loc"),
            new ObservationRecord
            {
                ObservationId = "pair",
                ObservedTick = 30,
                AvailableTick = 30,
                EvidenceType = "fp14-pair",
                SubjectIds = [target, "other-person"],
                ReportedPosition = null,
                ReportedRegionId = "building-entry",
                State = EvidenceState.SupportedButUncertain
            });
        var pairResult = new HazardAwareStrategy().Evaluate(Input(scenario, withPair, 30));
        Assert.Contains("building-entry", pairResult.PreferredCandidateRegionIds);
        Assert.Contains(MergeCode, pairResult.RationaleCodes);

        var baseline = Evidence(
            scenario,
            Located(scenario, "outdoor-plaza", 3, 3, EvidenceState.Confirmed, "loc"));
        var withStranger = Evidence(
            scenario,
            Located(scenario, "outdoor-plaza", 3, 3, EvidenceState.Confirmed, "loc"),
            new ObservationRecord
            {
                ObservationId = "stranger",
                ObservedTick = 30,
                AvailableTick = 30,
                EvidenceType = "fp14-stranger",
                SubjectIds = ["other-person"],
                ReportedPosition = null,
                ReportedRegionId = "building-entry",
                State = EvidenceState.SupportedButUncertain
            });
        var baselineResult = new HazardAwareStrategy().Evaluate(Input(scenario, baseline, 30));
        var strangerResult = new HazardAwareStrategy().Evaluate(Input(scenario, withStranger, 30));
        Assert.Equal(baselineResult.PreferredCandidateRegionIds, strangerResult.PreferredCandidateRegionIds);
        Assert.Equal(baselineResult.OuterPlausibleCandidateRegionIds, strangerResult.OuterPlausibleCandidateRegionIds);
        Assert.DoesNotContain(MergeCode, strangerResult.RationaleCodes);
    }

    // Tests 7-9 (warp invariance on the bundled S3/S4 fixtures, run
    // through the batch evaluation pipeline): the merge must not reach
    // the warp paths. The old/new identity over every run of these
    // fixtures is additionally verified by CLI comparison in the
    // implementation record.
    [Fact]
    public void Test7S3EncounterZoneNotMergedIntoPreferred()
    {
        var runs = EvaluateBundled("s3_cross_thread_encounter");
        var relevant = runs.Where(run =>
            run.StrategyId is "cross-thread-constrained" or "own-evidence-constrained").ToArray();
        Assert.NotEmpty(relevant);
        Assert.All(relevant, run =>
            Assert.DoesNotContain("encounter-zone", run.PreferredCandidateRegionIds));
    }

    [Fact]
    public void Test8S3ConflictingPreferredStaysEmpty()
    {
        var runs = EvaluateBundled("s3_cross_thread_encounter");
        var conflicting = runs.Where(run =>
            run.StrategyId == "cross-thread-constrained" &&
            run.WeftEvidenceCondition == WeftEvidenceCondition.Conflicting).ToArray();
        Assert.NotEmpty(conflicting);
        Assert.All(conflicting, run => Assert.Empty(run.PreferredCandidateRegionIds));
    }

    [Fact]
    public void Test9S4ReleaseNotMerged()
    {
        var runs = EvaluateBundled("s4_multi_weft_tracing");
        var relevant = runs.Where(run =>
            run.StrategyId is "own-evidence-constrained" or "single-weft" or "multi-weft-tracing").ToArray();
        Assert.NotEmpty(relevant);
        Assert.All(relevant, run =>
        {
            Assert.DoesNotContain("release", run.PreferredCandidateRegionIds);
            Assert.DoesNotContain("release", run.OuterPlausibleCandidateRegionIds);
        });
    }

    private static IReadOnlyList<PerRunEvaluation> EvaluateBundled(string directory)
    {
        var scenario = LoadScenario(directory);
        var path = ScenarioPath(directory);
        var hash = Convert.ToHexString(SHA256.HashData(File.ReadAllBytes(path))).ToLowerInvariant();
        var result = new BatchEvaluationRunner().Run(new BatchEvaluationRequest
        {
            Scenarios = [new EvaluationScenarioInput { Scenario = scenario, ContentSha256 = hash }],
            Seeds = Enumerable.Range(0, 20).ToArray(),
            Strategies = SearchStrategyRegistry.All,
            SourceCommitSha = "fp14-tests",
            DirtyWorkingTree = true
        });
        return result.Runs;
    }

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
            EvidenceType = "fp14-located",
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

    private static string ScenarioPath(string directory)
    {
        var current = new DirectoryInfo(AppContext.BaseDirectory);
        while (current is not null &&
               !File.Exists(Path.Combine(current.FullName, "FootprintSim.sln")))
        {
            current = current.Parent;
        }

        Assert.NotNull(current);
        return Path.Combine(current.FullName, "scenarios", directory, "scenario.json");
    }

    private static ScenarioDefinition LoadScenario(string directory) =>
        ScenarioLoader.Load(ScenarioPath(directory));
}
