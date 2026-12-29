// ScrubberHeatOverlay — the shell's binding of `ReplayHeatCurve` to the live player.
//
// The backing for a scrubber that carries the replay heatmap: today that is the menu-bar
// mini player's (`MenuBarView`). The player bar shows the same history as a gold bar under
// its wave (`PlayerBarDisplay`). iOS has none, because the reveal is driven by hover, and
// there is no hover there to drive it with.
//
// It is meant to be layered as a `.background { }` of the `PlayerSlider`, which is
// what makes "no heat row ⇒ no layout shift" structural rather than careful: a
// background is sized by its host and occupies no layout space of its own, so the
// scrubber measures identically whether the curve is present, absent, or hidden.
//
// The load is keyed on (active profile, current track) only. A heatmap row is
// written when a listen FLUSHES, so it cannot move mid-track — polling it during
// playback would spend reads observing a value that is by construction constant.
import DesignSystem
import Persistence
import SwiftUI
import ViewModels

struct ScrubberHeatOverlay: View {
    /// Hover or an in-progress scrub — the only two states that reveal the curve.
    var isRevealed: Bool

    /// Reports whether a curve is actually being drawn, so the host can name it
    /// (a tooltip) without duplicating the load. Fires on appearance
    /// and on every change, so a host that starts `false` is corrected once the
    /// row lands. `nil` for hosts that don't name the curve.
    var onHeatChanged: ((Bool) -> Void)?

    @Environment(AppEnvironment.self) private var environment

    @State private var model: ScrubberHeatViewModel?

    var body: some View {
        ReplayHeatCurve(intensities: model?.heat ?? [], isRevealed: isRevealed)
            .task(id: loadKey) { await load() }
            .onChange(of: hasHeat, initial: true) { _, newValue in onHeatChanged?(newValue) }
    }

    /// Whether the loaded row has a shape to draw — read through the shared rule so
    /// what the host captions and what the curve paints can never disagree.
    private var hasHeat: Bool {
        ScrubberHeatLabel.hasHeat(model?.heat)
    }

    private var loadKey: ScrubberHeatLoadKey {
        ScrubberHeatLoadKey(
            profileId: environment.profileService.activeProfile.id ?? ProfileRecord.guestID,
            trackId: environment.player.currentTrack?.trackID
        )
    }

    private func load() async {
        let key = loadKey
        if model == nil {
            model = ScrubberHeatViewModel(repository: PlaySegmentHeatRepository(environment.database))
        }
        await model?.load(profileId: key.profileId, trackId: key.trackId)
    }
}

/// Re-keys `.task` on a track OR profile change — the only two events that can
/// change which heatmap row applies.
struct ScrubberHeatLoadKey: Equatable {
    let profileId: Int64
    let trackId: Int64?
}

/// Whether the "Most Replayed" label naming the curve should be shown.
///
/// The label is a claim ABOUT the curve, so it is gated on the curve's OWN content
/// rule (`ReplayHeatGeometry.hasContent`) rather than on a second, parallel one:
/// captioning a scrubber the curve decided to leave blank would name a shape that
/// is not there.
///
/// A caseless enum of pure statics, off the view, so the rule is assertable from a
/// nonisolated test (`SwiftUI.View` is `@MainActor`, and a static on a conforming
/// type inherits that isolation).
enum ScrubberHeatLabel {
    /// `true` when `intensities` describes a curve the overlay is actually drawing.
    static func hasHeat(_ intensities: [Float]?) -> Bool {
        guard let intensities else { return false }
        return ReplayHeatGeometry.hasContent(intensities)
    }
}

extension View {
    /// Names the replay curve with a tooltip.
    ///
    /// The modifier is applied unconditionally and only its `Text` changes, to an
    /// empty one when there is no curve (which pops no tooltip). Branching instead
    /// would change the host subtree's identity whenever `hasHeat` flips,
    /// discarding `ScrubberHeatOverlay`'s `@State` model and re-reading the row it
    /// had only just loaded.
    func scrubberHeatTooltip(hasHeat: Bool) -> some View {
        help(hasHeat ? Text(MacAMPStrings.playerMostReplayed) : Text(verbatim: ""))
    }
}
