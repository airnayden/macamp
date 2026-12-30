// PlaylistsScreen — the playlists as a shelf of cassettes.
//
// The mixes MacAMP makes by itself stand first: there are few of them, while the shelf below has
// no end. They are ordinary playlists too, so they are taken out of the ones below rather than
// shown twice. With automatic mixes switched off nothing of them is built or read at all.
import DesignSystem
import Persistence
import SwiftUI
import ViewModels

struct PlaylistsScreen: View {
    /// Goes up when the tab is tapped while it is open: back to the start.
    var popSignal = 0

    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings

    @State private var path = NavigationPath()
    @State private var sheet: PlaylistSheet?
    @State private var isImporting = false
    /// Seconds of each playlist.
    @State private var times: [Int64: Double] = [:]
    @State private var didLoad = false

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                ScreenTitle(MacAMPStrings.playlistsTitle) {
                    Button { isImporting = true } label: { Image(systemName: "square.and.arrow.down") }
                        .accessibilityLabel(Text(MacAMPStrings.playlistImport))
                        .accessibilityIdentifier("playlists.import")
                    Button { sheet = .create } label: { Image(systemName: "plus") }
                        .accessibilityLabel(Text(MacAMPStrings.playlistsNew))
                        .accessibilityHint(Text(MacAMPStrings.a11yHintNewPlaylist))
                        .accessibilityIdentifier("playlists.new")
                }
                shelf
            }
            .onStage()
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: PlaylistRecord.self) { PlaylistDetailView(playlist: $0) }
        }
        .task(id: environment.playlists.revision) { await load() }
        .sheet(item: $sheet) { PlaylistSheetContent(sheet: $0) }
        .modifier(PlaylistImportActions(isImporting: $isImporting))
        .onChange(of: popSignal) { path = NavigationPath() }
    }

    // MARK: The shelf

    @ViewBuilder
    private var shelf: some View {
        let all = environment.playlists.playlists
        let mixes = shownMixes
        if all.isEmpty, autoMixes == nil {
            if didLoad {
                NothingHere(
                    icon: "recordingtape",
                    title: MacAMPStrings.playlistsEmptyTitle,
                    message: MacAMPStrings.playlistsEmptyMessage,
                    way: .init(title: MacAMPStrings.playlistsNew) { sheet = .create }
                )
            } else {
                Waiting()
            }
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if let autoMixes { mixShelf(autoMixes, mixes) }
                    let own = all.filter { item in !mixes.contains { $0.playlist.id == item.playlist.id } }
                    if own.isEmpty {
                        Text(MacAMPStrings.playlistsEmptyMessage).words(15).modifier(QuietWords())
                    }
                    tapes(own)
                }
                .padding(.horizontal, ScreenLayout.edge)
                .padding(.vertical, 8)
            }
            .refreshable { await load() }
        }
    }

    private func mixShelf(_ model: AutoMixListViewModel, _ mixes: [PlaylistWithTrackCount]) -> some View {
        Group {
            if !mixes.isEmpty || model.isLoading {
                SectionHeading(MacAMPStrings.playlistsAutoMixesHeader)
                    .accessibilityIdentifier("playlists.autoMixes.header")
                if mixes.isEmpty {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text(MacAMPStrings.playlistsAutoMixesPreparing).words(15).modifier(QuietWords())
                    }
                }
                tapes(mixes)
                SectionHeading(MacAMPStrings.playlistsTitle).padding(.top, 10)
            } else {
                Color.clear.frame(height: 0)
            }
        }
        .task {
            guard await model.load() else { return }
            environment.playlists.noteChange()
        }
    }

    private func tapes(_ items: [PlaylistWithTrackCount]) -> some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 150, maximum: 240), spacing: 16, alignment: .top)],
            alignment: .leading,
            spacing: 20
        ) {
            ForEach(items, id: \.playlist.id) { item in
                NavigationLink(value: item.playlist) {
                    PlaylistTile(item: item, seconds: item.playlist.id.flatMap { times[$0] } ?? 0)
                }
                .buttonStyle(.plain)
                .contextMenu { PlaylistItems(playlist: item.playlist, sheet: $sheet) }
                .onAppear {
                    guard item.playlist.id == items.last?.playlist.id else { return }
                    Task { try? await environment.playlists.loadMorePlaylists() }
                }
            }
        }
    }

    // MARK: Reading

    /// `nil` when either of its switches is off.
    private var autoMixes: AutoMixListViewModel? {
        guard settings.intelligenceEnabled, settings.autoMixesEnabled else { return nil }
        return environment.intelligence?.autoMixList
    }

    /// The loaded playlists behind the mixes, in the order of the mixes.
    private var shownMixes: [PlaylistWithTrackCount] {
        guard let mixes = autoMixes?.mixes, !mixes.isEmpty else { return [] }
        let loaded = Dictionary(
            environment.playlists.playlists.map { ($0.playlist.id ?? 0, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        return mixes.compactMap { loaded[$0.playlistId] }
    }

    private func load() async {
        let repository = PlaylistRepository(environment.database)
        try? await environment.playlists.loadInitialPlaylists()
        times = await (try? repository.playingTimes(profileId: environment.activeProfileId)) ?? times
        didLoad = true
    }
}

/// A playlist on the shelf: its cassette, its name, and how much is on it.
private struct PlaylistTile: View {
    let item: PlaylistWithTrackCount
    let seconds: Double

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            CassetteView(
                face: CassetteFace(
                    title: item.playlist.name,
                    detail: "",
                    label: .label(forPlaylist: item.playlist.id),
                    hasTwoSides: item.playlist.tapeMinutes != nil
                ),
                side: .front,
                played: 0,
                tapeID: DeckModel.tapeID(ofPlaylist: item.playlist.id ?? 0),
                isTurning: isLive && environment.player.isPlaying
            )
            .aspectRatio(CassetteFace.size.width / CassetteFace.size.height, contentMode: .fit)
            .shadow(color: .black.opacity(scheme == .dark ? 0.5 : 0.25), radius: 7, y: 4)
            .padding(.bottom, 7)
            .accessibilityHidden(true)
            Text(verbatim: item.playlist.name)
                .modifier(SongTitleWords())
                .foregroundStyle((isLive ? tokens.hifi.gold : tokens.hifi.text).resolve(scheme))
            Text(verbatim: SongCountStrings.short(count: item.trackCount, seconds: seconds))
                .words(14)
                .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                .lineLimit(2)
        }
        .lineLimit(1)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("playlists.tape")
    }

    private var isLive: Bool {
        PlaylistActions(environment: environment).isPlaying(item.playlist.id)
    }
}

/// Quieter words standing on the artwork.
struct QuietWords: ViewModifier {
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        content.foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
    }
}

// MARK: - What else can be done with a playlist

enum PlaylistSheet: Identifiable {
    case create
    case rename(PlaylistRecord)
    case export(PlaylistRecord)

    var id: String {
        switch self {
        case .create: "create"
        case let .rename(playlist): "rename.\(playlist.id ?? 0)"
        case let .export(playlist): "export.\(playlist.id ?? 0)"
        }
    }
}

struct PlaylistSheetContent: View {
    let sheet: PlaylistSheet

    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        switch sheet {
        case .create:
            PlaylistNameSheet(title: MacAMPStrings.playlistsNew, confirmLabel: MacAMPStrings.playlistsCreate) { name in
                Task { _ = try? await environment.playlists.createPlaylist(named: name) }
            }
        case let .rename(playlist):
            PlaylistNameSheet(
                title: MacAMPStrings.playlistsRename,
                confirmLabel: MacAMPStrings.playlistsSave,
                initialName: playlist.name
            ) { name in
                Task { try? await environment.playlists.renamePlaylist(playlist, to: name) }
            }
        case let .export(playlist):
            PlaylistExportSheet(request: PlaylistExportRequest(id: playlist.id ?? 0, name: playlist.name))
        }
    }
}

/// The menu of a playlist. Deleting it leaves its songs in the library.
struct PlaylistItems: View {
    let playlist: PlaylistRecord
    @Binding var sheet: PlaylistSheet?
    var onDelete: () -> Void = {}

    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        item(MacAMPStrings.playlistPlayAll, "play") { PlaylistActions(environment: environment).play(playlist) }
        item(MacAMPStrings.playlistShuffle, "shuffle") {
            PlaylistActions(environment: environment).play(playlist, shuffled: true)
        }
        Divider()
        item(MacAMPStrings.playlistsRename, "pencil") { sheet = .rename(playlist) }
        item(MacAMPStrings.playlistExport, "square.and.arrow.up") { sheet = .export(playlist) }
        Divider()
        Button(role: .destructive) {
            guard let id = playlist.id else { return }
            Task { _ = try? await environment.playlists.deletePlaylist(id: id) }
            onDelete()
        } label: {
            Label { Text(MacAMPStrings.playlistsDelete) } icon: { Image(systemName: "trash") }
        }
    }

    private func item(
        _ title: LocalizedStringResource,
        _ icon: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label { Text(title) } icon: { Image(systemName: icon) }
        }
    }
}

#Preview {
    PlaylistsScreen()
        .environment(AppEnvironment.preview())
        .environment(AppSettings.preview)
}
