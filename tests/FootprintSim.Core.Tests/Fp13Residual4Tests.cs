using FootprintSim.Evaluation.Truth;
using FootprintSim.Events;
using FootprintSim.Model;
using FootprintSim.Scenarios;
using FootprintSim.Serialization;
using FootprintSim.Simulation;
using Xunit;

namespace FootprintSim.Core.Tests;

// FP-13 residual-4 (issue #65) prerequisite tests for aligning the
// three remaining private HistoricalRegion helpers
// (LocationResolutionEvaluation, ObservationAblationEvaluation,
// TimeResolutionEvaluation) onto the shared definition
// StateTransitionReplay.RegionAt. Scope as accepted in issue #65
// comment 7498550188: test 1 uses the accepted no-impact definition,
// test 2 adds a late-encounter fixture (person side, and a variant
// whose subjects include the device), and test 4 is an old/new CLI
// comparison recorded in the implementation record (it cannot be
// expressed in a single build), so it is not part of this file.
public sealed class Fp13Residual4Tests
{
    private static readonly string[] BundledDirs =
    [
        "s0_walking_baseline", "s1_debris_transport", "s2_branching_debris_transport",
        "s2_intermittent_person_evidence", "s3_cross_thread_encounter",
        "s4_multi_weft_tracing", "s5_distributed_past_evidence"
    ];

    [Fact]
    public void Test1_NoImpactRange_OldAndSharedTruthAgree()
    {
        var scenario = LoadBundled("s5_distributed_past_evidence");
        var targetTick = scenario.PastStateReconstruction!.TargetEndTick;
        var entityIds = new[] { scenario.TargetPersonId, scenario.Entities.Devices.Single().Id };
        var engine = new SimulationEngine();
        var noImpactCases = 0;
        for (var seed = 0; seed < 20; seed++)
        {
            var run = engine.Run(scenario, seed);
            foreach (var entityId in entityIds)
            {
                if (!IsNoImpact(scenario, run.GroundTruthEvents, entityId, targetTick))
                {
                    continue;
                }

                noImpactCases++;
                Assert.Equal(
                    OldHistoricalRegion(scenario, run.GroundTruthEvents, entityId, targetTick),
                    StateTransitionReplay.RegionAt(scenario, run.GroundTruthEvents, entityId, targetTick));
            }
        }

        Assert.True(noImpactCases > 0, "the no-impact range must not be vacuous");
    }

    [Fact]
    public void Test2_Counterexamples_OldHelperErrsAndSharedDefinitionReplays()
    {
        var scenario = LoadBundled("s5_distributed_past_evidence");
        var personId = scenario.TargetPersonId;
        var deviceId = scenario.Entities.Devices.Single().Id;

        // AR-125 type, person side and device side: a movement, then a
        // position-bearing observation-lifecycle event.
        AssertCounterexample(
            scenario,
            [
                Ev("m1", 8, 100, EventKind.VoluntaryMovement, [personId, deviceId], "release"),
                Ev("o1", 10, 200, EventKind.ObservationGenerated, [personId], "terminal-west")
            ],
            personId, "terminal-west", "release");
        AssertCounterexample(
            scenario,
            [
                Ev("m1", 8, 100, EventKind.VoluntaryMovement, [personId, deviceId], "release"),
                Ev("o1", 10, 200, EventKind.ObservationDelayed, [deviceId], "terminal-east")
            ],
            deviceId, "terminal-east", "release");

        // Separation: the device region exists only in RelatedPositions.
        var related = new SortedDictionary<string, Position>(StringComparer.Ordinal)
        {
            [deviceId] = new Position(0, 0, 0, "slope-channel")
        };
        AssertCounterexample(
            scenario,
            [
                Ev("m1", 8, 100, EventKind.VoluntaryMovement, [personId, deviceId], "release"),
                Ev("s1", 12, 200, EventKind.PersonDeviceSeparated, [personId], "river-bend", related)
            ],
            deviceId, "release", "slope-channel");

        // Late-encounter type (added by the accepted scope): an
        // Encounter step after the movement, carrying outdoor-plaza.
        // Person side, then the variant whose subjects include the
        // device, checked on the device side.
        AssertCounterexample(
            scenario,
            [
                Ev("m1", 8, 100, EventKind.VoluntaryMovement, [personId, deviceId], "release"),
                Ev("e1", 11, 200, EventKind.Encounter, [personId, "person-b"], "outdoor-plaza")
            ],
            personId, "outdoor-plaza", "release");
        AssertCounterexample(
            scenario,
            [
                Ev("m1", 8, 100, EventKind.VoluntaryMovement, [personId, deviceId], "release"),
                Ev("e1", 11, 200, EventKind.Encounter, [personId, deviceId], "outdoor-plaza")
            ],
            deviceId, "outdoor-plaza", "release");
    }

    [Fact]
    public void Test2b_RealSeparation_S1DeviceTruthUsesRelatedPositions()
    {
        var scenario = LoadBundled("s1_debris_transport");
        var deviceId = scenario.Entities.Devices.Single().Id;
        var run = new SimulationEngine().Run(scenario, 0);
        Assert.Equal(
            "river-bend",
            OldHistoricalRegion(scenario, run.GroundTruthEvents, deviceId, 14));
        Assert.Equal(
            "slope-channel",
            StateTransitionReplay.RegionAt(scenario, run.GroundTruthEvents, deviceId, 14));
    }

    [Fact]
    public void Test3_AtOrBeyondMaxTick_ReplayEqualsFinalState()
    {
        var engine = new SimulationEngine();
        foreach (var dir in BundledDirs)
        {
            var scenario = LoadBundled(dir);
            var entityIds = scenario.Entities.Persons.Select(item => item.Id)
                .Concat(scenario.Entities.Devices.Select(item => item.Id))
                .ToArray();
            for (var seed = 0; seed < 20; seed++)
            {
                var run = engine.Run(scenario, seed);
                var maxTick = run.GroundTruthEvents.Count == 0
                    ? 0
                    : run.GroundTruthEvents.Max(item => item.Tick);
                foreach (var entityId in entityIds)
                {
                    Assert.Equal(
                        run.GroundTruthFinalEntityStates.GetValueOrDefault(entityId)?.Position.RegionId,
                        StateTransitionReplay.RegionAt(scenario, run.GroundTruthEvents, entityId, maxTick));
                }
            }
        }
    }

    private static void AssertCounterexample(
        ScenarioDefinition scenario,
        IReadOnlyList<SimulationEvent> events,
        string entityId,
        string expectedOld,
        string expectedNew)
    {
        Assert.Equal(expectedOld, OldHistoricalRegion(scenario, events, entityId, 14));
        Assert.Equal(expectedNew, StateTransitionReplay.RegionAt(scenario, events, entityId, 14));
    }

    private static bool IsNoImpact(
        ScenarioDefinition scenario,
        IReadOnlyList<SimulationEvent> events,
        string entityId,
        long targetTick)
    {
        var upto = events.Where(item => item.Tick <= targetTick).ToArray();
        var hasSeparation = upto.Any(item => item.Kind == EventKind.PersonDeviceSeparated &&
            (item.SubjectIds.Contains(entityId, StringComparer.Ordinal) ||
             item.RelatedPositions.ContainsKey(entityId)));
        if (hasSeparation)
        {
            return false;
        }

        return !upto
            .Where(item => !IsMovement(item.Kind) && item.Position is not null &&
                item.SubjectIds.Contains(entityId, StringComparer.Ordinal))
            .Any(item => item.Position!.RegionId != ReplayBefore(scenario, events, entityId, item));
    }

    private static string? ReplayBefore(
        ScenarioDefinition scenario,
        IReadOnlyList<SimulationEvent> events,
        string entityId,
        SimulationEvent before)
    {
        var prefix = events.Where(item => item.Sequence < before.Sequence).ToArray();
        return StateTransitionReplay.RegionAt(scenario, prefix, entityId, long.MaxValue);
    }

    private static bool IsMovement(EventKind kind) => kind is EventKind.RegionEntered
        or EventKind.RegionExited
        or EventKind.VoluntaryMovement
        or EventKind.CarrierMovement
        or EventKind.HazardTransportStarted
        or EventKind.HazardTransported
        or EventKind.PersonDeviceSeparated
        or EventKind.Deposited
        or EventKind.Trapped
        or EventKind.SecondaryTransported;

    private static SimulationEvent Ev(
        string id,
        long tick,
        int sequence,
        EventKind kind,
        string[] subjects,
        string? region,
        IReadOnlyDictionary<string, Position>? related = null) =>
        new()
        {
            Id = id,
            Tick = tick,
            Sequence = sequence,
            Kind = kind,
            SubjectIds = subjects,
            Position = region is null ? null : new Position(0, 0, 0, region),
            RelatedPositions = related ?? new SortedDictionary<string, Position>(StringComparer.Ordinal)
        };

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

    // The pre-residual-4 helper (identical logic in the three files
    // before this change), kept only as the contrast oracle.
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
            .LastOrDefault()?.Position?.RegionId;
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
