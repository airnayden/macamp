import DesignSystem
import Foundation
@testable import MacAMP
import Persistence
import Testing
import ViewModels

/// The tooltip that names the scrubber's replay curve must appear if and
/// only if the curve itself is drawing something. A "Most Replayed" label over an
/// empty scrubber names a shape that is not there.
@Suite("ScrubberHeatLabelTests")
struct ScrubberHeatLabelTests {
    // MARK: hasHeat — the same predicate the curve silences itself by

    @Test("no loaded row means no curve to name")
    func nilHeatHasNoContent() {
        #expect(ScrubberHeatLabel.hasHeat(nil) == false)
    }

    @Test("an empty intensity array means no curve to name")
    func emptyHeatHasNoContent() {
        #expect(ScrubberHeatLabel.hasHeat([]) == false)
    }

    @Test("a single bucket cannot span a curve")
    func singleBucketHasNoContent() {
        #expect(ScrubberHeatLabel.hasHeat([1]) == false)
    }

    @Test("an all-zero row draws nothing, so it names nothing")
    func allZeroHasNoContent() {
        #expect(ScrubberHeatLabel.hasHeat([0, 0, 0, 0]) == false)
    }

    @Test("a non-finite row draws nothing, so it names nothing")
    func nonFiniteHasNoContent() {
        #expect(ScrubberHeatLabel.hasHeat([.nan, .infinity]) == false)
    }

    @Test("a row with at least one positive bucket has a curve to name")
    func positiveBucketHasContent() {
        #expect(ScrubberHeatLabel.hasHeat([0, 0.5, 1]))
    }

    // MARK: Parity with the curve

    /// The label must never disagree with `ReplayHeatCurve`'s own silence rule —
    /// they are two renderings of one fact, so they read the SAME predicate.
    @Test("label content agrees with the curve's own content gate")
    func labelAgreesWithCurveGate() {
        let rows: [[Float]] = [
            [],
            [1],
            [0, 0],
            [0, 0.25, 1],
            [.nan, .infinity],
            [0, .nan, 0.75],
        ]
        for row in rows {
            #expect(ScrubberHeatLabel.hasHeat(row) == ReplayHeatGeometry.hasContent(row))
        }
    }

    /// The producer's own gate feeds this one: a row the view model rejects as
    /// untrustworthy resolves to `nil`, and a `nil` row is never named.
    @Test("a row the view model rejects is never named")
    func untrustworthyRowIsNeverCaptioned() throws {
        let record = try makeHeatRecord(totalPasses: 1, peakBucketCount: 1)
        let normalized = ScrubberHeatViewModel.normalized(record)

        #expect(normalized == nil)
        #expect(!ScrubberHeatLabel.hasHeat(normalized))
    }

    /// The converse, so the previous test cannot pass by rejecting everything: a row
    /// that clears the trust floor normalizes AND is named.
    @Test("a trustworthy row is named")
    func trustworthyRowIsCaptioned() throws {
        let record = try makeHeatRecord(totalPasses: 4, peakBucketCount: 4)
        let normalized = ScrubberHeatViewModel.normalized(record)

        #expect(normalized != nil)
        #expect(ScrubberHeatLabel.hasHeat(normalized))
    }

    // MARK: Fixtures

    /// A heat row whose bucket 0 carries `peakBucketCount` listens.
    private func makeHeatRecord(totalPasses: Int, peakBucketCount: UInt32) throws -> PlaySegmentHeatRecord {
        var buckets = [UInt32](repeating: 0, count: PlaySegmentHeatRecord.bucketCount)
        buckets[0] = peakBucketCount
        let blob = try PlaySegmentHeatRecord.encodeBuckets(buckets)
        return PlaySegmentHeatRecord(
            profileId: ProfileRecord.guestID,
            trackId: 1,
            durationSeconds: 200,
            bucketCounts: blob,
            totalPasses: totalPasses,
            updatedAt: 0
        )
    }
}
