// AssistantFeedModel — what the Assistant pane's suggestion feed shows.
//
// A projection, not a store: everything here is re-derived on appear and NEVER
// persisted, the same discipline `KaraokeReadyStore` / `KaraokeQueueStore` follow.
//
// The two sources are deliberately different in kind. Auto-mixes are MATERIALISED
// rows (`generatedPlaylist` + an ordinary `playlist`), so the feed lists them and a
// card opens the real playlist. Hygiene findings are computed on the fly and are
// shown only as a COUNT — the card is a teaser, and turning a finding into a change
// stays with the proposal flow, which never writes without an explicit review.
//
// Nothing here runs on a timer. `refreshIfStale` is the assistant-appear seam: it is
// TTL-gated and idempotent, returns immediately when everything is fresh, and is the
// only reason a visit to this pane can write anything at all.
import Foundation
import Observation
import Services

struct AssistantFeedSources: Equatable {
    let profileId: Int64
    let hasAssistant: Bool
    /// The mixes are playlists too, and MacAMP may still be making them.
    let playlistsRevision: Int
    let checksLibrary: Bool
}

@MainActor
@Observable
final class AssistantFeedModel {
    /// Ceiling on the hygiene pass this card summarises. The pass caps itself at
    /// `LibraryHygieneService.maxFindings`; asking for that much makes the number on
    /// the card the same number the proposal flow would work from.
    static let hygieneLimit = LibraryHygieneService.maxFindings

    private(set) var autoMixes: [GeneratedPlaylistSummary] = []
    private(set) var rediscovery: [GeneratedPlaylistSummary] = []

    /// Findings the hygiene pass counted, or `nil` when it did not run (bundle off,
    /// or the pass failed). `0` is a real answer — "your library looks tidy" — and
    /// must stay distinguishable from "not measured".
    private(set) var hygieneFindingCount: Int?
    /// The same findings by kind; a kind without any is missing.
    private(set) var hygieneKinds: [HygieneDetailModel.SectionKind: Int] = [:]

    private(set) var isLoading = false

    var isEmpty: Bool {
        autoMixes.isEmpty && rediscovery.isEmpty && hygieneFindingCount == nil
    }

    /// Reads everything again.
    ///
    /// Whoever cancels a reading has started another one, which may well finish first. A
    /// cancelled reading therefore changes nothing: it has found nothing only because it was
    /// stopped, and would put that in the place of what the other one found.
    ///
    /// - Returns: whether a mix was made or filled anew, which changes the playlists.
    @discardableResult
    func load(
        profileId: Int64,
        generated: (any GeneratedPlaylistProviding)?,
        hygiene: (any LibraryHygieneProviding)?
    ) async -> Bool {
        isLoading = true
        let madeMixes = await loadGeneratedPlaylists(profileId: profileId, generated: generated)
        await loadHygieneCount(profileId: profileId, hygiene: hygiene)
        if !Task.isCancelled { isLoading = false }
        return madeMixes
    }
}

// MARK: - Sources

private extension AssistantFeedModel {
    func loadGeneratedPlaylists(profileId: Int64, generated: (any GeneratedPlaylistProviding)?) async -> Bool {
        guard let generated else {
            assign(autoMixes: [], rediscovery: [])
            return false
        }
        let made = await (try? generated.refreshIfStale(profileId: profileId)) ?? []
        let summaries = await (try? generated.generatedPlaylists(profileId: profileId)) ?? []
        guard !Task.isCancelled else { return !made.isEmpty }
        assign(
            autoMixes: summaries.filter { $0.kind != .rediscovery },
            rediscovery: summaries.filter { $0.kind == .rediscovery }
        )
        return !made.isEmpty
    }

    func loadHygieneCount(profileId: Int64, hygiene: (any LibraryHygieneProviding)?) async {
        guard let hygiene else {
            set(findings: nil)
            return
        }
        let findings = try? await hygiene.findings(profileId: profileId, limit: Self.hygieneLimit)
        guard !Task.isCancelled else { return }
        set(findings: findings)
    }

    /// Observation notifies on a same-value write, so every mirror is equality-guarded
    /// (the macOS shell's measured `@Observable` rule) — a re-appear that finds the
    /// same feed invalidates no view.
    func assign(
        autoMixes newAutoMixes: [GeneratedPlaylistSummary],
        rediscovery newRediscovery: [GeneratedPlaylistSummary]
    ) {
        if autoMixes != newAutoMixes { autoMixes = newAutoMixes }
        if rediscovery != newRediscovery { rediscovery = newRediscovery }
    }

    func set(findings: [HygieneFinding]?) {
        if hygieneFindingCount != findings?.count { hygieneFindingCount = findings?.count }
        let kinds = HygieneDetailModel.SectionKind.counts(of: findings ?? [])
        if hygieneKinds != kinds { hygieneKinds = kinds }
    }
}
