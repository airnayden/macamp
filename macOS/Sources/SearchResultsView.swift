import DesignSystem
import Persistence
import Services
import SwiftUI
import ViewModels

/// What the search field at the top of the sidebar found, best match first.
struct SearchResultsView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings
    @Environment(PlayIntent.self) private var playIntent

    @State private var selection = Set<Int64>()
    @State private var isChecking = false
    @State private var marks = SongMarks()
    @State private var tagEditRequest: TagEditorRequest?

    var body: some View {
        let results = environment.search.results
        VStack(spacing: 0) {
            ScreenHeader(
                title: String(localized: MacAMPStrings.searchResultsTitle),
                detail: results.isEmpty ? nil : SongListStrings.count(results.count)
            ) {
                EmptyView()
            } buttons: {
                if !results.isEmpty {
                    HeaderButton(icon: "play.fill", title: SongListStrings.playAll, tone: .primary) {
                        play(results)
                    }
                }
                RightPanelButton()
            }
            Group {
                if environment.search.isSearching {
                    ProgressView()
                } else if results.isEmpty {
                    NoMatchesView()
                } else {
                    list(results)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .task { await marks.load(environment) }
        .task(id: results.map(\.id)) { await marks.facts.load(results.compactMap(\.id)) }
        .onChange(of: results.map(\.id)) { _, _ in selection.removeAll() }
        .onChange(of: selection) { _, ids in
            if ids.isEmpty { isChecking = false }
        }
        .onFavouriteChange(in: environment) { change in
            marks.apply(change.trackIds, isFavourite: change.isFavourite)
        }
        .onChange(of: playIntent.idlePlayToken) { _, _ in playSelectionOrFirst() }
        .sheet(item: $tagEditRequest) { request in
            TagEditorSheet(records: request.records)
        }
    }

    private func list(_ results: [TrackRecord]) -> some View {
        SongListPane(
            selection: $selection,
            showsSelectionBar: isChecking || selection.count > 1,
            order: nil,
            albumsAreRare: albumsAreRare(among: results),
            onOpen: { play(records(for: $0)) },
            menu: { ids in
                if !ids.isEmpty { menuItems(for: ids) }
            },
            bar: { selectionBar },
            rows: { columns in
                ForEach(results, id: \.id) { track in
                    row(track, columns: columns)
                        .tag(track.id ?? 0)
                        .itemProvider { SongDrag.provider(for: track) }
                }
            }
        )
    }

    private func row(_ track: TrackRecord, columns: SongColumns) -> some View {
        let id = track.id ?? 0
        let isCurrent = Self.isPlaying(
            rowTrackId: track.id,
            currentTrackId: environment.player.currentTrack?.trackID
        )
        let facts = marks.facts.facts[id]
        return SongRow(
            track: track,
            state: SongRowState(
                isCurrent: isCurrent,
                isPlaying: isCurrent && environment.player.isPlaying,
                isSelected: selection.contains(id),
                isChecking: isChecking || selection.count > 1,
                isFavourite: marks.isFavourite(track),
                plays: facts?.plays,
                hasLyrics: facts?.hasLyrics ?? false,
                karaoke: environment.karaokeRowState(filePath: track.filePath, enabled: settings.karaokeEnabled)
            ),
            columns: columns,
            actions: SongRowActions(
                play: { isCurrent ? environment.player.togglePlayPause() : play([track]) },
                toggleSelection: { toggleSelection(id) },
                toggleFavourite: { marks.toggleFavourite(track, in: environment) },
                makeKaraoke: environment.karaokeRenderAction(
                    filePath: track.filePath,
                    enabled: settings.karaokeEnabled
                ),
                dequeueKaraoke: environment.karaokeDequeueAction(
                    filePath: track.filePath,
                    enabled: settings.karaokeEnabled
                )
            ),
            fade: id == environment.search.results.last?.id ? .below : .never
        )
        .accessibilityIdentifier(isCurrent ? "searchResults.nowPlaying.\(id)" : "searchResults.row.\(id)")
    }

    /// Internal (not private) so `macampMacTests` can drive it without a live
    /// coordinator. An unpersisted row or an idle player is never playing.
    nonisolated static func isPlaying(rowTrackId: Int64?, currentTrackId: Int64?) -> Bool {
        guard let rowTrackId, let currentTrackId else { return false }
        return rowTrackId == currentTrackId
    }

    // MARK: Actions

    private var rowActions: TrackRowActions {
        TrackRowActions(environment: environment)
    }

    private func records(for ids: Set<Int64>) -> [TrackRecord] {
        environment.search.results.filter { $0.id.map(ids.contains) ?? false }
    }

    /// In the order on screen, which a `Set` does not have.
    private func addTracks(_ ids: Set<Int64>, toPlaylist playlist: PlaylistRecord) {
        rowActions.addTracks(records(for: ids).compactMap(\.id), toPlaylist: playlist)
    }

    private func refs(for ids: Set<Int64>) -> [TrackRef] {
        records(for: ids).map { TrackRef(record: $0) }
    }

    private func toggleSelection(_ id: Int64) {
        isChecking = true
        if selection.remove(id) == nil { selection.insert(id) }
    }

    private func playSelectionOrFirst() {
        if !selection.isEmpty {
            play(records(for: selection))
        } else if let first = environment.search.results.first {
            play([first])
        }
    }

    private func play(_ tracks: [TrackRecord]) {
        rowActions.play(tracks.map { TrackRef(record: $0) }, startingAt: nil, source: .search)
    }

    // MARK: Menu and selection bar

    @ViewBuilder
    private func menuItems(for ids: Set<Int64>) -> some View {
        Button { play(records(for: ids)) } label: {
            Label { Text(MacAMPStrings.menuPlay) } icon: { Image(systemName: "play.fill") }
        }
        Button { rowActions.playNext(refs(for: ids)) } label: {
            Label { Text(MacAMPStrings.menuPlayNext) } icon: { Image(systemName: "text.insert") }
        }
        Button { rowActions.enqueue(refs(for: ids)) } label: {
            Label { Text(MacAMPStrings.menuAddToQueue) } icon: { Image(systemName: "text.append") }
        }
        Divider()
        Menu {
            playlistChoices(ids)
        } label: {
            Label { Text(MacAMPStrings.menuAddToPlaylist) } icon: { Image(systemName: "music.note.list") }
        }
    }

    private func playlistChoices(_ ids: Set<Int64>) -> some View {
        ForEach(environment.playlists.playlists, id: \.playlist.id) { item in
            Button(item.playlist.name) { addTracks(ids, toPlaylist: item.playlist) }
        }
    }

    private var selectionBar: some View {
        let ids = selection
        let paths = records(for: ids).map(\.filePath)
            .filter { environment.canRequestKaraokeRender(filePath: $0, enabled: settings.karaokeEnabled) }
        return SongSelectionBar(
            count: ids.count,
            onPlayNext: { rowActions.playNext(refs(for: ids)) },
            onEditTags: { tagEditRequest = TrackRowActions.tagEditRequest(for: records(for: ids)) },
            onMakeKaraoke: paths.isEmpty ? nil : { paths.forEach(environment.requestKaraokeRender) },
            onClear: { selection.removeAll() },
            playlistItems: { playlistChoices(ids) }
        )
    }
}

#Preview {
    SearchResultsView()
        .environment(AppEnvironment.preview())
        .environment(AppSettings.preview)
        .environment(NavigationModel())
        .environment(PlayIntent())
        .designTokens(.standard)
        .frame(width: 640, height: 400)
}
