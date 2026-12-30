// AssistantFeed — what the assistant has ready before anything is asked: suggested playlists
// and the mixes it keeps up to date as cassettes, other changes that wait for a decision,
// and what the library check found.
//
// It reads the `ProposalStore`, which is the only surface that can honestly claim to list
// everything awaiting a decision: a conversation that was reset, a suggestion put away
// undecided and one filed over MCP by a program outside this app all still wait there.
import DesignSystem
import Persistence
import Services
import SwiftUI
import ViewModels

struct AssistantFeed: View {
    let feed: AssistantFeedModel
    let waiting: [AIProposal]
    let onReview: (AIProposal) -> Void
    let onCheck: () -> Void

    @Environment(AppEnvironment.self) private var environment
    @State private var times: [Int64: Double] = [:]

    private static let columns = [GridItem(.adaptive(minimum: 190, maximum: 230), spacing: 22, alignment: .top)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                if hasTapes {
                    LazyVGrid(columns: Self.columns, alignment: .leading, spacing: 26) {
                        ForEach(waiting.filter(\.isNewPlaylist)) { suggestion($0) }
                        ForEach(feed.autoMixes, id: \.playlistId) { mix($0, AssistantPaneStrings.autoMixSubtitle) }
                        ForEach(feed.rediscovery, id: \.playlistId) {
                            mix($0, AssistantPaneStrings.rediscoverySubtitle)
                        }
                    }
                }
                VStack(spacing: 10) {
                    ForEach(waiting.filter { !$0.isNewPlaylist }) { change($0) }
                    LibraryCheckCard(feed: feed, onOpen: onCheck)
                }
            }
            .padding(.horizontal, ScreenMetrics.inset + 8)
            .padding(.top, 8)
            .padding(.bottom, 16)
        }
        .accessibilityIdentifier("assistant.suggestionFeed")
        .task(id: environment.playlists.revision) { await loadTimes() }
    }

    private var hasTapes: Bool {
        !feed.autoMixes.isEmpty || !feed.rediscovery.isEmpty || waiting.contains(where: \.isNewPlaylist)
    }

    @ViewBuilder
    private func suggestion(_ proposal: AIProposal) -> some View {
        if case let .createPlaylist(request) = proposal.kind {
            FeedTape(
                name: request.name,
                detail: SongListStrings.count(request.orderedTrackIds.count),
                label: proposal.tapeLabel,
                tapeID: "proposal.\(proposal.id)",
                caption: AssistantScreenStrings.notSaved,
                isNew: true,
                onOpen: { onReview(proposal) },
                buttons: {
                    Button { onReview(proposal) } label: { Text(AssistantScreenStrings.lookAtIt) }
                        .buttonStyle(HiFiControlStyle(tone: .primary))
                        .pointingHandCursor()
                        .accessibilityIdentifier("assistant.card.pending.\(proposal.id.uuidString)")
                }
            )
        }
    }

    private func mix(_ summary: GeneratedPlaylistSummary, _ caption: LocalizedStringResource) -> some View {
        let id = summary.playlistId
        let count = environment.playlists.playlists.first { $0.playlist.id == id }?.trackCount
        return MixTape(
            summary: summary,
            detail: count.map { SongListStrings.summary(count: $0, seconds: times[id] ?? 0) } ?? "",
            caption: count == 0 ? AssistantScreenStrings.emptyMix : caption,
            isEmpty: count == 0
        )
    }

    private func change(_ proposal: AIProposal) -> some View {
        FeedRow(
            icon: "tray.full",
            title: title(of: proposal),
            detail: playlistName(of: proposal).map { Text(verbatim: $0) } ?? Text(AssistantPaneStrings.pendingSubtitle)
        ) {
            MetalButton(AssistantScreenStrings.lookAtIt) { onReview(proposal) }
                .accessibilityIdentifier("assistant.card.pending.\(proposal.id.uuidString)")
        }
    }

    /// A proposal's own name is GENERATED CONTENT and therefore DATA — rendered
    /// verbatim, never composed into a localized sentence.
    private func title(of proposal: AIProposal) -> Text {
        switch proposal.kind {
        case let .createPlaylist(request): Text(verbatim: request.name)
        case let .rename(_, name): Text(verbatim: name)
        case .organize, .tagChangeSet: Text(AssistantPaneStrings.pendingUnnamed)
        }
    }

    private func playlistName(of proposal: AIProposal) -> String? {
        guard let id = proposal.playlistId else { return nil }
        return environment.playlists.playlists.first { $0.playlist.id == id }?.playlist.name
    }

    private func loadTimes() async {
        let profile = TrackRowActions(environment: environment).activeProfileId
        let found = try? await PlaylistRepository(environment.database).playingTimes(profileId: profile)
        guard !Task.isCancelled, let found else { return }
        times = found
    }
}

/// A playlist the assistant keeps up to date by itself.
private struct MixTape: View {
    let summary: GeneratedPlaylistSummary
    let detail: String
    let caption: LocalizedStringResource
    let isEmpty: Bool

    @Environment(AppEnvironment.self) private var environment
    @Environment(NavigationModel.self) private var nav

    var body: some View {
        let isPlaying = actions.isPlaying(summary.playlistId) && environment.player.isPlaying
        FeedTape(
            name: summary.name,
            detail: detail,
            label: .label(forPlaylist: summary.playlistId),
            tapeID: DeckModel.tapeID(ofPlaylist: summary.playlistId),
            caption: caption,
            isTurning: isPlaying,
            onOpen: open
        ) {
            if !isEmpty {
                HeaderButton(
                    icon: isPlaying ? "pause.fill" : "play.fill",
                    title: isPlaying ? MacAMPStrings.helpPause : MacAMPStrings.menuPlay,
                    action: play
                )
            }
            Button(action: open) { Text(AssistantScreenStrings.open) }
                .buttonStyle(HiFiControlStyle())
                .pointingHandCursor()
                .help(Text(AssistantPaneStrings.openPlaylist))
                .accessibilityIdentifier("assistant.card.mix.\(summary.playlistId)")
        }
    }

    private var actions: PlaylistActions {
        PlaylistActions(environment: environment)
    }

    private func open() {
        nav.sidebar = .playlist(id: summary.playlistId)
    }

    private func play() {
        guard let playlist = try? PlaylistRepository(environment.database).fetchPlaylist(id: summary.playlistId)
        else { return }
        actions.toggle(playlist)
    }
}

/// A cassette with a line about it and its buttons.
private struct FeedTape<Buttons: View>: View {
    let name: String
    let detail: String
    let label: TapeLabel
    let tapeID: String
    let caption: LocalizedStringResource
    /// Lights the lamp of something that waits for a decision.
    var isNew = false
    var isTurning = false
    let onOpen: () -> Void
    @ViewBuilder let buttons: Buttons

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            CassetteView(
                face: CassetteFace(title: name, detail: detail, label: label),
                side: .front,
                played: 0,
                tapeID: tapeID,
                isTurning: isTurning
            )
            .aspectRatio(CassetteFace.size.width / CassetteFace.size.height, contentMode: .fit)
            .shadow(color: .black.opacity(scheme == .dark ? 0.55 : 0.25), radius: 10, y: 6)
            .contentShape(Rectangle())
            .onTapGesture(perform: onOpen)
            .pointingHandCursor()
            .accessibilityElement()
            .accessibilityLabel(Text(verbatim: name))
            .accessibilityValue(Text(verbatim: detail))
            HStack(spacing: 9) {
                if isNew { HiFiLamp(isOn: true) }
                Text(caption)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(tokens.hifi.text.resolve(scheme))
                    .lineLimit(1)
            }
            .onArtwork(scheme)
            .wordShade(scheme == .light, height: 28, fade: .around)
            HStack(spacing: 8) { buttons }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A card with one thing to look at.
struct FeedRow<Key: View>: View {
    let icon: String
    let title: Text
    let detail: Text
    /// Stands in front of the title in golden figures.
    var number: Int?
    @ViewBuilder let key: Key

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 16) {
            Group {
                if let number {
                    Text(number, format: .number)
                        .font(HiFiFont.display(22))
                } else {
                    Image(systemName: icon).font(.system(size: 15, weight: .semibold))
                }
            }
            .foregroundStyle(tokens.hifi.gold.resolve(scheme))
            .frame(minWidth: 24)
            VStack(alignment: .leading, spacing: 3) {
                title
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(tokens.hifi.text.resolve(scheme))
                detail
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            key
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 13)
        .hiFiCard()
    }
}

/// How much of the library is worth a look. Missing while the check is switched off.
private struct LibraryCheckCard: View {
    let feed: AssistantFeedModel
    let onOpen: () -> Void

    var body: some View {
        if let count = feed.hygieneFindingCount {
            if count == 0 {
                FeedRow(
                    icon: "checkmark",
                    title: Text(HygieneDetailStrings.emptyTitle),
                    detail: Text(HygieneDetailStrings.emptyMessage)
                ) { EmptyView() }
                    .accessibilityIdentifier("assistant.card.hygieneClean")
            } else {
                FeedRow(
                    icon: "checkmark",
                    title: Text(AssistantScreenStrings.worthALook),
                    detail: Text(verbatim: details),
                    number: count
                ) {
                    MetalButton(AssistantScreenStrings.lookAtThem, action: onOpen)
                        .accessibilityIdentifier("assistant.card.hygiene")
                }
            }
        }
    }

    /// "The same song twice: 1, Details missing: 2"
    private var details: String {
        HygieneDetailModel.SectionKind.allCases
            .compactMap { kind in
                feed.hygieneKinds[kind].map { "\(String(localized: kind.title)): \($0.formatted())" }
            }
            .formatted(.list(type: .and, width: .narrow))
    }
}
