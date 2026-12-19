using FootprintSim.Events;
using FootprintSim.Scenarios;

namespace FootprintSim.Evaluation.Truth;

// FP-13 (rule 3): point-in-time truth is derived by replaying the same
// state-transition rule that SimulationEngine.ApplyStep uses to build
// the final entity states, restricted to events with Tick <= the
// target tick, in Sequence order. Only the movement event kinds move a
// subject (Position applied to SubjectIds); a PersonDeviceSeparated
// event additionally applies its RelatedPositions to the related
// entities. Observation lifecycle events never move truth, even when
// they carry a position. This is the single definition shared by the
// batch scoring truth and the past-state scoring truth; premise test 9
// guards it against divergence from the engine's final states.
public static class StateTransitionReplay
{
    public static string? RegionAt(
        ScenarioDefinition scenario,
        IReadOnlyList<SimulationEvent> events,
        string entityId,
        long targetEndTick)
    {
        ArgumentNullException.ThrowIfNull(scenario);
        ArgumentNullException.ThrowIfNull(events);
        ArgumentException.ThrowIfNullOrWhiteSpace(entityId);

        string? region = null;
        foreach (var simulationEvent in events
            .Where(item => item.Tick <= targetEndTick)
            .OrderBy(item => item.Sequence))
        {
            var movesSubjects = simulationEvent.Kind is EventKind.RegionEntered
                or EventKind.RegionExited
                or EventKind.VoluntaryMovement
                or EventKind.CarrierMovement
                or EventKind.HazardTransportStarted
                or EventKind.HazardTransported
                or EventKind.PersonDeviceSeparated
                or EventKind.Deposited
                or EventKind.Trapped
                or EventKind.SecondaryTransported;

            if (movesSubjects &&
                simulationEvent.Position is not null &&
                simulationEvent.SubjectIds.Contains(entityId, StringComparer.Ordinal))
            {
                region = simulationEvent.Position.RegionId;
            }

            if (simulationEvent.Kind == EventKind.PersonDeviceSeparated &&
                simulationEvent.RelatedPositions.TryGetValue(entityId, out var relatedPosition))
            {
                region = relatedPosition.RegionId;
            }
        }

        return region ?? InitialRegion(scenario, entityId);
    }

    private static string? InitialRegion(ScenarioDefinition scenario, string entityId)
    {
        return scenario.Entities.Persons
            .Where(item => string.Equals(item.Id, entityId, StringComparison.Ordinal))
            .Select(item => item.InitialPosition.RegionId)
            .Concat(scenario.Entities.Devices
                .Where(item => string.Equals(item.Id, entityId, StringComparison.Ordinal))
                .Select(item => item.InitialPosition.RegionId))
            .FirstOrDefault();
    }
}
