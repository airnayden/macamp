// SongTable — a list of songs that are all here: favourites, lyrics, karaoke, a search.
//
// Brings the rows, the picking, the menu and the bar for picked songs. The big library
// list, which only ever holds a part of its songs, and an open folder wire the same parts
// up by themselves (`LibraryBrowserView`).
import DesignSystem
import Persistence
import Services
import SwiftUI
import ViewModels

struct SongTable<Extra: View>: View {
    let songs: [TrackRecord]
    let source: PlaybackSource
    /// The name rows go by in the UI tests, before the song's id.
    var identifier = "song.row"
    /// `nil` where the songs cannot be put in another order.
    var onMove: ((IndexSet, Int) -> Void)?
    var onPick: ((Set<Int64>) -> Void)?
    /// The last loaded song came into view.
    var onReachEnd: (() -> Void)?
    /// Plays the karaoke versions.
    var engagesKaraoke = false
    /// The songs whose lyrics follow the music.
    var synced = Set<Int64>()
    /// Reads the songs again after their tags were edited.
    let onChange: @MainActor () async -> Void
    /// What only this screen can do with the picked songs.
    @ViewBuilder var extra: ([TrackRecord]) -> Extra

    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings
    @Environment(PlayIntent.self) private var playIntent
    @State private var selection = Set<Int64>()
    @State private var isChecking = false
    @State private var marks = SongMarks()
    @State private var sheets = SongSheets()

    var body: some View {
        SongListPane(
            selection: $selection,
            showsSelectionBar: showsChecks,
            order: nil,
            albumsAreRare: albumsAreRare(among: songs),
            onOpen: play,
            menu: { ids in
                if !ids.isEmpty {
                    let picked = records(ids)
                    SongMenu(songs: picked, sheets: sheets, onPlay: { play(ids) }, extra: { extra(picked) })
                }
            },
            bar: { selectionBar },
            rows: rows
        )
        .songSheets(sheets, onChange: onChange)
        .task(id: TrackRowActions(environment: environment).activeProfileId) { await marks.load(environment) }
        .task(id: songs.map(\.id)) {
            let known = marks.facts.facts
            await marks.facts.load(songs.compactMap(\.id).filter { known[$0] == nil })
        }
        .onChange(of: songs.map(\.id)) { _, ids in selection.formIntersection(ids.compactMap(\.self)) }
        .onChange(of: selection) { _, ids in
            if ids.isEmpty { isChecking = false }
            onPick?(ids)
        }
        .onFavouriteChange(in: environment) { change in
            marks.apply(change.trackIds, isFavourite: change.isFavourite)
        }
        .onChange(of: playIntent.idlePlayToken) { _, _ in
            if let id = selection.isEmpty ? songs.first?.id : records(selection).first?.id { play([id]) }
        }
    }

    @ViewBuilder
    private func rows(_ columns: SongColumns) -> some View {
        let list = ForEach(songs, id: \.id) { song in
            row(song, columns: columns)
                .tag(song.id ?? 0)
                .itemProvider { SongDrag.provider(for: song) }
                .onAppear { if song.id == songs.last?.id { onReachEnd?() } }
        }
        if let onMove {
            list.onMove(perform: onMove)
        } else {
            list
        }
    }

    private func row(_ song: TrackRecord, columns: SongColumns) -> some View {
        let id = song.id ?? 0
        let isCurrent = song.id != nil && song.id == environment.player.currentTrack?.trackID
        return SongRow(
            track: song,
            state: SongRowState(
                isCurrent: isCurrent,
                isPlaying: isCurrent && environment.player.isPlaying,
                isSelected: selection.contains(id),
                isChecking: showsChecks,
                isFavourite: marks.isFavourite(song),
                plays: marks.facts.facts[id]?.plays,
                hasLyrics: marks.facts.facts[id]?.hasLyrics ?? false,
                isSynced: synced.contains(id),
                karaoke: environment.karaokeRowState(filePath: song.filePath, enabled: settings.karaokeEnabled)
            ),
            columns: columns,
            actions: SongRowActions(
                play: { isCurrent ? environment.player.togglePlayPause() : play([id]) },
                toggleSelection: {
                    isChecking = true
                    if selection.remove(id) == nil { selection.insert(id) }
                },
                toggleFavourite: { marks.toggleFavourite(song, in: environment) },
                makeKaraoke: environment.karaokeRenderAction(
                    filePath: song.filePath,
                    enabled: settings.karaokeEnabled
                ),
                dequeueKaraoke: environment.karaokeDequeueAction(
                    filePath: song.filePath,
                    enabled: settings.karaokeEnabled
                )
            ),
            fade: song.id == songs.last?.id ? .below : .never
        )
        .accessibilityIdentifier("\(identifier).\(id)")
    }

    private var showsChecks: Bool {
        isChecking || selection.count > 1
    }

    /// In the order on screen, which a `Set` does not have.
    private func records(_ ids: Set<Int64>) -> [TrackRecord] {
        songs.filter { $0.id.map(ids.contains) ?? false }
    }

    /// The whole list, from the first of the picked songs on.
    private func play(_ ids: Set<Int64>) {
        TrackRowActions(environment: environment).play(
            songs.map { TrackRef(record: $0) },
            startingAt: records(ids).first?.id,
            source: source,
            engagingKaraoke: engagesKaraoke
        )
    }

    private var selectionBar: some View {
        let picked = records(selection)
        let paths = picked.map(\.filePath)
            .filter { environment.canRequestKaraokeRender(filePath: $0, enabled: settings.karaokeEnabled) }
        return SongSelectionBar(
            count: picked.count,
            onPlayNext: { TrackRowActions(environment: environment).playNext(picked.map { TrackRef(record: $0) }) },
            onEditTags: { sheets.editTags(picked) },
            onMakeKaraoke: paths.isEmpty ? nil : { paths.forEach(environment.requestKaraokeRender) },
            onClear: { selection.removeAll() },
            playlistItems: { SongPlaylistChoices(songs: picked, sheets: sheets) }
        )
    }
}

extension SongTable where Extra == EmptyView {
    init(
        songs: [TrackRecord],
        source: PlaybackSource,
        identifier: String = "song.row",
        onPick: ((Set<Int64>) -> Void)? = nil,
        onReachEnd: (() -> Void)? = nil,
        onChange: @escaping @MainActor () async -> Void
    ) {
        self.init(
            songs: songs,
            source: source,
            identifier: identifier,
            onPick: onPick,
            onReachEnd: onReachEnd,
            onChange: onChange,
            extra: { _ in EmptyView() }
        )
    }
}
