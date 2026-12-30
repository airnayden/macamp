// PlaylistsView — every playlist as a cassette on a shelf. A click opens one, a double-click
// plays it, and songs can be let go on any of them.
//
// The report about songs an import could not find is shown from here, whichever button
// started the import (``PlaylistImportFlow``).
import DesignSystem
import Persistence
import SwiftUI
import ViewModels

struct PlaylistsView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @State private var question: Question?
    @State private var times: [Int64: Double] = [:]
    @State private var importFailed = false

    private static let columns = [GridItem(.adaptive(minimum: 200, maximum: 280), spacing: 26, alignment: .top)]

    var body: some View {
        VStack(spacing: 0) {
            header
            content
        }
        .sheet(item: $question, content: sheet)
        .sheet(isPresented: showsUnresolved) {
            PlaylistUnresolvedSheet()
                .environment(environment)
                .designTokens(tokens)
        }
        .alert(Text(MacAMPStrings.playlistImportFailedTitle), isPresented: $importFailed) {
            Button(role: .cancel) {} label: { Text(MacAMPStrings.playlistImportDone) }
        } message: {
            Text(MacAMPStrings.playlistImportFailed)
        }
        .alert(Text(MacAMPStrings.sidebarDeletePlaylist), isPresented: asksToDelete) {
            Button(String(localized: MacAMPStrings.sidebarDeletePlaylist), role: .destructive, action: delete)
        } message: {
            if case let .delete(playlist) = question { Text(verbatim: "\"\(playlist.name)\"") }
        }
        .task(id: environment.playlists.revision) { await loadTimes() }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("playlists.view")
    }

    private var header: some View {
        ScreenHeader(
            title: String(localized: LibrarySection.playlists.label),
            detail: playlists.isEmpty || environment.playlists.hasMorePlaylists
                ? nil
                : PlaylistPageStrings.count(playlists.count)
        ) {
            EmptyView()
        } buttons: {
            HeaderButton(icon: "square.and.arrow.down", title: MacAMPStrings.playlistImport) {
                PlaylistImportFlow.start(in: environment) { importFailed = true }
            }
            HeaderButton(icon: "plus", title: MacAMPStrings.playlistsNew) { question = .create }
                .accessibilityIdentifier("playlists.new")
            RightPanelButton()
        }
    }

    private var playlists: [PlaylistWithTrackCount] {
        environment.playlists.playlists
    }

    @ViewBuilder
    private var content: some View {
        if !playlists.isEmpty {
            ScrollView {
                LazyVGrid(columns: Self.columns, alignment: .leading, spacing: 30) {
                    ForEach(playlists, id: \.playlist.id) { item in
                        PlaylistTile(
                            item: item,
                            seconds: item.playlist.id.flatMap { times[$0] } ?? 0,
                            ask: { question = $0 }
                        )
                    }
                    if environment.playlists.hasMorePlaylists {
                        Color.clear
                            .frame(height: 1)
                            .task(id: playlists.count) { try? await environment.playlists.loadMorePlaylists() }
                    }
                }
                .padding(.horizontal, ScreenMetrics.inset + 12)
                .padding(.top, 10)
                .padding(.bottom, 30)
            }
        } else if environment.playlists.isLoadingPlaylists {
            LoadingScreen()
        } else {
            EmptyScreen(
                icon: LibrarySection.playlists.systemImage,
                title: MacAMPStrings.playlistsEmptyTitle,
                message: MacAMPStrings.playlistsEmptyMessage
            ) {
                HeaderButton(icon: "plus", title: MacAMPStrings.playlistsNew, tone: .primary) { question = .create }
            }
        }
    }

    private func loadTimes() async {
        let profile = TrackRowActions(environment: environment).activeProfileId
        let found = try? await PlaylistRepository(environment.database).playingTimes(profileId: profile)
        guard !Task.isCancelled, let found else { return }
        times = found
    }

    // MARK: Questions

    enum Question: Identifiable {
        case create
        case rename(PlaylistRecord)
        case export(PlaylistRecord)
        case delete(PlaylistRecord)

        var id: String {
            switch self {
            case .create: "create"
            case let .rename(playlist): "rename.\(playlist.id ?? 0)"
            case let .export(playlist): "export.\(playlist.id ?? 0)"
            case let .delete(playlist): "delete.\(playlist.id ?? 0)"
            }
        }
    }

    private func sheet(_ question: Question) -> some View {
        Group {
            switch question {
            case .create:
                PlaylistNameSheet(title: MacAMPStrings.playlistsNew, confirmLabel: MacAMPStrings.playlistsCreate) {
                    let name = $0
                    Task { try? await environment.playlists.createPlaylist(named: name) }
                }
            case let .rename(playlist):
                PlaylistNameSheet(
                    title: MacAMPStrings.playlistsRename,
                    confirmLabel: MacAMPStrings.playlistsSave,
                    initialName: playlist.name
                ) {
                    let name = $0
                    Task { try? await environment.playlists.renamePlaylist(playlist, to: name) }
                }
            case let .export(playlist):
                PlaylistExportSheet(playlistId: playlist.id ?? 0, playlistName: playlist.name)
            case .delete:
                EmptyView()
            }
        }
        .environment(environment)
        .designTokens(tokens)
    }

    /// Up while the latest import has songs it could not find; dismissing forgets them.
    private var showsUnresolved: Binding<Bool> {
        let importer = environment.playlistImportExport
        return Binding(
            get: { !importer.unresolved.isEmpty },
            set: { if !$0 { importer.clearUnresolved() } }
        )
    }

    private var asksToDelete: Binding<Bool> {
        Binding(
            get: { if case .delete = question { true } else { false } },
            set: { if !$0 { question = nil } }
        )
    }

    private func delete() {
        guard case let .delete(playlist) = question, let id = playlist.id else { return }
        question = nil
        Task {
            guard await (try? environment.playlists.deletePlaylist(id: id)) == true else { return }
            environment.toast.show(
                text: String(localized: MacAMPStrings.playlistDeletedToast) + " \"\(playlist.name)\""
            )
        }
    }
}

/// One cassette on the shelf.
private struct PlaylistTile: View {
    let item: PlaylistWithTrackCount
    let seconds: Double
    let ask: (PlaylistsView.Question) -> Void

    @Environment(AppEnvironment.self) private var environment
    @Environment(NavigationModel.self) private var nav
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @State private var isHovered = false
    @State private var isTargeted = false

    var body: some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: 0) {
                cassette
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: item.playlist.name)
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundStyle((isLive ? tokens.hifi.gold : tokens.hifi.text).resolve(scheme))
                    Text(verbatim: summary)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                }
                .captionShade(scheme)
                .padding(.top, 11)
            }
            .lineLimit(1)
            .onArtwork(scheme)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .simultaneousGesture(TapGesture(count: 2).onEnded { play() })
        .overlay(alignment: .topTrailing) { if isHovered || isLive { playButton } }
        .onHover { isHovered = $0 }
        .pointingHandCursor()
        .dropDestination(for: SongDrag.self) { songs, _ in
            environment.receive(songs, on: .playlist(item.playlist))
        } isTargeted: { isTargeted = $0 }
        .contextMenu { menu }
        .accessibilityElement(children: .combine)
        .accessibilityAction(named: Text(MacAMPStrings.menuPlay), play)
        .accessibilityIdentifier("playlists.tile.\(item.playlist.id ?? 0)")
    }

    private var cassette: some View {
        CassetteView(
            face: CassetteFace(
                title: item.playlist.name,
                detail: item.playlist.tapeMinutes.map(PlaylistPageStrings.type) ?? "",
                label: .label(forPlaylist: item.playlist.id),
                hasTwoSides: item.playlist.tapeMinutes != nil
            ),
            side: .front,
            played: 0,
            tapeID: DeckModel.tapeID(ofPlaylist: item.playlist.id ?? 0),
            isTurning: isLive && environment.player.isPlaying
        )
        .aspectRatio(CassetteFace.size.width / CassetteFace.size.height, contentMode: .fit)
        .overlay {
            if isTargeted {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(tokens.hifi.gold.resolve(scheme), lineWidth: 2.5)
                    .padding(-3)
            }
        }
        .shadow(color: .black.opacity(scheme == .dark ? 0.55 : 0.25), radius: 10, y: 6)
    }

    private var playButton: some View {
        let isPlaying = isLive && environment.player.isPlaying
        return Button(action: play) {
            Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                .font(.system(size: 14))
                .foregroundStyle(tokens.hifi.onPrimary.resolve(scheme))
                .frame(width: 38, height: 38)
                .background(tokens.hifi.primary.resolve(scheme), in: Circle())
                .shadow(color: .black.opacity(0.45), radius: 5, y: 2)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(item.trackCount == 0)
        .padding(9)
        .help(Text(isPlaying ? MacAMPStrings.helpPause : MacAMPStrings.menuPlay))
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var menu: some View {
        Button { actions.play(item.playlist) } label: {
            Label { Text(MacAMPStrings.menuPlay) } icon: { Image(systemName: "play.fill") }
        }
        .disabled(item.trackCount == 0)
        Button { actions.play(item.playlist, shuffled: true) } label: {
            Label { Text(MacAMPStrings.playlistShuffle) } icon: { Image(systemName: "shuffle") }
        }
        .disabled(item.trackCount == 0)
        Divider()
        Button { ask(.rename(item.playlist)) } label: {
            Label { Text(MacAMPStrings.playlistsRename) } icon: { Image(systemName: "pencil") }
        }
        PlaylistOrganizeMenu(playlist: item.playlist)
        Button { ask(.export(item.playlist)) } label: {
            Label { Text(MacAMPStrings.playlistExport) } icon: { Image(systemName: "square.and.arrow.up") }
        }
        Divider()
        Button(role: .destructive) { ask(.delete(item.playlist)) } label: {
            Label { Text(MacAMPStrings.playlistsDelete) } icon: { Image(systemName: "trash") }
        }
    }

    private var actions: PlaylistActions {
        PlaylistActions(environment: environment)
    }

    private var isLive: Bool {
        actions.isPlaying(item.playlist.id)
    }

    private var summary: String {
        SongListStrings.summary(count: item.trackCount, seconds: seconds)
    }

    private func open() {
        if let id = item.playlist.id { nav.sidebar = .playlist(id: id) }
    }

    private func play() {
        actions.toggle(item.playlist)
    }
}
