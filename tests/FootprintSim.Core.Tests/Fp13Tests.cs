using System.Security.Cryptography;
using System.Text.Json;
using System.Text.Json.Nodes;
using FootprintSim.Evaluation;
using FootprintSim.Evaluation.Truth;
using FootprintSim.Events;
using FootprintSim.Scenarios;
using FootprintSim.Serialization;
using FootprintSim.Simulation;
using Xunit;

namespace FootprintSim.Core.Tests;

// FP-13 (issue #65, AR-117) prerequisite tests for the v3 proposal:
// the query time is the declared evaluationEndTick only (the
// inferredFinalTick path is removed), and the scoring truth is the
// replay of the same state-transition rule ApplyStep applies, never
// the last position-bearing event. Tests 5 and 11(b) compare against
// the previous build's CLI output and live in the implementation
// record's old/new comparison; their new-side invariants are asserted
// here (tests 5 and 11(a)).
public sealed class Fp13Tests
{
    private static readonly string[] BundledDirs =
    [
        "s0_walking_baseline", "s1_debris_transport", "s2_branching_debris_transport",
        "s2_intermittent_person_evidence", "s3_cross_thread_encounter",
        "s4_multi_weft_tracing", "s5_distributed_past_evidence"
    ];

    private static readonly string[] GateStrategies =
    [
        "hazard-aware", "evidence-aware-current", "own-evidence-constrained",
        "cross-thread-constrained", "single-weft", "multi-weft-tracing"
    ];

    [Fact]
    public void Test3_BundledScenariosKeepZeroFalseExclusions()
    {
        foreach (var dir in BundledDirs)
        {
            var runs = Evaluate(LoadBundled(dir));
            Assert.All(
                runs.Where(run => GateStrategies.Contains(run.StrategyId)),
                run => Assert.True(
                    run.FalseExclusion.Available && run.FalseExclusion.Value == false,
                    $"{dir}/{run.StrategyId}/seed {run.Seed} false exclusion"));
        }
    }

    [Fact]
    public void Test4_DeclaredScenariosKeepTheirQueryTicks()
    {
        Assert.All(Evaluate(LoadBundled("s3_cross_thread_encounter")),
            run => Assert.Equal(30, run.ProducedAtTick));
        Assert.All(Evaluate(LoadBundled("s4_multi_weft_tracing")),
            run => Assert.Equal(32, run.ProducedAtTick));
        Assert.All(Evaluate(LoadBundled("s5_distributed_past_evidence")),
            run => Assert.Equal(32, run.ProducedAtTick));
    }

    [Fact]
    public void Test5_NewSide_S0ToS2QueryTicksAreTheDeclared30()
    {
        foreach (var dir in BundledDirs.Take(4))
        {
            Assert.All(Evaluate(LoadBundled(dir)),
                run => Assert.Equal(30, run.ProducedAtTick));
        }
    }

    [Fact]
    public void Test1_LateNonMovingTruthEventDoesNotChangeQueryOrCandidates()
    {
        var baseScenario = LoadBundled("s0_walking_baseline");
        var baseRuns = Evaluate(baseScenario);
        var variant = LoadVariant("s0_walking_baseline", root =>
        {
            root["steps"]!.AsArray().Add(new JsonObject
            {
                ["id"] = "fp13-late-truth-event",
                ["tick"] = 40,
                ["kind"] = "communicationLost",
                ["subjectIds"] = new JsonArray(baseScenario.TargetPersonId)
            });
        });
        var variantRuns = Evaluate(variant);
        var baseByKey = baseRuns.ToDictionary(run => (run.Seed, run.StrategyId));
        Assert.All(variantRuns, run =>
        {
            Assert.Equal(30, run.ProducedAtTick);
            var baseRun = baseByKey[(run.Seed, run.StrategyId)];
            Assert.Equal(baseRun.CandidateRegionIds, run.CandidateRegionIds);
            Assert.Equal(baseRun.TruthOutcomeIdentifier, run.TruthOutcomeIdentifier);
        });
    }

    [Fact]
    public void Test7_LateSecondaryTransportStaysOutOfTheTruthIdentifier()
    {
        var baseScenario = LoadBundled("s1_debris_transport");
        var baseRuns = Evaluate(baseScenario);
        var deviceId = baseScenario.Entities.Devices.Single().Id;
        var variant = LoadVariant("s1_debris_transport", root =>
        {
            var steps = root["steps"]!.AsArray();
            var riverBendPosition = steps
                .Select(step => step!.AsObject())
                .Single(step => step["id"]!.GetValue<string>() == "transport-to-river")["position"]!
                .DeepClone();
            steps.Add(new JsonObject
            {
                ["id"] = "fp13-late-secondary",
                ["tick"] = 40,
                ["kind"] = "secondaryTransported",
                ["subjectIds"] = new JsonArray(deviceId),
                ["position"] = riverBendPosition
            });
        });
        var variantRuns = Evaluate(variant);
        var baseByKey = baseRuns.ToDictionary(run => (run.Seed, run.StrategyId));
        Assert.All(variantRuns, run =>
        {
            var baseRun = baseByKey[(run.Seed, run.StrategyId)];
            Assert.Equal(baseRun.TruthOutcomeIdentifier, run.TruthOutcomeIdentifier);
            Assert.Equal(
                baseRun.SecondaryTransportEventCount + 1,
                run.SecondaryTransportEventCount);
            Assert.Equal(baseRun.CandidateRegionIds, run.CandidateRegionIds);
        });
    }

    [Fact]
    public void Test6_MissingOrConflictingDeclarationIsRejected()
    {
        var missingPath = WriteVariant("s0_walking_baseline",
            root => root.Remove("evaluationEndTick"), "fp13-t6a");
        Assert.Throws<InvalidDataException>(() => ScenarioLoader.Load(missingPath));

        var mismatchPath = WriteVariant("s3_cross_thread_encounter",
            root => root["evaluationEndTick"] = 31, "fp13-t6b");
        Assert.Throws<InvalidDataException>(() => ScenarioLoader.Load(mismatchPath));

        var matchingPath = WriteVariant("s3_cross_thread_encounter",
            root => root["evaluationEndTick"] = 30, "fp13-t6c");
        Assert.NotNull(ScenarioLoader.Load(matchingPath));
    }

    [Fact]
    public void Test8_DeclaredTicksCoverTruthAndAvailabilityAtDropZero()
    {
        foreach (var dir in BundledDirs)
        {
            var scenario = LoadBundled(dir);
            var declared = DeclaredTick(scenario);
            var drop0 = LoadVariant(dir, root =>
            {
                foreach (var step in root["steps"]!.AsArray().Select(node => node!.AsObject()))
                {
                    if (step["observation"] is JsonObject observation)
                    {
                        observation["dropProbability"] = 0.0;
                    }
                }
            });
            var engine = new SimulationEngine();
            for (var seed = 0; seed < 20; seed++)
            {
                var simulation = engine.Run(drop0, seed);
                Assert.True(
                    simulation.GroundTruthEvents.Select(e => e.Tick).DefaultIfEmpty(0).Max() <= declared,
                    $"{dir} seed {seed}: truth event beyond declared tick");
                Assert.True(
                    simulation.ObservationSet.Observations.Select(o => o.AvailableTick)
                        .DefaultIfEmpty(0).Max() <= declared,
                    $"{dir} seed {seed}: observation available beyond declared tick");
            }
        }
    }

    [Fact]
    public void Test9_ReplayAtDeclaredTickEqualsEngineFinalStates()
    {
        var engine = new SimulationEngine();
        foreach (var dir in BundledDirs)
        {
            var scenario = LoadBundled(dir);
            var declared = DeclaredTick(scenario);
            var identifiers = Evaluate(scenario)
                .GroupBy(run => run.Seed)
                .ToDictionary(group => group.Key, group => group.First().TruthOutcomeIdentifier);
            for (var seed = 0; seed < 20; seed++)
            {
                var simulation = engine.Run(scenario, seed);
                Assert.Equal(
                    ExpectedFinalStateIdentifier(scenario, simulation, declared),
                    identifiers[seed]);
            }
        }
    }

    [Fact]
    public void Test9_Ar125DelayedObservationVariantSeparatesOldAndNewRules()
    {
        var scenario = LoadBundled("s1_debris_transport");
        var delayed = LoadVariant("s1_debris_transport", root =>
        {
            foreach (var step in root["steps"]!.AsArray().Select(node => node!.AsObject()))
            {
                if (step["id"]!.GetValue<string>() == "last-building-observation")
                {
                    var observation = step["observation"]!.AsObject();
                    observation["minimumDelayTicks"] = 20;
                    observation["maximumDelayTicks"] = 20;
                }
            }
        });
        var identifiers = Evaluate(delayed)
            .GroupBy(run => run.Seed)
            .ToDictionary(group => group.Key, group => group.First().TruthOutcomeIdentifier);
        var engine = new SimulationEngine();
        var oldMismatches = 0;
        var entityChecks = 0;
        for (var seed = 0; seed < 20; seed++)
        {
            var simulation = engine.Run(delayed, seed);
            Assert.Equal(
                ExpectedFinalStateIdentifier(scenario, simulation, 30),
                identifiers[seed]);
            foreach (var entityId in new[] { scenario.TargetPersonId }
                .Concat(scenario.Entities.Devices.Select(device => device.Id)))
            {
                entityChecks++;
                var finalRegion = simulation.GroundTruthFinalEntityStates
                    .GetValueOrDefault(entityId)?.Position.RegionId;
                if (OldHistoricalRegion(scenario, simulation.GroundTruthEvents, entityId, 30) != finalRegion)
                {
                    oldMismatches++;
                }
            }
        }

        Assert.True(oldMismatches > 0,
            $"old rule must mismatch on this fixture (got {oldMismatches}/{entityChecks})");
    }

    [Fact]
    public void Test2_TruthAndFalseExclusionAreIndependentOfDropLevel()
    {
        var levels = new Dictionary<double, IReadOnlyList<PerRunEvaluation>>();
        foreach (var drop in new[] { 0.0, 0.5, 1.0 })
        {
            var variant = LoadVariant("s1_debris_transport", root =>
            {
                foreach (var step in root["steps"]!.AsArray().Select(node => node!.AsObject()))
                {
                    if (step["observation"] is JsonObject observation)
                    {
                        observation["dropProbability"] = drop;
                    }
                }
            });
            levels[drop] = Evaluate(variant);
        }

        var reference = levels[0.0].ToDictionary(run => (run.Seed, run.StrategyId));
        foreach (var runs in levels.Values)
        {
            Assert.All(runs, run =>
            {
                Assert.Equal(30, run.ProducedAtTick);
                var expected = reference[(run.Seed, run.StrategyId)];
                Assert.Equal(expected.TruthOutcomeIdentifier, run.TruthOutcomeIdentifier);
                Assert.Equal(expected.FalseExclusion.Value, run.FalseExclusion.Value);
            });
        }
    }

    [Fact]
    public void Test10_TruthAndFalseExclusionAreIndependentOfDelayLevel()
    {
        var levels = new Dictionary<string, IReadOnlyList<PerRunEvaluation>>
        {
            ["delay0"] = Evaluate(LoadBundled("s1_debris_transport"))
        };
        foreach (var delay in new[] { 5, 12, 20 })
        {
            var variant = LoadVariant("s1_debris_transport", root =>
            {
                foreach (var step in root["steps"]!.AsArray().Select(node => node!.AsObject()))
                {
                    if (step["id"]!.GetValue<string>() == "last-building-observation")
                    {
                        var observation = step["observation"]!.AsObject();
                        observation["minimumDelayTicks"] = delay;
                        observation["maximumDelayTicks"] = delay;
                    }
                }
            });
            levels[$"delay{delay}"] = Evaluate(variant);
        }

        var reference = levels["delay0"].ToDictionary(run => (run.Seed, run.StrategyId));
        foreach (var runs in levels.Values)
        {
            Assert.All(runs, run =>
            {
                var expected = reference[(run.Seed, run.StrategyId)];
                Assert.Equal(expected.TruthOutcomeIdentifier, run.TruthOutcomeIdentifier);
                Assert.Equal(expected.FalseExclusion.Value, run.FalseExclusion.Value);
            });
        }
    }

    [Fact]
    public void Test11A_SeparatedDeviceTruthFollowsTheRelatedPositionsSide()
    {
        var scenario = LoadBundled("s1_debris_transport");
        var simulation = new SimulationEngine().Run(scenario, 0);
        var deviceId = scenario.Entities.Devices.Single().Id;
        for (long tick = 13; tick <= 16; tick++)
        {
            Assert.Equal("slope-channel",
                StateTransitionReplay.RegionAt(scenario, simulation.GroundTruthEvents, deviceId, tick));
        }

        Assert.Equal("downstream-bank",
            StateTransitionReplay.RegionAt(scenario, simulation.GroundTruthEvents, deviceId, 17));
    }

    private static string ScenarioPath(string scenarioDirectory)
    {
        var directory = new DirectoryInfo(AppContext.BaseDirectory);
        while (directory is not null && !File.Exists(Path.Combine(directory.FullName, "FootprintSim.sln")))
        {
            directory = directory.Parent;
        }

        Assert.NotNull(directory);
        return Path.Combine(directory.FullName, "scenarios", scenarioDirectory, "scenario.json");
    }

    private static ScenarioDefinition LoadBundled(string scenarioDirectory) =>
        ScenarioLoader.Load(ScenarioPath(scenarioDirectory));

    private static string WriteVariant(string scenarioDirectory, Action<JsonObject> mutate, string tag)
    {
        var root = JsonNode.Parse(File.ReadAllText(ScenarioPath(scenarioDirectory)))!.AsObject();
        mutate(root);
        var path = Path.Combine(Path.GetTempPath(), $"{tag}-{Guid.NewGuid():N}.json");
        File.WriteAllText(path, root.ToJsonString(new JsonSerializerOptions { WriteIndented = true }));
        return path;
    }

    private static ScenarioDefinition LoadVariant(string scenarioDirectory, Action<JsonObject> mutate) =>
        ScenarioLoader.Load(WriteVariant(scenarioDirectory, mutate, "fp13-variant"));

    private static long DeclaredTick(ScenarioDefinition scenario) =>
        scenario.PastStateReconstruction?.EvaluationEndTick ??
        scenario.CausalTracingEvaluation?.EvaluationEndTick ??
        scenario.WeftEvaluation?.EvaluationEndTick ??
        scenario.EvaluationEndTick ??
        throw new InvalidOperationException("no declaration");

    private static IReadOnlyList<PerRunEvaluation> Evaluate(ScenarioDefinition scenario)
    {
        var json = JsonSerializer.Serialize(scenario, JsonDefaults.Options);
        var hash = Convert.ToHexString(SHA256.HashData(System.Text.Encoding.UTF8.GetBytes(json)))
            .ToLowerInvariant();
        return new BatchEvaluationRunner().Run(new BatchEvaluationRequest
        {
            Scenarios = [new EvaluationScenarioInput { Scenario = scenario, ContentSha256 = hash }],
            Seeds = Enumerable.Range(0, 20).ToArray(),
            Strategies = SearchStrategyRegistry.All,
            SourceCommitSha = "fp13-tests",
            DirtyWorkingTree = true
        }).Runs;
    }

    private static string ExpectedFinalStateIdentifier(
        ScenarioDefinition scenario, SimulationRun simulation, long tick)
    {
        var personRegion = simulation.GroundTruthFinalEntityStates
            .GetValueOrDefault(scenario.TargetPersonId)?.Position.RegionId;
        var deviceRegions = new SortedDictionary<string, string>(StringComparer.Ordinal);
        foreach (var deviceId in scenario.Entities.Devices.Select(device => device.Id)
            .OrderBy(id => id, StringComparer.Ordinal))
        {
            var region = simulation.GroundTruthFinalEntityStates
                .GetValueOrDefault(deviceId)?.Position.RegionId;
            if (region is not null)
            {
                deviceRegions.Add(deviceId, region);
            }
        }

        var secondary = simulation.GroundTruthEvents.Count(item =>
            item.Kind == EventKind.SecondaryTransported && item.Tick <= tick);
        return string.Join(
            ";",
            $"person={personRegion ?? "unavailable"}",
            $"devices={string.Join('|', deviceRegions.Select(item => $"{item.Key}={item.Value}"))}",
            $"secondary={secondary}");
    }

    // The pre-FP-13 helper, kept only as the contrast oracle for
    // test 9 (see the harness copy in fp13-implementation/harness).
    private static string? OldHistoricalRegion(
        ScenarioDefinition scenario,
        IReadOnlyList<SimulationEvent> events,
        string entityId,
        long targetEndTick)
    {
        var eventRegion = events
            .Where(item => item.Tick <= targetEndTick)
            .Where(item => item.SubjectIds.Contains(entityId, StringComparer.Ordinal))
            .Where(item => item.Position is not null)
            .OrderBy(item => item.Tick)
            .ThenBy(item => item.Sequence)
            .ThenBy(item => item.Id, StringComparer.Ordinal)
            .LastOrDefault()?
            .Position?
            .RegionId;
        if (eventRegion is not null)
        {
            return eventRegion;
        }

        return scenario.Entities.Persons
            .Where(item => string.Equals(item.Id, entityId, StringComparison.Ordinal))
            .Select(item => item.InitialPosition.RegionId)
            .Concat(scenario.Entities.Devices
                .Where(item => string.Equals(item.Id, entityId, StringComparison.Ordinal))
                .Select(item => item.InitialPosition.RegionId))
            .FirstOrDefault();
    }
}
