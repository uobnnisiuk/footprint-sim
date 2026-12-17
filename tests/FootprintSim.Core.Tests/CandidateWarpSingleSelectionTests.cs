using FootprintSim.Evidence;
using FootprintSim.Hazards;
using FootprintSim.Interactions;
using FootprintSim.Interactions.CandidateWarps;
using FootprintSim.Serialization;
using Xunit;

namespace FootprintSim.Core.Tests;

// FP-12 CandidateWarp single-selection proposal v2-v4: prerequisite tests
// T-CW1 to T-CW7. These tests were authored with the v4 implementation and
// have not been executed in the authoring environment (no dotnet SDK);
// their first execution is part of the K8 verification step.
public sealed class CandidateWarpSingleSelectionTests
{
    // T-CW1 (D): two sources tied at the latest (SourceEndTick, state
    // EndTick) pair both contribute to previousStates. The expected result
    // is fixed in advance: the preferred set at the receipt tick contains
    // both tied regions (x from one source, y from the other) and excludes
    // z, which no tied source attests. Swapping which source identifier
    // carries which region must not change the result.
    // Fixture note (2026-12-15 attribution): the receipt is applied at
    // tick 5, not at its own tick 4. Applying at tick 4 would make it a
    // direct-current confirmation, which by the established semantics
    // stands on its own and never passes through the previousStates
    // verification this test exists to exercise.
    [Fact]
    public void TCw1_TiedLatestEncounterSourcesBothContribute()
    {
        var first = Apply(
            TieWarp("obs-alpha", "obs-beta"),
            [DerivedConstraint(
                EvidenceState.Confirmed, InteractionTimeWindow.At(4),
                ["x", "y", "z"], 4, "tie-new-receipt")],
            5);
        var swapped = Apply(
            TieWarp("obs-beta", "obs-alpha"),
            [DerivedConstraint(
                EvidenceState.Confirmed, InteractionTimeWindow.At(4),
                ["x", "y", "z"], 4, "tie-new-receipt")],
            5);

        Assert.Contains("x", first.CandidateWarps.PreferredRegionIdsAt(4));
        Assert.Contains("y", first.CandidateWarps.PreferredRegionIdsAt(4));
        Assert.DoesNotContain("z", first.CandidateWarps.PreferredRegionIdsAt(4));
        Assert.Equal(
            first.CandidateWarps.PreferredRegionIdsAt(4),
            swapped.CandidateWarps.PreferredRegionIdsAt(4));
        Assert.Equal(
            first.CandidateWarps.CandidateRegionIdsAt(4),
            swapped.CandidateWarps.CandidateRegionIdsAt(4));
    }

    // T-CW2 (D): the ordinary single-source case is unchanged - only the
    // single latest source's region is verified. Applied at tick 5 for
    // the same direct-current reason as T-CW1 (see its fixture note).
    [Fact]
    public void TCw2_SingleLatestEncounterSourceUnchanged()
    {
        var result = Apply(
            TieWarp("obs-alpha", null),
            [DerivedConstraint(
                EvidenceState.Confirmed, InteractionTimeWindow.At(4),
                ["x", "y", "z"], 4, "tie-new-receipt")],
            5);

        Assert.Contains("x", result.CandidateWarps.PreferredRegionIdsAt(4));
        Assert.DoesNotContain("y", result.CandidateWarps.PreferredRegionIdsAt(4));
        Assert.DoesNotContain("z", result.CandidateWarps.PreferredRegionIdsAt(4));
    }

    // T-CW3a: the lemma behind content-derived IDs, tested as a
    // counterexample search (proposal v3 section 4): varying any single
    // state component changes the StateId, and varying any single
    // provenance component changes its StableIdentity. The provenance
    // enumeration includes SourceIdentifier, EvidenceBoundaryState,
    // RegionIds and SourceKind, which v2's list had omitted.
    [Fact]
    public void TCw3a_SingleComponentChangesAlterIdentity()
    {
        var baseProvenance = Provenance(
            CandidateWarpSourceKind.CrossThreadObservation, "prov-base", 5,
            true, false, EvidenceState.Confirmed, ["r1"],
            InteractionRelationKind.PersonPersonEncounter, "obs-base",
            InteractionTimeWindow.At(3),
            [Participant(TargetPersonId, InteractionEntityKind.Person)],
            [new InteractionProvenance(
                InteractionProvenanceKind.WorldEvent, "evt-base")]);
        var provenanceVariants = new[]
        {
            Provenance(
                CandidateWarpSourceKind.PersonObservation, "prov-base", 5,
                true, false, EvidenceState.Confirmed, ["r1"],
                InteractionRelationKind.PersonPersonEncounter, "obs-base",
                InteractionTimeWindow.At(3),
                [Participant(TargetPersonId, InteractionEntityKind.Person)],
                [new InteractionProvenance(
                    InteractionProvenanceKind.WorldEvent, "evt-base")]),
            Provenance(
                CandidateWarpSourceKind.CrossThreadObservation, "prov-other", 5,
                true, false, EvidenceState.Confirmed, ["r1"],
                InteractionRelationKind.PersonPersonEncounter, "obs-base",
                InteractionTimeWindow.At(3),
                [Participant(TargetPersonId, InteractionEntityKind.Person)],
                [new InteractionProvenance(
                    InteractionProvenanceKind.WorldEvent, "evt-base")]),
            Provenance(
                CandidateWarpSourceKind.CrossThreadObservation, "prov-base", 6,
                true, false, EvidenceState.Confirmed, ["r1"],
                InteractionRelationKind.PersonPersonEncounter, "obs-base",
                InteractionTimeWindow.At(3),
                [Participant(TargetPersonId, InteractionEntityKind.Person)],
                [new InteractionProvenance(
                    InteractionProvenanceKind.WorldEvent, "evt-base")]),
            Provenance(
                CandidateWarpSourceKind.CrossThreadObservation, "prov-base", 5,
                false, false, EvidenceState.Confirmed, ["r1"],
                InteractionRelationKind.PersonPersonEncounter, "obs-base",
                InteractionTimeWindow.At(3),
                [Participant(TargetPersonId, InteractionEntityKind.Person)],
                [new InteractionProvenance(
                    InteractionProvenanceKind.WorldEvent, "evt-base")]),
            Provenance(
                CandidateWarpSourceKind.CrossThreadObservation, "prov-base", 5,
                false, true, EvidenceState.Confirmed, ["r1"],
                InteractionRelationKind.PersonPersonEncounter, "obs-base",
                InteractionTimeWindow.At(3),
                [Participant(TargetPersonId, InteractionEntityKind.Person)],
                [new InteractionProvenance(
                    InteractionProvenanceKind.WorldEvent, "evt-base")]),
            Provenance(
                CandidateWarpSourceKind.CrossThreadObservation, "prov-base", 5,
                true, false, EvidenceState.SupportedButUncertain, ["r1"],
                InteractionRelationKind.PersonPersonEncounter, "obs-base",
                InteractionTimeWindow.At(3),
                [Participant(TargetPersonId, InteractionEntityKind.Person)],
                [new InteractionProvenance(
                    InteractionProvenanceKind.WorldEvent, "evt-base")]),
            Provenance(
                CandidateWarpSourceKind.CrossThreadObservation, "prov-base", 5,
                true, false, EvidenceState.Confirmed, ["r1"],
                InteractionRelationKind.PersonPersonEncounter, "obs-base",
                InteractionTimeWindow.At(3),
                [Participant(TargetPersonId, InteractionEntityKind.Person)],
                [new InteractionProvenance(
                    InteractionProvenanceKind.WorldEvent, "evt-base")],
                InteractionVisibility.PrivateEvidence),
            Provenance(
                CandidateWarpSourceKind.CrossThreadObservation, "prov-base", 5,
                true, false, EvidenceState.Confirmed, ["r2"],
                InteractionRelationKind.PersonPersonEncounter, "obs-base",
                InteractionTimeWindow.At(3),
                [Participant(TargetPersonId, InteractionEntityKind.Person)],
                [new InteractionProvenance(
                    InteractionProvenanceKind.WorldEvent, "evt-base")]),
            Provenance(
                CandidateWarpSourceKind.CrossThreadObservation, "prov-base", 5,
                true, false, EvidenceState.Confirmed, ["r1"],
                null, "obs-base",
                InteractionTimeWindow.At(3),
                [Participant(TargetPersonId, InteractionEntityKind.Person)],
                [new InteractionProvenance(
                    InteractionProvenanceKind.WorldEvent, "evt-base")]),
            Provenance(
                CandidateWarpSourceKind.CrossThreadObservation, "prov-base", 5,
                true, false, EvidenceState.Confirmed, ["r1"],
                InteractionRelationKind.PersonPersonEncounter, "obs-other",
                InteractionTimeWindow.At(3),
                [Participant(TargetPersonId, InteractionEntityKind.Person)],
                [new InteractionProvenance(
                    InteractionProvenanceKind.WorldEvent, "evt-base")]),
            Provenance(
                CandidateWarpSourceKind.CrossThreadObservation, "prov-base", 5,
                true, false, EvidenceState.Confirmed, ["r1"],
                InteractionRelationKind.PersonPersonEncounter, "obs-base",
                InteractionTimeWindow.At(4),
                [Participant(TargetPersonId, InteractionEntityKind.Person)],
                [new InteractionProvenance(
                    InteractionProvenanceKind.WorldEvent, "evt-base")]),
            Provenance(
                CandidateWarpSourceKind.CrossThreadObservation, "prov-base", 5,
                true, false, EvidenceState.Confirmed, ["r1"],
                InteractionRelationKind.PersonPersonEncounter, "obs-base",
                InteractionTimeWindow.At(3),
                [Participant("person-b", InteractionEntityKind.Person)],
                [new InteractionProvenance(
                    InteractionProvenanceKind.WorldEvent, "evt-base")]),
            Provenance(
                CandidateWarpSourceKind.CrossThreadObservation, "prov-base", 5,
                true, false, EvidenceState.Confirmed, ["r1"],
                InteractionRelationKind.PersonPersonEncounter, "obs-base",
                InteractionTimeWindow.At(3),
                [Participant(TargetPersonId, InteractionEntityKind.Person)],
                [new InteractionProvenance(
                    InteractionProvenanceKind.WorldEvent, "evt-other")])
        };
        var identities = provenanceVariants
            .Select(item => item.StableIdentity())
            .Append(baseProvenance.StableIdentity())
            .ToArray();
        Assert.Equal(identities.Length, identities.Distinct().Count());

        var baseState = BuildState(
            new InteractionTimeWindow(2, 4),
            CandidateWarpTemporalKind.StateInterval, ["r1"],
            EvidenceState.Confirmed, [baseProvenance]);
        var stateVariants = new[]
        {
            BuildState(
                new InteractionTimeWindow(2, 5),
                CandidateWarpTemporalKind.StateInterval, ["r1"],
                EvidenceState.Confirmed, [baseProvenance]),
            BuildState(
                new InteractionTimeWindow(2, 4),
                CandidateWarpTemporalKind.StateInterval, ["r2"],
                EvidenceState.Confirmed, [baseProvenance]),
            BuildState(
                new InteractionTimeWindow(2, 4),
                CandidateWarpTemporalKind.StateInterval, ["r1"],
                EvidenceState.SupportedButUncertain, [baseProvenance]),
            BuildState(
                new InteractionTimeWindow(2, 4),
                CandidateWarpTemporalKind.StateInterval, ["r1"],
                EvidenceState.Confirmed, [provenanceVariants[1]]),
            BuildState(
                InteractionTimeWindow.At(2),
                CandidateWarpTemporalKind.StateInterval, ["r1"],
                EvidenceState.Confirmed, [baseProvenance]),
            BuildState(
                InteractionTimeWindow.At(2),
                CandidateWarpTemporalKind.EventPoint, ["r1"],
                EvidenceState.Confirmed, [baseProvenance])
        };
        var stateIds = stateVariants
            .Select(item => item.StateId)
            .Append(baseState.StateId)
            .ToArray();
        Assert.Equal(stateIds.Length, stateIds.Distinct().Count());
    }

    // T-CW3b: the exception helper itself. Same identifier with the same
    // canonical content (separate instances, separate list objects) folds
    // to one entry; same identifier with different content throws. Both
    // directions are required (proposal v3 section 2, no code-review
    // substitute). Audits are covered explicitly (proposal v4 section 2).
    [Fact]
    public void TCw3b_DuplicateIdentifierHandling()
    {
        var provenance = Provenance(
            CandidateWarpSourceKind.LastConfirmed, "tcw3b-source", 0,
            true, false, EvidenceState.Confirmed, ["a"]);
        var state = new CandidateWarpState(
            "state-tcw3b", InteractionTimeWindow.At(1),
            CandidateWarpTemporalKind.EventPoint, ["a"],
            EvidenceState.Confirmed, [provenance]);
        var stateCopy = new CandidateWarpState(
            "state-tcw3b", InteractionTimeWindow.At(1),
            CandidateWarpTemporalKind.EventPoint, ["a"],
            EvidenceState.Confirmed,
            [Provenance(
                CandidateWarpSourceKind.LastConfirmed, "tcw3b-source", 0,
                true, false, EvidenceState.Confirmed, ["a"])]);
        var stateDifferent = new CandidateWarpState(
            "state-tcw3b", InteractionTimeWindow.At(1),
            CandidateWarpTemporalKind.EventPoint, ["b"],
            EvidenceState.Confirmed, [provenance]);

        var folded = CandidateWarpInvariant.DeduplicateByKey(
            [state, stateCopy], item => item.StateId,
            CandidateWarpInvariant.StateCanonical, "candidate warp state");
        Assert.Single(folded);
        Assert.Throws<InvalidOperationException>(() =>
            CandidateWarpInvariant.DeduplicateByKey(
                [state, stateDifferent], item => item.StateId,
                CandidateWarpInvariant.StateCanonical, "candidate warp state"));

        var warp = new CandidateWarp(
            "warp-tcw3b", ScenarioId, Seed, TargetPersonId,
            CandidateWarpStanding.Preferred, null, [state]);
        var warpDifferent = new CandidateWarp(
            "warp-tcw3b", ScenarioId, Seed, TargetPersonId,
            CandidateWarpStanding.OuterPlausible, null, [state]);
        Assert.Throws<InvalidOperationException>(() =>
            CandidateWarpInvariant.DeduplicateByKey(
                [warp, warpDifferent], item => item.WarpId,
                CandidateWarpInvariant.WarpCanonical, "candidate warp"));

        var audit = BuildAudit("audit-tcw3b",
            ConstraintApplicationDisposition.Narrow);
        var auditDifferent = BuildAudit("audit-tcw3b",
            ConstraintApplicationDisposition.Branch);
        Assert.Single(CandidateWarpInvariant.DeduplicateByKey(
            [audit, BuildAudit("audit-tcw3b",
                ConstraintApplicationDisposition.Narrow)],
            item => item.AuditId,
            CandidateWarpInvariant.AuditCanonical,
            "constraint application audit"));
        Assert.Throws<InvalidOperationException>(() =>
            CandidateWarpInvariant.DeduplicateByKey(
                [audit, auditDifferent], item => item.AuditId,
                CandidateWarpInvariant.AuditCanonical,
                "constraint application audit"));

        // Provenance whose StableIdentity collides through the plain
        // string join (a single region "a|b" versus regions "a" and "b")
        // still carries different canonical content and must throw.
        var joined = Provenance(
            CandidateWarpSourceKind.LastConfirmed, "tcw3b-join", 0,
            true, false, EvidenceState.Confirmed, ["a|b"]);
        var split = Provenance(
            CandidateWarpSourceKind.LastConfirmed, "tcw3b-join", 0,
            true, false, EvidenceState.Confirmed, ["a", "b"]);
        Assert.Equal(joined.StableIdentity(), split.StableIdentity());
        Assert.Throws<InvalidOperationException>(() =>
            CandidateWarpInvariant.DeduplicateByKey(
                [joined, split], item => item.StableIdentity(),
                CandidateWarpInvariant.ProvenanceCanonical,
                "candidate warp provenance"));
    }

    // T-CW4 (E): inventory with the constraint-unit drop definition of
    // proposal v3 section 3. The eligible set is enumerated independently
    // here (the same public filter the applicator documents), and a
    // constraint counts as dropped when no audit references its
    // (SourceObservationId, ConstraintId) pair and it was not applied.
    // The fixture fixes the expected post-fix outcome in advance: the
    // distinct-content constraint from the same source is applied (no
    // DuplicateSourceObservation audit for it), the exact duplicate is a
    // NoOp, and the drop count is zero.
    [Fact]
    public void TCw4_SameSourceDistinctContentAllAppliedAndNoDrops()
    {
        var first = DirectConstraint(
            "ctc-tcw4-1", "shared-obs", InteractionTimeWindow.At(2), ["a"], 2);
        var distinct = DirectConstraint(
            "ctc-tcw4-2", "shared-obs", InteractionTimeWindow.At(3), ["b"], 3);
        var duplicate = DirectConstraint(
            "ctc-tcw4-1", "shared-obs", InteractionTimeWindow.At(2), ["a"], 2);
        var constraints = new[] { first, distinct, duplicate };
        const long queryTick = 10;

        var eligible = constraints
            .Where(constraint =>
                string.Equals(constraint.ScenarioId, ScenarioId,
                    StringComparison.Ordinal) &&
                constraint.Seed == Seed &&
                string.Equals(constraint.TargetEntityId, TargetPersonId,
                    StringComparison.Ordinal) &&
                constraint.Visibility == InteractionVisibility.PublicEvidence &&
                constraint.AvailableAtTick <= queryTick)
            .Select(constraint =>
                (constraint.SourceObservationId, constraint.ConstraintId))
            .Distinct()
            .ToArray();

        var result = Apply(BroadWarp(), constraints, queryTick);

        var recorded = result.Audits
            .Select(audit => (audit.SourceObservationId, audit.ConstraintId))
            .Distinct()
            .ToArray();
        var drops = eligible.Except(recorded).ToArray();
        Assert.Empty(drops);
        Assert.Contains(result.Audits, audit =>
            audit.ConstraintId == "ctc-tcw4-2" &&
            audit.Reason != ConstraintApplicationReason.DuplicateSourceObservation);
        Assert.DoesNotContain(result.Audits, audit =>
            audit.ConstraintId == "ctc-tcw4-2" &&
            audit.Reason == ConstraintApplicationReason.DuplicateSourceObservation);
        Assert.Contains(result.Audits, audit =>
            audit.ConstraintId == "ctc-tcw4-1" &&
            audit.Reason == ConstraintApplicationReason.DuplicateSourceObservation);
    }

    // T-CW5a: arrival/input order must not change the final result
    // (candidate sets, preferred, outer, and the audit content as a set),
    // across the whole applicator rather than only the D path.
    [Fact]
    public void TCw5a_InputOrderDoesNotChangeResult()
    {
        var first = DirectConstraint(
            "ctc-tcw5-1", "obs-tcw5-a", InteractionTimeWindow.At(2), ["a"], 2);
        var second = DirectConstraint(
            "ctc-tcw5-2", "obs-tcw5-b", InteractionTimeWindow.At(3), ["b"], 3);

        var forward = Apply(BroadWarp(), [first, second], 10);
        var reversed = Apply(BroadWarp(), [second, first], 10);

        Assert.Equal(
            JsonDefaults.Serialize(forward.CandidateWarps),
            JsonDefaults.Serialize(reversed.CandidateWarps));
        Assert.Equal(
            AuditKeys(forward),
            AuditKeys(reversed));
    }

    // T-CW5b: renaming measurement for the single-source case. With one
    // source group and no composition-order ambiguity (G/K), renaming the
    // SourceObservationId and ConstraintId must leave the candidate,
    // preferred and outer sets unchanged. Multi-source rename sensitivity
    // through the canonical orders G and K is measured in the section 6
    // re-measurement, not asserted here (proposal v2 section 1.1 (b)).
    [Fact]
    public void TCw5b_RenamingSingleSourceDoesNotChangeCandidates()
    {
        var original = DirectConstraint(
            "ctc-name-1", "obs-name-1", InteractionTimeWindow.At(2), ["a"], 2);
        var renamed = DirectConstraint(
            "ctc-name-2", "obs-name-2", InteractionTimeWindow.At(2), ["a"], 2);

        var before = Apply(BroadWarp(), [original], 10);
        var after = Apply(BroadWarp(), [renamed], 10);

        Assert.Equal(
            before.CandidateWarps.CandidateRegionIdsAt(10),
            after.CandidateWarps.CandidateRegionIdsAt(10));
        Assert.Equal(
            before.CandidateWarps.PreferredRegionIdsAt(10),
            after.CandidateWarps.PreferredRegionIdsAt(10));
        Assert.Equal(
            before.CandidateWarps.OuterPlausibleRegionIdsAt(10),
            after.CandidateWarps.OuterPlausibleRegionIdsAt(10));
    }

    // T-CW6 (L): provenance sharing a SourceObservationId but carrying
    // different RegionIds must all take part in the intersection. The two
    // Confirmed exact facts below share "shared-obs" and attest {a, b} and
    // {a, c}; the fixed expectation is that only "a" survives into the
    // preferred anchor. Keeping only the first fact (the pre-fix
    // DistinctBy on SourceObservationId) would wrongly retain b or c.
    [Fact]
    public void TCw6_SameObservationDistinctProvenanceAllIntersect()
    {
        var prior = new PublicCandidateWarpStateDefinition
        {
            TimeWindow = InteractionTimeWindow.At(0),
            TemporalKind = CandidateWarpTemporalKind.EventPoint,
            RegionIds = ["p"],
            EvidenceBoundaryState = EvidenceState.Confirmed,
            Provenance =
            [
                Provenance(
                    CandidateWarpSourceKind.CrossThreadObservation,
                    "prior-fact", 0, true, false, EvidenceState.Confirmed,
                    ["p"], InteractionRelationKind.PersonPersonEncounter,
                    "prior-obs", InteractionTimeWindow.At(0),
                    [Participant(TargetPersonId, InteractionEntityKind.Person)])
            ]
        };
        var facts = new PublicCandidateWarpStateDefinition
        {
            TimeWindow = InteractionTimeWindow.At(5),
            TemporalKind = CandidateWarpTemporalKind.EventPoint,
            RegionIds = ["q"],
            EvidenceBoundaryState = EvidenceState.Confirmed,
            Provenance =
            [
                Provenance(
                    CandidateWarpSourceKind.CrossThreadObservation,
                    "shared-fact-1", 5, true, false, EvidenceState.Confirmed,
                    ["a", "b"], InteractionRelationKind.PersonPersonEncounter,
                    "shared-obs", InteractionTimeWindow.At(5),
                    [Participant(TargetPersonId, InteractionEntityKind.Person)]),
                Provenance(
                    CandidateWarpSourceKind.CrossThreadObservation,
                    "shared-fact-2", 5, true, false, EvidenceState.Confirmed,
                    ["a", "c"], InteractionRelationKind.PersonPersonEncounter,
                    "shared-obs", InteractionTimeWindow.At(5),
                    [Participant(TargetPersonId, InteractionEntityKind.Person)])
            ]
        };
        var warp = PublicCandidateWarpFactory.Create(
            ScenarioId, Seed, TargetPersonId, [prior, facts],
            CandidateWarpStanding.Preferred);
        var weak = DerivedConstraint(
            EvidenceState.SupportedButUncertain, InteractionTimeWindow.At(5),
            ["z"], 5, "tcw6-weak-receipt");

        var result = Apply(warp, [weak], 5);

        Assert.Equal(["a"], result.CandidateWarps.PreferredRegionIdsAt(5));
    }

    // T-CW7 (proposal v4 section 1): duplicate content supplied as
    // separate instances folds to one entry in CreateState and CreateWarp,
    // and the derived StateId / WarpId match the single-instance values.
    // A same-key, different-content pair throws instead.
    [Fact]
    public void TCw7_DuplicateInstancesFoldAndIdsAreStable()
    {
        var provenance = Provenance(
            CandidateWarpSourceKind.LastConfirmed, "tcw7-source", 0,
            true, false, EvidenceState.Confirmed, ["a"]);
        var provenanceCopy = Provenance(
            CandidateWarpSourceKind.LastConfirmed, "tcw7-source", 0,
            true, false, EvidenceState.Confirmed, ["a"]);

        var single = BuildState(
            InteractionTimeWindow.At(1), CandidateWarpTemporalKind.EventPoint,
            ["a"], EvidenceState.Confirmed, [provenance]);
        var doubled = BuildState(
            InteractionTimeWindow.At(1), CandidateWarpTemporalKind.EventPoint,
            ["a"], EvidenceState.Confirmed, [provenance, provenanceCopy]);
        Assert.Single(doubled.Provenance);
        Assert.Equal(single.StateId, doubled.StateId);

        var singleWarp = CandidateWarpNormalization.CreateWarp(
            ScenarioId, Seed, TargetPersonId, CandidateWarpStanding.Preferred,
            null, [single], "tcw7");
        var doubledWarp = CandidateWarpNormalization.CreateWarp(
            ScenarioId, Seed, TargetPersonId, CandidateWarpStanding.Preferred,
            null, [single, doubled], "tcw7");
        Assert.Single(doubledWarp.States);
        Assert.Equal(singleWarp.WarpId, doubledWarp.WarpId);

        var conflicting = new CandidateWarpState(
            single.StateId, InteractionTimeWindow.At(1),
            CandidateWarpTemporalKind.EventPoint, ["b"],
            EvidenceState.Confirmed, [provenance]);
        Assert.Throws<InvalidOperationException>(() =>
            CandidateWarpNormalization.CreateWarp(
                ScenarioId, Seed, TargetPersonId,
                CandidateWarpStanding.Preferred, null,
                [single, conflicting], "tcw7"));
    }

    private static string[] AuditKeys(CandidateWarpApplicationResult result) =>
        result.Audits
            .Select(audit =>
                $"{audit.ConstraintId}:{audit.Disposition}:{audit.Reason}")
            .OrderBy(item => item, StringComparer.Ordinal)
            .ToArray();

    private static CandidateWarpSet TieWarp(string obsForX, string? obsForY)
    {
        var definitions = new List<PublicCandidateWarpStateDefinition>
        {
            new()
            {
                TimeWindow = new InteractionTimeWindow(0, 10),
                TemporalKind = CandidateWarpTemporalKind.StateInterval,
                RegionIds = ["x", "y", "z"],
                EvidenceBoundaryState = EvidenceState.SupportedButUncertain,
                Provenance =
                [
                    Provenance(
                        CandidateWarpSourceKind.LastConfirmed, "tie-broad", 0,
                        false, false, EvidenceState.SupportedButUncertain,
                        ["x", "y", "z"])
                ]
            },
            new()
            {
                TimeWindow = InteractionTimeWindow.At(2),
                TemporalKind = CandidateWarpTemporalKind.EventPoint,
                RegionIds = ["x"],
                EvidenceBoundaryState = EvidenceState.Confirmed,
                Provenance = [CrossProvenance(obsForX, "x")]
            }
        };
        if (obsForY is not null)
        {
            definitions.Add(new PublicCandidateWarpStateDefinition
            {
                TimeWindow = InteractionTimeWindow.At(2),
                TemporalKind = CandidateWarpTemporalKind.EventPoint,
                RegionIds = ["y"],
                EvidenceBoundaryState = EvidenceState.Confirmed,
                Provenance = [CrossProvenance(obsForY, "y")]
            });
        }

        return PublicCandidateWarpFactory.Create(
            ScenarioId, Seed, TargetPersonId, definitions,
            CandidateWarpStanding.Preferred);
    }

    private static CandidateWarpSet BroadWarp() =>
        PublicCandidateWarpFactory.Create(
            ScenarioId, Seed, TargetPersonId,
            [
                new PublicCandidateWarpStateDefinition
                {
                    TimeWindow = new InteractionTimeWindow(0, 10),
                    TemporalKind = CandidateWarpTemporalKind.StateInterval,
                    RegionIds = ["a", "b"],
                    EvidenceBoundaryState = EvidenceState.SupportedButUncertain,
                    Provenance =
                    [
                        Provenance(
                            CandidateWarpSourceKind.LastConfirmed, "broad-source",
                            0, false, false, EvidenceState.SupportedButUncertain,
                            ["a", "b"])
                    ]
                }
            ]);

    private static CandidateWarpProvenance CrossProvenance(
        string sourceObservationId, string region) =>
        Provenance(
            CandidateWarpSourceKind.CrossThreadObservation,
            $"tie-{sourceObservationId}", 2, true, false,
            EvidenceState.Confirmed, [region],
            InteractionRelationKind.PersonPersonEncounter, sourceObservationId,
            InteractionTimeWindow.At(2),
            [
                Participant(TargetPersonId, InteractionEntityKind.Person),
                Participant("person-b", InteractionEntityKind.Person)
            ]);

    private static CandidateWarpState BuildState(
        InteractionTimeWindow window,
        CandidateWarpTemporalKind temporalKind,
        IReadOnlyList<string> regions,
        EvidenceState evidence,
        IReadOnlyList<CandidateWarpProvenance> provenance) =>
        CandidateWarpNormalization.CreateState(
            ScenarioId, Seed, TargetPersonId,
            new PublicCandidateWarpStateDefinition
            {
                TimeWindow = window,
                TemporalKind = temporalKind,
                RegionIds = regions,
                EvidenceBoundaryState = evidence,
                Provenance = provenance
            });

    private static ConstraintApplicationAudit BuildAudit(
        string auditId, ConstraintApplicationDisposition disposition) =>
        new(
            auditId, "warp-a", "ctc-a", "obs-a",
            InteractionRelationKind.PersonPersonEncounter, TargetPersonId,
            10, "fixture-public-search",
            InteractionTimeWindow.At(2), InteractionTimeWindow.At(2),
            ConstraintTemporalKind.ExactTick,
            [Participant(TargetPersonId, InteractionEntityKind.Person)],
            EvidenceState.Confirmed, disposition,
            ConstraintApplicationReason.Applied, 2, 1, true, false,
            ["obs-a"],
            [new InteractionProvenance(
                InteractionProvenanceKind.ExternalSource, "fixture-witness")]);

    private static CrossThreadConstraint DirectConstraint(
        string constraintId,
        string sourceObservationId,
        InteractionTimeWindow window,
        IReadOnlyList<string> regions,
        long availableAtTick) =>
        new(
            constraintId, ScenarioId, Seed, sourceObservationId,
            "evidence-" + sourceObservationId, TargetPersonId,
            InteractionRelationKind.PersonPersonEncounter,
            [
                Participant(TargetPersonId, InteractionEntityKind.Person),
                Participant("person-b", InteractionEntityKind.Person)
            ],
            window, window, regions, availableAtTick,
            EvidenceState.Confirmed, true, false,
            CrossThreadConstraintDerivationKind.PersonEncounterCoLocation,
            InteractionVisibility.PublicEvidence,
            [new InteractionProvenance(
                InteractionProvenanceKind.ExternalSource, "fixture-witness")]);

    private static CrossThreadConstraint DerivedConstraint(
        EvidenceState state,
        InteractionTimeWindow timeWindow,
        IReadOnlyList<string> regionIds,
        long availableAtTick,
        string sourceEvidenceIdentifier)
    {
        var observation = InteractionObservation.Create(
            ScenarioId, Seed, sourceEvidenceIdentifier,
            referencedInteractionId: null,
            InteractionRelationKind.PersonPersonEncounter,
            [
                Participant(TargetPersonId, InteractionEntityKind.Person),
                Participant("person-b", InteractionEntityKind.Person)
            ],
            timeWindow, regionIds, availableAtTick, state,
            isPersonEvidence: true, isDeviceOnlyEvidence: false,
            InteractionVisibility.PublicEvidence,
            [new InteractionProvenance(
                InteractionProvenanceKind.ExternalSource, "fixture-witness")]);
        return Assert.IsType<CrossThreadConstraint>(
            CrossThreadConstraintDeriver.DerivePersonEncounterCoLocation(
                observation, TargetPersonId));
    }

    private static CandidateWarpApplicationResult Apply(
        CandidateWarpSet candidateWarps,
        IEnumerable<CrossThreadConstraint> constraints,
        long currentTick,
        PublicHazardEnvelope? envelope = null) =>
        new CrossThreadConstraintApplicator().Apply(
            candidateWarps, constraints,
            new CandidateWarpAccessContext
            {
                ScenarioId = ScenarioId,
                Seed = Seed,
                TargetEntityId = TargetPersonId,
                CurrentTick = currentTick,
                QueryContextId = "fixture-public-search"
            },
            envelope);

    private static CandidateWarpProvenance Provenance(
        CandidateWarpSourceKind sourceKind,
        string sourceIdentifier,
        long availableAtTick,
        bool isPersonEvidence,
        bool isDeviceOnlyEvidence,
        EvidenceState evidenceBoundaryState,
        IReadOnlyList<string> regionIds,
        InteractionRelationKind? relationKind = null,
        string? sourceObservationId = null,
        InteractionTimeWindow? sourceTimeWindow = null,
        IEnumerable<InteractionParticipant>? participants = null,
        IEnumerable<InteractionProvenance>? interactionProvenance = null,
        InteractionVisibility visibility = InteractionVisibility.PublicEvidence) =>
        CandidateWarpProvenance.Create(
            sourceKind, sourceIdentifier, availableAtTick, isPersonEvidence,
            isDeviceOnlyEvidence, evidenceBoundaryState, regionIds,
            relationKind, sourceObservationId, sourceTimeWindow, participants,
            interactionProvenance, visibility);

    private static InteractionParticipant Participant(
        string entityId, InteractionEntityKind kind) => new(
            entityId, kind, InteractionParticipantRole.EncounterParticipant);

    private const string ScenarioId = "candidate-warp-fixture";
    private const int Seed = 17;
    private const string TargetPersonId = "person-a";
}
