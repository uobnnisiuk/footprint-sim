using System.Reflection;
using FootprintSim.Evidence;
using FootprintSim.Evaluation;
using FootprintSim.Hazards;
using FootprintSim.Interactions;
using FootprintSim.Interactions.CandidateWarps;
using Xunit;

namespace FootprintSim.Core.Tests;

// FP-7 residual (adjudicated 2026-12-16, #188): the output stage must not
// attach a cross-thread / conflicting constraint's provenance to a candidate
// region outside that provenance item's own RegionIds (the constraint's
// AllowedRegionIds). Envelope propagation may carry the state provenance
// forward, but the per-region candidate provenance record must stay accurate:
// a region reached only through an envelope branch is attributed to the
// envelope, not to the constraint.
public sealed class Fp7ProvenanceTests
{
    private const string ScenarioId = "fp7-provenance-fix";
    private const int Seed = 17;
    private const string TargetPersonId = "person-a";

    private static InteractionParticipant Participant(string entityId) =>
        new(entityId, InteractionEntityKind.Person, InteractionParticipantRole.EncounterParticipant);

    private static CrossThreadConstraint MakeConstraint(EvidenceState state, string sourceId)
    {
        var observation = InteractionObservation.Create(
            ScenarioId, Seed, sourceId,
            referencedInteractionId: null,
            InteractionRelationKind.PersonPersonEncounter,
            [Participant(TargetPersonId), Participant("person-b")],
            InteractionTimeWindow.At(2),
            ["a"],
            availableAtTick: 3,
            state,
            isPersonEvidence: true,
            isDeviceOnlyEvidence: false,
            InteractionVisibility.PublicEvidence,
            [new InteractionProvenance(InteractionProvenanceKind.ExternalSource, "fixture-witness")]);
        return CrossThreadConstraintDeriver.DerivePersonEncounterCoLocation(observation, TargetPersonId)
            ?? throw new InvalidOperationException("constraint derivation returned null");
    }

    private static CandidateWarpSet InitialWarp() => PublicCandidateWarpFactory.Create(
        ScenarioId, Seed, TargetPersonId,
        [new PublicCandidateWarpStateDefinition
        {
            TimeWindow = InteractionTimeWindow.At(2),
            TemporalKind = CandidateWarpTemporalKind.EventPoint,
            RegionIds = ["a", "b"],
            EvidenceBoundaryState = EvidenceState.SupportedButUncertain,
            Provenance =
            [
                CandidateWarpProvenance.Create(
                    CandidateWarpSourceKind.VoluntaryReachability, "public-voluntary-model",
                    0, false, false, EvidenceState.SupportedButUncertain, ["a", "b"]),
                CandidateWarpProvenance.Create(
                    CandidateWarpSourceKind.LastConfirmed, "public-last-confirmed",
                    0, true, false, EvidenceState.Confirmed, ["a", "b"])
            ]
        }], CandidateWarpStanding.Preferred);

    private static PublicHazardEnvelope Envelope() => new()
    {
        HazardId = "fp7-envelope",
        SourceRegionId = "a",
        PublishedAtTick = 0,
        Regions = [],
        Branches =
        [
            new PublicHazardBranch
            {
                SourceRegionId = "a", DestinationRegionId = "c",
                MinimumTravelTicks = 2, MaximumTravelTicks = 2,
                TransportType = HazardTransportType.HazardDriven,
                ProvenanceId = "fp7-branch-a-c", PublishedAtTick = 0
            }
        ]
    };

    private static IReadOnlyList<CandidateRegionProvenance> CandidateProvenance(
        CandidateWarpSet warps, long tick)
    {
        var supportType = typeof(CrossThreadConstrainedStrategy).Assembly
            .GetType("FootprintSim.Evaluation.WeftStrategySupport")
            ?? throw new InvalidOperationException("WeftStrategySupport type not found");
        var method = supportType.GetMethod(
            "CandidateProvenance", BindingFlags.Static | BindingFlags.NonPublic | BindingFlags.Public)
            ?? throw new InvalidOperationException("CandidateProvenance method not found");
        return (IReadOnlyList<CandidateRegionProvenance>)method.Invoke(null, [warps, tick])!;
    }

    private static CandidateWarpSet ApplyAndForward(
        EvidenceState state, string sourceId, PublicHazardEnvelope? envelope)
    {
        var constraint = MakeConstraint(state, sourceId);
        var application = new CrossThreadConstraintApplicator().Apply(
            InitialWarp(), [constraint],
            new CandidateWarpAccessContext
            {
                ScenarioId = ScenarioId,
                Seed = Seed,
                TargetEntityId = TargetPersonId,
                CurrentTick = 6,
                QueryContextId = "fp7-provenance-fix"
            },
            envelope);
        return PublicCandidateWarpProjection.ForwardTo(application.CandidateWarps, 6, envelope);
    }

    [Fact]
    public void CrossThreadProvenanceDoesNotAttachOutsideAllowedRegions()
    {
        var constraint = MakeConstraint(EvidenceState.Confirmed, "fp7-encounter-confirmed");
        var forwarded = ApplyAndForward(EvidenceState.Confirmed, "fp7-encounter-confirmed", Envelope());

        // The envelope branch still reaches region c (candidate set unchanged);
        // only its provenance attribution changes.
        Assert.Contains("c", forwarded.CandidateRegionIdsAt(6));
        var provenance = CandidateProvenance(forwarded, 6);
        Assert.DoesNotContain(provenance, item =>
            item.RegionId == "c" &&
            item.SourceKind == CandidateSourceKind.CrossThreadObservation &&
            item.SourceIdentifier == constraint.ConstraintId);
        // Region c keeps a machine-readable provenance record via the envelope.
        Assert.Contains(provenance, item =>
            item.RegionId == "c" && item.SourceKind == CandidateSourceKind.PublicHazardEnvelope);
    }

    [Fact]
    public void CrossThreadProvenanceRemainsInsideAllowedRegions()
    {
        var constraint = MakeConstraint(EvidenceState.Confirmed, "fp7-encounter-confirmed");
        var forwarded = ApplyAndForward(EvidenceState.Confirmed, "fp7-encounter-confirmed", null);

        var provenance = CandidateProvenance(forwarded, 6);
        Assert.Contains(provenance, item =>
            item.RegionId == "a" &&
            item.SourceKind == CandidateSourceKind.CrossThreadObservation &&
            item.SourceIdentifier == constraint.ConstraintId);
    }

    [Fact]
    public void ConflictingProvenanceDoesNotAttachOutsideAllowedRegions()
    {
        var constraint = MakeConstraint(EvidenceState.Conflicting, "fp7-encounter-conflicting");
        var forwarded = ApplyAndForward(EvidenceState.Conflicting, "fp7-encounter-conflicting", Envelope());

        var provenance = CandidateProvenance(forwarded, 6);
        Assert.DoesNotContain(provenance, item =>
            !constraint.AllowedRegionIds.Contains(item.RegionId, StringComparer.Ordinal) &&
            item.SourceKind == CandidateSourceKind.ConflictingObservation &&
            item.SourceIdentifier == constraint.ConstraintId);
    }
}
