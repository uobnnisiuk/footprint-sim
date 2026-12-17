using System.Globalization;
using FootprintSim.Evidence;

[assembly: System.Runtime.CompilerServices.InternalsVisibleTo("FootprintSim.Core.Tests")]

namespace FootprintSim.Interactions.CandidateWarps;

// FP-12 CandidateWarp single-selection proposal v4 (sections 1-2):
// content-derived identifiers (StateId, WarpId, AuditId and the
// StableIdentity of a provenance) must never silently discard a distinct
// payload. Duplicates whose canonical serialization matches are folded;
// a duplicate identifier carrying different content is an invariant
// violation and throws instead of keeping an arrival-order winner.
internal static class CandidateWarpInvariant
{
    private const string Separator = "\u001f";

    public static IReadOnlyList<T> DeduplicateByKey<T>(
        IEnumerable<T> items,
        Func<T, string> keySelector,
        Func<T, string> canonicalSelector,
        string itemKind)
    {
        ArgumentNullException.ThrowIfNull(items);
        ArgumentNullException.ThrowIfNull(keySelector);
        ArgumentNullException.ThrowIfNull(canonicalSelector);
        var seen = new Dictionary<string, string>(StringComparer.Ordinal);
        var result = new List<T>();
        foreach (var item in items)
        {
            var key = keySelector(item);
            var canonical = canonicalSelector(item);
            if (seen.TryGetValue(key, out var existingCanonical))
            {
                if (!string.Equals(
                    existingCanonical, canonical, StringComparison.Ordinal))
                {
                    throw new InvalidOperationException(
                        $"Invariant violation: duplicate {itemKind} identifier " +
                        $"'{key}' carries different content.");
                }

                continue;
            }

            seen.Add(key, canonical);
            result.Add(item);
        }

        return result;
    }

    public static string ProvenanceCanonical(CandidateWarpProvenance provenance)
    {
        ArgumentNullException.ThrowIfNull(provenance);
        return string.Join(Separator,
            provenance.SourceKind.ToString(),
            provenance.SourceIdentifier,
            provenance.AvailableAtTick.ToString(CultureInfo.InvariantCulture),
            provenance.IsPersonEvidence.ToString(),
            provenance.IsDeviceOnlyEvidence.ToString(),
            provenance.EvidenceBoundaryState.ToString(),
            provenance.Visibility.ToString(),
            EncodeList(provenance.RegionIds
                .OrderBy(regionId => regionId, StringComparer.Ordinal)),
            provenance.RelationKind?.ToString() ?? "null",
            provenance.SourceObservationId ?? "null",
            provenance.SourceTimeWindow is null
                ? "null"
                : Window(provenance.SourceTimeWindow),
            EncodeList(provenance.Participants
                .Select(ParticipantIdentity)
                .OrderBy(item => item, StringComparer.Ordinal)),
            EncodeList(provenance.InteractionProvenance
                .Select(item => $"{item.Kind}:{item.SourceIdentifier}")
                .OrderBy(item => item, StringComparer.Ordinal)));
    }

    public static string StateCanonical(CandidateWarpState state)
    {
        ArgumentNullException.ThrowIfNull(state);
        return string.Join(Separator,
            Window(state.TimeWindow),
            state.TemporalKind.ToString(),
            state.EvidenceBoundaryState.ToString(),
            EncodeList(state.RegionIds
                .OrderBy(regionId => regionId, StringComparer.Ordinal)),
            EncodeList(state.Provenance
                .Select(ProvenanceCanonical)
                .OrderBy(item => item, StringComparer.Ordinal)));
    }

    public static string WarpCanonical(CandidateWarp warp)
    {
        ArgumentNullException.ThrowIfNull(warp);
        return string.Join(Separator,
            warp.ScenarioId,
            warp.Seed.ToString(CultureInfo.InvariantCulture),
            warp.TargetEntityId,
            warp.Standing.ToString(),
            warp.ParentWarpId ?? "null",
            EncodeList(warp.States
                .Select(state => state.StateId)
                .OrderBy(item => item, StringComparer.Ordinal)),
            EncodeList(warp.States
                .Select(StateCanonical)
                .OrderBy(item => item, StringComparer.Ordinal)));
    }

    public static string AuditCanonical(ConstraintApplicationAudit audit)
    {
        ArgumentNullException.ThrowIfNull(audit);
        return string.Join(Separator,
            audit.CandidateWarpId,
            audit.ConstraintId,
            audit.SourceObservationId,
            audit.RelationKind.ToString(),
            audit.TargetEntityId,
            audit.ApplicationTick.ToString(CultureInfo.InvariantCulture),
            audit.QueryContextId,
            Window(audit.ConstrainedTimeWindow),
            Window(audit.SourceObservedTimeWindow),
            audit.ConstraintTemporalKind.ToString(),
            EncodeList(audit.SourceParticipants
                .Select(ParticipantIdentity)
                .OrderBy(item => item, StringComparer.Ordinal)),
            audit.EvidenceBoundaryState.ToString(),
            audit.Disposition.ToString(),
            audit.Reason.ToString(),
            audit.CandidateCountBefore.ToString(CultureInfo.InvariantCulture),
            audit.CandidateCountAfter.ToString(CultureInfo.InvariantCulture),
            audit.AlternativesRetained.ToString(),
            audit.ConflictDetected.ToString(),
            EncodeList(audit.SourceAncestryIds
                .OrderBy(item => item, StringComparer.Ordinal)),
            EncodeList(audit.Provenance
                .Select(item => $"{item.Kind}:{item.SourceIdentifier}")
                .OrderBy(item => item, StringComparer.Ordinal)));
    }

    public static string ConstraintCanonical(CrossThreadConstraint constraint)
    {
        ArgumentNullException.ThrowIfNull(constraint);
        return string.Join(Separator,
            constraint.ConstraintId,
            constraint.ScenarioId,
            constraint.Seed.ToString(CultureInfo.InvariantCulture),
            constraint.SourceObservationId,
            constraint.SourceEvidenceIdentifier,
            constraint.TargetEntityId,
            constraint.SourceRelationKind.ToString(),
            EncodeList(constraint.SourceParticipants
                .Select(ParticipantIdentity)
                .OrderBy(item => item, StringComparer.Ordinal)),
            Window(constraint.SourceObservedTimeWindow),
            Window(constraint.ConstrainedTimeWindow),
            EncodeList(constraint.AllowedRegionIds
                .OrderBy(regionId => regionId, StringComparer.Ordinal)),
            constraint.AvailableAtTick.ToString(CultureInfo.InvariantCulture),
            constraint.EvidenceBoundaryState.ToString(),
            constraint.IsPersonEvidence.ToString(),
            constraint.IsDeviceOnlyEvidence.ToString(),
            constraint.DerivationKind.ToString(),
            constraint.Visibility.ToString(),
            EncodeList(constraint.Provenance
                .Select(item => $"{item.Kind}:{item.SourceIdentifier}")
                .OrderBy(item => item, StringComparer.Ordinal)));
    }

    private static string ParticipantIdentity(InteractionParticipant participant) =>
        $"{participant.Role}:{participant.EntityKind}:{participant.EntityId}";

    private static string Window(InteractionTimeWindow window) =>
        $"{window.StartTick.ToString(CultureInfo.InvariantCulture)}-" +
        window.EndTick.ToString(CultureInfo.InvariantCulture);

    private static string EncodeList(IEnumerable<string> items)
    {
        var materialized = items.ToArray();
        return $"{materialized.Length.ToString(CultureInfo.InvariantCulture)}:" +
            string.Join(Separator, materialized);
    }
}
