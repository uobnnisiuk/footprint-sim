using FootprintSim.Events;
using FootprintSim.Model;
using FootprintSim.Scenarios;
using Xunit;

namespace FootprintSim.Core.Tests;

// FP-13 residual-2 backlog batch (adoption record 2026-12-15):
// item 2 (an observation's ConflictRegionId must name a known
// region) and item 3 (tracing OccurrenceStepId premises checked at
// validation time: the referenced step is an Encounter whose
// subjects are exactly two known persons, scoped to steps actually
// referenced by an OccurrenceStepId). Item 4 was closed without a
// code change: its assumed case cannot be constructed under the
// current schema (see the batch record).
public sealed class Fp13BacklogBatchTests
{
    // Item 2: an unknown ConflictRegionId is rejected.
    [Fact]
    public void Item2_UnknownConflictRegionId_IsRejected()
    {
        var baseline = LoadBundled("s1_debris_transport");
        ScenarioValidator.Validate(baseline);

        var step = baseline.Steps.Single(item => item.Id == "device-continues");
        Assert.NotNull(step.Observation);
        Assert.Equal("river-bend", step.Observation.ConflictRegionId);

        Assert.Throws<InvalidDataException>(() => ScenarioValidator.Validate(
            CopyWithSteps(baseline, [CloneStep(step,
                observation: CloneObservation(step.Observation, conflictRegionId: "no-such-region"))])));
    }

    // Item 2: a known ConflictRegionId different from the reported
    // region remains accepted (intentional conflicts stay
    // expressible).
    [Fact]
    public void Item2_KnownDifferentConflictRegionId_IsAccepted()
    {
        var baseline = LoadBundled("s1_debris_transport");
        var step = baseline.Steps.Single(item => item.Id == "device-continues");
        Assert.NotNull(step.Observation);

        ScenarioValidator.Validate(CopyWithSteps(baseline, [CloneStep(step,
            observation: CloneObservation(step.Observation, conflictRegionId: "deposition-zone"))]));
    }

    // Item 3(a): an OccurrenceStepId referencing a non-Encounter
    // step is rejected at validation time.
    [Fact]
    public void Item3a_NonEncounterOccurrenceStep_IsRejected()
    {
        var baseline = LoadBundled("s4_multi_weft_tracing");
        ScenarioValidator.Validate(baseline);

        var step = baseline.Steps.Single(item => item.Id == "encounter-b");
        var exception = Assert.Throws<InvalidDataException>(() => ScenarioValidator.Validate(
            CopyWithSteps(baseline, [CloneStep(step, kind: EventKind.VoluntaryMovement)])));
        Assert.Contains("not an encounter step", exception.Message);
    }

    // Item 3(b): an OccurrenceStepId referencing an Encounter whose
    // subjects are not exactly two known persons is rejected, both
    // for a third person and for a device subject.
    [Fact]
    public void Item3b_OccurrenceStepSubjectsMustBeExactlyTwoKnownPersons()
    {
        var baseline = LoadBundled("s4_multi_weft_tracing");
        var step = baseline.Steps.Single(item => item.Id == "encounter-b");

        var threePersons = Assert.Throws<InvalidDataException>(() => ScenarioValidator.Validate(
            CopyWithSteps(baseline, [CloneStep(step,
                subjectIds: ["person-a", "person-b", "person-c"])])));
        Assert.Contains("exactly two known persons", threePersons.Message);

        var deviceSubject = Assert.Throws<InvalidDataException>(() => ScenarioValidator.Validate(
            CopyWithSteps(baseline, [CloneStep(step,
                subjectIds: ["person-a", "device-d"])])));
        Assert.Contains("exactly two known persons", deviceSubject.Message);
    }

    // Item 3(b) scope: an Encounter that no OccurrenceStepId
    // references is not subject to the two-person premise (a
    // three-person encounter without a declared region validates).
    [Fact]
    public void Item3b_UnreferencedThreePersonEncounter_IsAccepted()
    {
        var baseline = LoadBundled("s4_multi_weft_tracing");
        var extra = new ScenarioStep
        {
            Id = "unreferenced-group-encounter",
            Tick = 6,
            Kind = EventKind.Encounter,
            SubjectIds = ["person-a", "person-b", "person-c"]
        };

        ScenarioValidator.Validate(CopyWithSteps(baseline, [], [extra]));
    }

    private static ObservationSpecification CloneObservation(
        ObservationSpecification observation,
        string? conflictRegionId) =>
        new()
        {
            EvidenceType = observation.EvidenceType,
            ReportedSubjectIds = observation.ReportedSubjectIds,
            ReportedPosition = observation.ReportedPosition,
            ReportedRegionId = observation.ReportedRegionId,
            EmissionProbability = observation.EmissionProbability,
            DropProbability = observation.DropProbability,
            MinimumDelayTicks = observation.MinimumDelayTicks,
            MaximumDelayTicks = observation.MaximumDelayTicks,
            State = observation.State,
            ConflictProbability = observation.ConflictProbability,
            ConflictOffsetX = observation.ConflictOffsetX,
            ConflictOffsetY = observation.ConflictOffsetY,
            ConflictRegionId = conflictRegionId,
            PublicPayload = observation.PublicPayload
        };

    private static ScenarioStep CloneStep(
        ScenarioStep step,
        EventKind? kind = null,
        IReadOnlyList<string>? subjectIds = null,
        ObservationSpecification? observation = null) =>
        new()
        {
            Id = step.Id,
            Tick = step.Tick,
            Kind = kind ?? step.Kind,
            MovementKind = step.MovementKind,
            SubjectIds = subjectIds ?? step.SubjectIds,
            RelatedEntityIds = step.RelatedEntityIds,
            CauseStepId = step.CauseStepId,
            Position = step.Position,
            RelatedPosition = step.RelatedPosition,
            RegionId = step.RegionId,
            Payload = step.Payload,
            Observation = observation ?? step.Observation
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
