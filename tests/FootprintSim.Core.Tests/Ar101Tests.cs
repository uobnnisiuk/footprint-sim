using System.Text.Json.Nodes;
using FootprintSim.Evidence;
using FootprintSim.Evaluation;
using FootprintSim.Hazards;
using FootprintSim.Inference;
using FootprintSim.Interactions;
using FootprintSim.Scenarios;
using FootprintSim.Serialization;
using FootprintSim.Simulation;
using Xunit;

namespace FootprintSim.Core.Tests;

// AR-101 (adversarial review of PR #186): the own-evidence ablation must not
// consume other-person encounter constraints through the hazard-aware
// fallback either. In the S3 variant whose own coarse signal never arrives
// (step target-to-encounter observation dropProbability = 1.0), the weft
// fallback is the only path own-evidence can take, so any cross-thread
// consumption there is directly observable.
public sealed class Ar101Tests
{
    [Fact]
    public void OwnEvidenceNeverAnchorsOnEncounterConstraintsWhenOwnObservationIsDropped()
    {
        var scenario = LoadS3WithoutOwnObservation();
        var result = RunBatch(scenario, Enumerable.Range(0, 20).ToArray());

        var own = result.Runs
            .Where(run => run.StrategyId == SearchStrategyIds.OwnEvidenceConstrained)
            .ToArray();
        var cross = result.Runs
            .Where(run => run.StrategyId == SearchStrategyIds.CrossThreadConstrained)
            .ToArray();
        var hazard = result.Runs
            .Where(run => run.StrategyId == SearchStrategyIds.HazardAware)
            .ToArray();

        Assert.Equal(20, own.Length);
        Assert.Equal(20, cross.Length);
        Assert.Equal(20, hazard.Length);

        // The ablation never fires the relational anchor: no own-evidence
        // run may carry the anchor rationale code.
        Assert.All(own, run => Assert.DoesNotContain(
            "encounter-interval-anchor",
            run.RationaleCodes));

        // Loop-1 update (Stage A A2 correction loop, round 1, item (4)):
        // the hazard-aware fallback outer is now the movement set union the
        // declared envelope, so under this variant the fallback no longer
        // falsely excludes for any strategy. The AR-101 invariant itself is
        // unchanged: own-evidence still never carries the anchor rationale
        // (asserted above), and its output is still identical with and
        // without cross-thread input (second test). The pre-loop counts
        // asserted here (own 20, cross 6, hazard 6 false exclusions) were
        // re-measured directly through BatchEvaluationRunner on the loop-1
        // build and are now all zero.
        // AR-110 (adversarial review of the loop-1 report): since loop 1,
        // this false-exclusion count is no longer a discriminator for
        // cross-thread leakage — own and cross both read zero even if the
        // AR-101 regression returned. Leakage detection rests on the
        // rationale assertion above, the second test, and the per-run
        // null-constraints identity asserted below.
        Assert.Equal(0, own.Count(run =>
            run.FalseExclusion.Available && run.FalseExclusion.Value == true));

        // AR-110 recommendation: for every own-evidence run, the candidate
        // and preferred sets must equal a direct evaluation of the same
        // input with cross-thread constraints withheld, for all 20 seeds
        // (the second test covers the full serialized output for 5 seeds).
        var ownStrategy = new OwnEvidenceConstrainedStrategy();
        foreach (var run in own)
        {
            var simulation = new SimulationEngine().Run(scenario, run.Seed);
            var withoutConstraints = ownStrategy.Evaluate(
                Input(scenario, simulation, 30) with
                {
                    AvailableCrossThreadConstraints = null
                });
            Assert.Equal(run.CandidateRegionIds, withoutConstraints.CandidateRegionIds);
            Assert.Equal(
                run.PreferredCandidateRegionIds,
                withoutConstraints.PreferredCandidateRegionIds);
        }

        // The anchor still fires for the two strategies allowed to consume
        // it: 14 of 20 seeds carry a publicly received encounter constraint
        // (confirmed / supportedButUncertain / delayed / conflicting).
        Assert.Equal(14, cross.Count(run =>
            run.RationaleCodes.Contains("encounter-interval-anchor")));
        Assert.Equal(14, hazard.Count(run =>
            run.RationaleCodes.Contains("encounter-interval-anchor")));
        Assert.Equal(0, cross.Count(run =>
            run.FalseExclusion.Available && run.FalseExclusion.Value == true));
        Assert.Equal(0, hazard.Count(run =>
            run.FalseExclusion.Available && run.FalseExclusion.Value == true));
    }

    [Fact]
    public void OwnEvidenceOutputIsIdenticalWithAndWithoutCrossThreadConstraints()
    {
        var scenario = LoadS3WithoutOwnObservation();
        var strategy = new OwnEvidenceConstrainedStrategy();

        // Seeds 0, 1, 2, 3 and 6 span the conditions whose encounter
        // constraint is publicly received, so the input actually carries a
        // constraint set the strategy could wrongly consume.
        foreach (var seed in new[] { 0, 1, 2, 3, 6 })
        {
            var run = new SimulationEngine().Run(scenario, seed);
            var input = Input(scenario, run, 30);
            Assert.NotNull(input.AvailableCrossThreadConstraints);
            Assert.NotEmpty(input.AvailableCrossThreadConstraints!.Constraints);

            var withConstraints = strategy.Evaluate(input);
            var withoutConstraints = strategy.Evaluate(
                input with { AvailableCrossThreadConstraints = null });

            Assert.Equal(
                JsonDefaults.Serialize(withConstraints),
                JsonDefaults.Serialize(withoutConstraints));
        }
    }

    private static ScenarioDefinition LoadS3WithoutOwnObservation()
    {
        var source = Path.Combine(
            RepositoryRoot, "scenarios", "s3_cross_thread_encounter", "scenario.json");
        var definition = JsonNode.Parse(File.ReadAllText(source))!;
        var step = Assert.Single(
            definition["steps"]!.AsArray(),
            node => node?["id"]?.GetValue<string>() == "target-to-encounter")!.AsObject();
        step["observation"]!["dropProbability"] = 1.0;
        var directory = TemporaryDirectory();
        var path = Path.Combine(directory, "scenario.json");
        File.WriteAllText(path, definition.ToJsonString());
        return ScenarioLoader.Load(path);
    }

    private static SearchStrategyInput Input(
        ScenarioDefinition scenario,
        SimulationRun run,
        long tick) => new()
        {
            ScenarioId = scenario.Id,
            Seed = run.Seed,
            CurrentTick = tick,
            PublicContext = new RescueContext
            {
                ScenarioId = scenario.Id,
                TargetPersonId = scenario.TargetPersonId,
                NormalWalkingRadius = scenario.NormalWalkingRadius,
                PublicRegions = scenario.Regions,
                DeclaredHazardEnvelopeRegionIds = scenario.HazardTransportEnvelopeRegionIds,
                PublicHazardEnvelope = PublicHazardEnvelopeBuilder.Create(scenario.StochasticHazard!),
                PublicDeviceIds = scenario.Entities.Devices.Select(device => device.Id).ToArray(),
                PublicCandidateWarp = new PublicCandidateWarpDefinition
                {
                    HistoricalTimeWindow = new InteractionTimeWindow(
                    scenario.WeftEvaluation!.HistoricalStartTick,
                    scenario.WeftEvaluation.HistoricalEndTick),
                    AvailableAtTick = scenario.WeftEvaluation.NormalAvailableAtTick,
                    HistoricalCandidateRegionIds = scenario.WeftEvaluation.HistoricalCandidateRegionIds
                }
            },
            AvailableEvidence = new ObservationSet
            {
                ScenarioId = scenario.Id,
                Seed = run.Seed,
                Observations = run.ObservationSet.Observations
                .Where(observation => observation.AvailableTick <= tick)
                .ToArray()
            },
            AvailableCrossThreadConstraints = run.CrossThreadConstraints!.PubliclyAvailableAt(tick)
        };

    private static BatchEvaluationResult RunBatch(
        ScenarioDefinition scenario,
        IReadOnlyList<int> seeds) =>
        new BatchEvaluationRunner().Run(new BatchEvaluationRequest
        {
            Scenarios = [new EvaluationScenarioInput
            {
                Scenario = scenario,
                ContentSha256 = "s3-drop-own-observation-fixture"
            }],
            Seeds = seeds,
            Strategies = SearchStrategyRegistry.All,
            SourceCommitSha = "fixture-commit",
            DirtyWorkingTree = true
        });

    private static string TemporaryDirectory()
    {
        var path = Path.Combine(Path.GetTempPath(), $"footprint-ar101-{Guid.NewGuid():N}");
        Directory.CreateDirectory(path);
        return path;
    }

    private static string RepositoryRoot
    {
        get
        {
            var current = new DirectoryInfo(AppContext.BaseDirectory);
            while (current is not null && !File.Exists(Path.Combine(current.FullName, "FootprintSim.sln")))
            {
                current = current.Parent;
            }

            Assert.NotNull(current);
            return current.FullName;
        }
    }
}
