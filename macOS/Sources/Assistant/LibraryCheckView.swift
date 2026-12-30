// LibraryCheckView — what the library check found, one card per kind of finding.
//
// It READS ONLY: the pass is a read, the findings are inert values, and the one thing a row
// here can do is put a proposal into the right panel (``ProposalPanel``), which is the only
// surface in the shell that calls `apply`.
//
// ── ONE PROPOSAL AT A TIME ─────────────────────────────────────────────────────
//
// A single finding can be actionable as SEVERAL proposals (one duplicate recording
// listed twice in three playlists is three membership rewrites), and "Look at all" is
// a whole section at once. They are queued and shown one after another
// (`NavigationModel.review(_:then:)`) rather than merged, because merging would produce one
// proposal whose headline could not say what it changes.
//
// ── NOTHING IS LEFT WAITING ────────────────────────────────────────────────────
//
// Filing a proposal is what makes it applicable. Whatever was filed from here and not
// decided is taken back once the panel closes: the finding is still in this list, so a copy
// of it among the assistant's suggestions would only be the same thing twice.
import DesignSystem
import Persistence
import Services
import SwiftUI
import ViewModels

struct LibraryCheckView: View {
    /// The pass to run. `nil` when the hygiene bundle is off — the screen then shows
    /// its empty state rather than an error, because the card that opens it is gated
    /// on the same switch.
    let hygiene: (any LibraryHygieneProviding)?
    let profileId: Int64
    let onClose: () -> Void

    @Environment(AppEnvironment.self) private var environment
    @Environment(NavigationModel.self) private var nav
    @State private var model = HygieneDetailModel()
    @State private var sheets = SongSheets()

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(
                title: String(localized: HygieneDetailStrings.title),
                detail: String(localized: HygieneDetailStrings.subtitle)
            ) {
                EmptyView()
            } buttons: {
                HeaderButton(
                    icon: LibrarySection.assistant.systemImage,
                    title: AssistantPaneStrings.title,
                    action: onClose
                )
                .accessibilityIdentifier("assistant.hygiene.closeButton")
                RightPanelButton()
            }
            content
        }
        .songSheets(sheets) { await load() }
        .task(id: profileId) { await load() }
        .onChange(of: nav.pendingProposal?.id) { _, shown in
            if !model.isReviewing(shown) { settle() }
        }
        .onDisappear(perform: settle)
    }

    @ViewBuilder
    private var content: some View {
        if !model.isEmpty {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(model.sections) { section($0) }
                }
                .padding(.horizontal, ScreenMetrics.inset + 8)
                .padding(.top, 6)
                .padding(.bottom, 16)
            }
            .accessibilityIdentifier("assistant.hygiene.list")
        } else if model.didLoad {
            EmptyScreen(
                icon: "checkmark",
                title: HygieneDetailStrings.emptyTitle,
                message: HygieneDetailStrings.emptyMessage
            )
        } else {
            LoadingScreen()
        }
    }

    @ViewBuilder
    private func section(_ section: HygieneDetailModel.Section) -> some View {
        LibraryCheckHeading(section: section) { review(section.batch) }
            .hiFiCardSlice(isFirst: true, isLast: false)
        ForEach(section.rows) { row in
            let isLast = row.id == section.rows.last?.id
            LibraryCheckRow(
                row: row,
                songs: model.songs,
                isShown: row.proposals.contains { $0.id == nav.pendingProposal?.id },
                onReview: { review(row.proposals) },
                onEdit: { sheets.editTags([$0]) }
            )
            .padding(.horizontal, 10)
            .padding(.bottom, isLast ? 10 : 0)
            .hiFiCardSlice(isFirst: false, isLast: isLast)
            .padding(.bottom, isLast ? 14 : 0)
        }
    }

    private func review(_ proposals: [AIProposal]) {
        guard let assistant = environment.intelligence?.assistant else { return }
        settle()
        model.enqueue(proposals, into: assistant.proposals)
        guard let first = model.dequeue() else { return }
        nav.review(first, then: model.dequeue)
    }

    /// Forgets what was not decided, and looks again if something was saved.
    private func settle() {
        guard let assistant = environment.intelligence?.assistant,
              model.settle(in: assistant.proposals)
        else { return }
        Task { await load() }
    }

    private func load() async {
        await model.load(profileId: profileId, hygiene: hygiene)
        await model.loadSongs(profileId: profileId, repository: TrackRepository(environment.database))
    }
}

private struct LibraryCheckHeading: View {
    let section: HygieneDetailModel.Section
    let onReviewAll: () -> Void

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 9) {
            Text(section.kind.title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(tokens.hifi.text.resolve(scheme))
                .accessibilityAddTraits(.isHeader)
            Text(section.rows.count, format: .number)
                .font(.system(size: 13, weight: .semibold).monospacedDigit())
                .foregroundStyle(tokens.hifi.gold.resolve(scheme))
            Spacer(minLength: 0)
            // One of them opens with a click on its row.
            if section.batch.count > 1 || section.rows.filter(\.isActionable).count > 1 {
                LinkButton(title: HygieneDetailStrings.reviewAll, action: onReviewAll)
                    .help(Text(HygieneDetailStrings.reviewAllHelp))
                    .accessibilityIdentifier("assistant.hygiene.reviewAll.\(section.kind.rawValue)")
            }
        }
        .lineLimit(1)
        .padding(.horizontal, 18)
        .padding(.top, 14)
        .padding(.bottom, 7)
    }
}

/// One finding: the song it is about, what is the matter with it, and where a click leads.
///
/// Nothing at all for a finding there is no change for: a duplicate no playlist plays twice
/// is worth READING and carries no change MacAMP could offer. A song whose details are
/// missing leads to the tag editor instead.
private struct LibraryCheckRow: View {
    let row: HygieneDetailModel.Row
    let songs: [Int64: TrackRecord]
    let isShown: Bool
    let onReview: () -> Void
    let onEdit: (TrackRecord) -> Void

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @State private var isHovered = false

    var body: some View {
        if let action {
            Button(action: action) { face.contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .onHover { isHovered = $0 }
                .pointingHandCursor()
                .help(Text(row.isActionable ? HygieneDetailStrings.reviewHelp : AssistantScreenStrings.addYourself))
                .accessibilityAddTraits(isShown ? .isSelected : [])
                .accessibilityIdentifier(
                    "assistant.hygiene.finding.\(row.index).\(row.isActionable ? "review" : "edit")"
                )
        } else {
            face
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("assistant.hygiene.finding.\(row.index)")
        }
    }

    private var action: (() -> Void)? {
        if row.isActionable { return onReview }
        guard case .metadataGap = row.finding, let song else { return nil }
        return { onEdit(song) }
    }

    private var face: some View {
        HStack(spacing: 12) {
            SongPicture(track: song)
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle((isShown ? tokens.hifi.gold : tokens.hifi.text).resolve(scheme))
                detail
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
            }
            .lineLimit(1)
            .truncationMode(.middle)
            .frame(maxWidth: .infinity, alignment: .leading)
            if case let .genreCluster(cluster) = row.finding {
                Text(verbatim: SongListStrings.count(cluster.tracksToRetag.count))
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
            }
            Image(systemName: row.isActionable ? "chevron.right" : "tag")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                .opacity(action == nil ? 0 : 1)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 8)
        .frame(height: 46)
        .background {
            if isShown || isHovered {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(tokens.hifi.veil.resolve(scheme).opacity(isShown ? 0.16 : 0.07))
            }
        }
    }

    private var song: TrackRecord? {
        row.finding.exampleSong.flatMap { songs[$0.trackId] }
    }

    private var title: String {
        switch row.finding {
        case let .genreCluster(cluster): cluster.canonicalGenre
        case let .duplicate(group): Self.name(of: group.canonical)
        case let .metadataGap(gap): Self.name(of: gap.track)
        }
    }

    private var detail: Text {
        switch row.finding {
        case let .duplicate(group):
            duplicateDetail(group.playlistCleanups)
        case let .genreCluster(cluster):
            Text(AssistantScreenStrings.alsoWritten(cluster.variants.map(\.genre).formatted(.list(type: .and))))
        case let .metadataGap(gap):
            Text(AssistantScreenStrings.missing(
                gap.missingFields.map { String(localized: Self.label(for: $0)) }.joined(separator: ", ")
            ))
        }
    }

    private func duplicateDetail(_ cleanups: [DuplicatePlaylistCleanup]) -> Text {
        guard let first = cleanups.first else { return Text(HygieneDetailStrings.duplicateNoPlaylists) }
        let name = environment.playlists.playlists.first { $0.playlist.id == first.playlistId }?.playlist.name
        guard cleanups.count == 1, let name else {
            return Text(HygieneDetailStrings.duplicatePlaylists(count: cleanups.count))
        }
        return Text(AssistantScreenStrings.playsItTwice(name))
    }

    /// The names the tag changes use, so a finding and the change it becomes name the same
    /// field the same way.
    private static func label(for field: MetadataGapField) -> LocalizedStringResource {
        switch field {
        case .genre: ProposalPreviewStrings.fieldGenre
        case .year: ProposalPreviewStrings.fieldYear
        case .albumArtist: ProposalPreviewStrings.fieldAlbumArtist
        }
    }

    private static func name(of track: HygieneTrack) -> String {
        let title = track.title ?? track.fileURL.lastPathComponent
        guard let artist = track.artistName, !artist.isEmpty else { return title }
        return "\(title) — \(artist)"
    }
}

extension HygieneFinding {
    /// The song whose cover stands for the finding.
    var exampleSong: HygieneTrack? {
        switch self {
        case let .duplicate(group): group.canonical
        case let .genreCluster(cluster): cluster.tracksToRetag.first
        case let .metadataGap(gap): gap.track
        }
    }
}
