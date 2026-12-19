using FootprintSim.Events;
using FootprintSim.Model;
using FootprintSim.Scenarios;
using FootprintSim.Simulation;
using Xunit;

namespace FootprintSim.Core.Tests;

// FP-13 residual-2 (issue #65) tests for the scoped rejection rules
// accepted in the reproposal v2 (gate record 2026-12-13, "確定可"):
// R1 (every step's RegionId must be a known region and agree with
// its Position) and R2 (an Encounter step that declares a region
// requires every statically determinable subject to be there at the
// step's processing point). Test numbers follow the reproposal's
// additional test groups 1-4; group 4 is pinned at the engine level
// (occurrences and ground truth events), which is the data the
// truth telemetry projects from.
public sealed class Fp13Residual2Tests
{
    private static readonly string[] BundledDirs =
    [
        "s0_walking_baseline", "s1_debris_transport", "s2_branching_debris_transport",
        "s2_intermittent_person_evidence", "s3_cross_thread_encounter",
        "s4_multi_weft_tracing", "s5_distributed_past_evidence"
    ];

    // Group 1: unknown step RegionId, movement and non-movement.
    [Fact]
    public void Test1_UnknownStepRegionId_IsRejected()
    {
        var baseline = LoadBundled("s0_walking_baseline");
        ScenarioValidator.Validate(baseline);

        var movement = baseline.Steps.Single(step => step.Id == "aoi-walks-road");
        Assert.Throws<InvalidDataException>(() => ScenarioValidator.Validate(
            CopyWithSteps(baseline, [CloneStep(movement, regionId: "no-such-region")])));

        var nonMovement = baseline.Steps.Single(step => step.Id == "exchange-evidence");
        Assert.Throws<InvalidDataException>(() => ScenarioValidator.Validate(
            CopyWithSteps(baseline, [CloneStep(nonMovement, regionId: "no-such-region")])));
    }

    // Group 1: RegionId disagreeing with Position.RegionId.
    [Fact]
    public void Test1_RegionIdDisagreeingWithPosition_IsRejected()
    {
        var baseline = LoadBundled("s0_walking_baseline");
        var encounter = baseline.Steps.Single(step => step.Id == "pre-disaster-encounter");
        Assert.NotNull(encounter.Position);
        Assert.Equal("outdoor-plaza", encounter.Position.RegionId);

        Assert.Throws<InvalidDataException>(() => ScenarioValidator.Validate(
            CopyWithSteps(baseline, [CloneStep(encounter, regionId: "access-road")])));
    }

    // Group 1: Encounter declaring a region where a determinable
    // subject is not present, via Position only, RegionId only, and
    // both consistently.
    [Fact]
    public void Test1_EncounterAwayFromSubjects_IsRejected()
    {
        var baseline = LoadBundled("s0_walking_baseline");
        var encounter = baseline.Steps.Single(step => step.Id == "pre-disaster-encounter");

        Assert.Throws<InvalidDataException>(() => ScenarioValidator.Validate(
            CopyWithSteps(baseline, [CloneStep(
                encounter, position: new Position(0, 0, 0, "access-road"))])));
        Assert.Throws<InvalidDataException>(() => ScenarioValidator.Validate(
            CopyWithSteps(baseline, [CloneStep(
                encounter, position: null, clearPosition: true, regionId: "access-road")])));
        Assert.Throws<InvalidDataException>(() => ScenarioValidator.Validate(
            CopyWithSteps(baseline, [CloneStep(
                encounter,
                position: new Position(0, 0, 0, "access-road"),
                regionId: "access-road")])));
    }

    // Group 2: same-tick ordering follows the engine's step order.
    [Fact]
    public void Test2_SameTickOrder_MovementBeforeEncounterAcceptsAndReverseRejects()
    {
        var baseline = LoadBundled("s0_walking_baseline");
        var movement = new ScenarioStep
        {
            Id = "ren-to-road",
            Tick = 10,
            Kind = EventKind.VoluntaryMovement,
            SubjectIds = ["person-ren"],
            Position = new Position(0, 0, 0, "access-road")
        };
        var encounter = new ScenarioStep
        {
            Id = "road-encounter",
            Tick = 10,
            Kind = EventKind.Encounter,
            SubjectIds = ["person-aoi", "person-ren"],
            Position = new Position(0, 0, 0, "access-road")
        };

        // person-aoi reaches access-road at tick 9 in the baseline.
        // Movement first in step order: person-ren is there too.
        ScenarioValidator.Validate(CopyWithSteps(baseline, [], [movement, encounter]));
        // Encounter first: person-ren is still at outdoor-plaza.
        Assert.Throws<InvalidDataException>(() => ScenarioValidator.Validate(
            CopyWithSteps(baseline, [], [encounter, movement])));
    }

    // Group 3: every bundled scenario still validates (including
    // s5's EvidenceExchanged steps, which R2 does not constrain).
    [Fact]
    public void Test3_BundledScenarios_AllValidate()
    {
        foreach (var dir in BundledDirs)
        {
            ScenarioValidator.Validate(LoadBundled(dir));
        }
    }

    // Group 3: a stochastic transport target at/after the hazard
    // start tick is skipped, while a determinable co-subject in the
    // same step is still checked. s5: hazard starts at tick 10 and
    // targets person-a; after tick 8 person-a is replayed at
    // "release", while person-b stays at "person-b-home". (An added
    // step is used because s3's encounter tick is pinned by its
    // weft configuration.)
    [Fact]
    public void Test3_StochasticSubjectSkippedButCoSubjectChecked()
    {
        var baseline = LoadBundled("s5_distributed_past_evidence");
        ScenarioStep AddedEncounter(long tick, string regionId) => new()
        {
            Id = "added-encounter",
            Tick = tick,
            Kind = EventKind.Encounter,
            SubjectIds = ["person-a", "person-b"],
            Position = new Position(0, 0, 0, regionId)
        };

        // At tick 10 person-a is skipped, so declaring person-b's
        // region is accepted even though person-a replays elsewhere.
        ScenarioValidator.Validate(CopyWithSteps(
            baseline, [], [AddedEncounter(10, "person-b-home")]));
        // The same step at tick 9 (before the hazard start) checks
        // person-a as well and is rejected.
        Assert.Throws<InvalidDataException>(() => ScenarioValidator.Validate(
            CopyWithSteps(baseline, [], [AddedEncounter(9, "person-b-home")])));
        // Declaring person-a's replayed region at tick 10 still
        // rejects: the determinable co-subject person-b is not there.
        Assert.Throws<InvalidDataException>(() => ScenarioValidator.Validate(
            CopyWithSteps(baseline, [], [AddedEncounter(10, "release")])));
    }

    // Group 4: an accepted Encounter's declared region reaches the
    // truth occurrence, and no ground truth event carries two
    // disagreeing regions (RegionId vs Position).
    [Fact]
    public void Test4_TruthPath_DeclaredRegionReachesOccurrenceWithoutDisagreement()
    {
        var scenario = LoadBundled("s3_cross_thread_encounter");
        var run = new SimulationEngine().Run(scenario, 0);

        Assert.NotEmpty(run.GroundTruthInteractionOccurrences);
        Assert.All(
            run.GroundTruthInteractionOccurrences,
            occurrence => Assert.Contains("encounter-zone", occurrence.RegionIds));
        Assert.All(
            run.GroundTruthEvents.Where(item => item.Position is not null),
            item => Assert.Equal(item.Position!.RegionId, item.RegionId));
    }

    private static ScenarioStep CloneStep(
        ScenarioStep step,
        long? tick = null,
        Position? position = null,
        bool clearPosition = false,
        string? regionId = null) =>
        new()
        {
            Id = step.Id,
            Tick = tick ?? step.Tick,
            Kind = step.Kind,
            MovementKind = step.MovementKind,
            SubjectIds = step.SubjectIds,
            RelatedEntityIds = step.RelatedEntityIds,
            CauseStepId = step.CauseStepId,
            Position = clearPosition ? null : position ?? step.Position,
            RelatedPosition = step.RelatedPosition,
            RegionId = regionId ?? step.RegionId,
            Payload = step.Payload,
            Observation = step.Observation
        };

    private static ScenarioDefinition CopyWithSteps(
        ScenarioDefinition baseline,
        IReadOnlyList<ScenarioStep> replacements,
        IReadOnlyList<ScenarioStep>? additions = null)
    {
        var byId = replacements.ToDictionary(step => step.Id, StringComparer.Ordinal);
        var steps = baseline.Steps
            .Select(step => byId.TryGetValue(step.Id, out var replacement) ? replacement : step)
            .Concat(additions ?? [])
            .ToArray();
        return new ScenarioDefinition
        {
            SchemaVersion = baseline.SchemaVersion,
            Id = baseline.Id,
            Title = baseline.Title,
            Description = baseline.Description,
            TargetPersonId = baseline.TargetPersonId,
            NormalWalkingRadius = baseline.NormalWalkingRadius,
            HazardTransportEnvelopeRegionIds = baseline.HazardTransportEnvelopeRegionIds,
            StochasticHazard = baseline.StochasticHazard,
            EvaluationEndTick = baseline.EvaluationEndTick,
            WeftEvaluation = baseline.WeftEvaluation,
            CausalTracingEvaluation = baseline.CausalTracingEvaluation,
            PastStateReconstruction = baseline.PastStateReconstruction,
            EvaluationSearchableRegionIds = baseline.EvaluationSearchableRegionIds,
            Regions = baseline.Regions,
            Entities = baseline.Entities,
            Steps = steps
        };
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
}
