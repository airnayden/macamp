// PlaylistPage — one playlist as a cassette: the tape in its deck, its name, and the songs on
// side A and side B. In a narrow window the tape stands in a row above the songs.
import DesignSystem
import Persistence
import Services
import SwiftUI
import ViewModels

struct PlaylistPage: View {
    let playlist: PlaylistRecord

    @Environment(AppEnvironment.self) private var environment
    @Environment(PlayIntent.self) private var playIntent
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @State private var model: PlaylistTapeModel?
    @State private var deck = DeckModel()
    /// The side that is up while the tape is not playing.
    @State private var side = Tape.Side.front
    @State private var genre = GenreFilter.all
    @State private var genres = [GenreFilter.all]
    @State private var text = ""
    @State private var selection = Set<Int64>()
    @State private var isExporting = false

    private static let besideFrom: CGFloat = 800

    var body: some View {
        GeometryReader { proxy in
            if let model {
                if proxy.size.width >= Self.besideFrom {
                    HStack(alignment: .top, spacing: 30) {
                        PlaylistDeckColumn(deck: tape(model), isEmpty: model.entries.isEmpty, actions: deckActions)
                        VStack(spacing: 12) {
                            controls(model)
                            songs(model)
                        }
                        .padding(.top, 18)
                    }
                    .padding(.leading, ScreenMetrics.inset + 12)
                    .padding(.trailing, ScreenMetrics.inset + 6)
                } else {
                    VStack(spacing: 14) {
                        controls(model)
                        PlaylistDeckRow(deck: tape(model), isEmpty: model.entries.isEmpty, actions: deckActions)
                        songs(model)
                    }
                    .padding(.top, 18)
                    .padding(.horizontal, ScreenMetrics.inset + 6)
                }
            } else {
                LoadingScreen()
            }
        }
        .task(id: LoadKey(
            playlists: environment.playlists.revision,
            library: environment.libraryFolders.contentMark
        )) { await load() }
        .task(id: DeckModel.key(environment)) { await deck.refresh(environment) }
        .task(id: PlaylistTapeModel.Filter(genre: genre.query, text: text)) {
            await model?.setFilter(.init(genre: genre.query, text: text))
        }
        .onChange(of: playIntent.idlePlayToken) { _, _ in playPicked() }
        .sheet(isPresented: $isExporting) {
            if let id = playlist.id {
                PlaylistExportSheet(playlistId: id, playlistName: playlist.name)
                    .environment(environment)
                    .designTokens(tokens)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("playlist.page")
    }

    // MARK: Controls

    private func controls(_ model: PlaylistTapeModel) -> some View {
        HStack(spacing: 10) {
            if model.filter.isOn {
                Text(PlaylistPageStrings.found(model.shownEntries.count, of: model.entries.count))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                    .lineLimit(1)
                    .wordShade(height: 30, fade: .around)
                    .padding(.leading, 12)
            }
            Spacer(minLength: 0)
            if !model.entries.isEmpty {
                HeaderFilterField(prompt: MacAMPStrings.filterTracks, text: $text)
                if genres.count > 1 { GenreMenu(options: genres, selection: $genre) }
                PlaylistOrganizeMenu(playlist: playlist)
                    .menuStyle(.button)
                    .menuIndicator(.hidden)
                    .labelStyle(.iconOnly)
                    .buttonStyle(HiFiControlStyle(isIconOnly: true))
                    .fixedSize()
                    .help(AIActionStrings.organize)
                    .pointingHandCursor()
            }
            HeaderButton(
                icon: "square.and.arrow.up",
                title: MacAMPStrings.helpExportPlaylist,
                isIconOnly: true
            ) { isExporting = true }
                .accessibilityIdentifier("playlist.export")
            RightPanelButton()
        }
        .background { WindowHandle() }
    }

    // MARK: Songs

    @ViewBuilder
    private func songs(_ model: PlaylistTapeModel) -> some View {
        if !model.isLoaded {
            LoadingScreen()
        } else if model.entries.isEmpty {
            EmptyScreen(
                icon: "music.note",
                title: MacAMPStrings.playlistTracksEmptyTitle,
                message: MacAMPStrings.playlistTracksEmptyMessage
            )
        } else if model.shownEntries.isEmpty {
            NoMatchesView()
        } else {
            PlaylistSongList(
                model: model,
                selection: $selection,
                onPlay: { play($0) },
                onMove: { source, destination in
                    change { $0.moveLines(from: source, to: destination) }
                },
                onRemove: { ids in change { $0.remove(ids) } },
                onChange: load
            )
        }
    }

    // MARK: The tape

    private var actions: PlaylistActions {
        PlaylistActions(environment: environment)
    }

    /// What lies in the deck: the tape as it plays, or the way it waits.
    private func tape(_ model: PlaylistTapeModel) -> PlaylistDeckContent {
        let count = model.entries.count
        let summary = SongListStrings.summary(count: count, seconds: model.playingTime)
        let detail = [model.minutes.map(PlaylistPageStrings.type), summary].compactMap(\.self).joined(separator: ", ")
        let id = DeckModel.tapeID(ofPlaylist: model.playlistId)
        let playing = deck.content.flatMap { $0.tapeID == id && actions.isPlaying(playlist.id) ? $0 : nil }
        let isBack = side == .back && model.tape.hasBack
        return PlaylistDeckContent(
            content: DeckModel.Content(
                tapeID: id,
                title: playlist.name,
                detail: detail,
                label: .label(forPlaylist: playlist.id),
                tape: playing?.tape ?? model.tape,
                songs: playing?.songs ?? [],
                song: playing?.song ?? (isBack ? model.tape.turnIndex : 0)
            ),
            isLive: playing != nil,
            name: playlist.name,
            summary: summary,
            minutes: model.minutes,
            hasLeftOvers: model.tape.endIndex < count
        )
    }

    private var deckActions: PlaylistDeckActions {
        PlaylistDeckActions(
            play: {
                let isBack = side == .back && model?.tape.hasBack == true
                actions.toggle(current, from: isBack ? model?.tape.turnIndex : nil)
            },
            shuffle: { actions.play(current, shuffled: true) },
            turnOver: turnOver,
            rename: { name in
                Task { try? await environment.playlists.renamePlaylist(current, to: name) }
            },
            setMinutes: { minutes in change { $0.setMinutes(minutes) } }
        )
    }

    /// The record with the cassette as it is now: the loaded one follows a moment later.
    private var current: PlaylistRecord {
        var record = playlist
        if let model { record.tapeMinutes = model.minutes }
        return record
    }

    /// A tape that plays goes on with the other side; one that waits only shows it.
    private func turnOver(to song: Int) {
        if let playing = deck.content, playing.songs.indices.contains(song), actions.isPlaying(playlist.id) {
            environment.queue.play(playing.songs[song])
        } else {
            side = side == .front ? .back : .front
        }
    }

    // MARK: Loading and changing

    private struct LoadKey: Equatable {
        let playlists: Int
        let library: LibraryFolderCoordinator.ContentMark
    }

    private func load() async {
        let model = model ?? PlaylistTapeModel(
            playlist: playlist,
            playlists: PlaylistRepository(environment.database),
            tracks: TrackRepository(environment.database),
            onWrite: { [playlists = environment.playlists] in playlists.noteChange() }
        )
        await model.load()
        guard !Task.isCancelled else { return }
        if self.model == nil { self.model = model }
        selection.formIntersection(model.entries.map(\.id))
        let facets = try? await TrackRepository(environment.database).distinctGenres(playlistId: model.playlistId)
        guard !Task.isCancelled else { return }
        genres = GenreFilter.options(from: facets ?? LibraryGenreFacets(genres: [], includesUntagged: false))
        if !genres.contains(genre) { genre = .all }
    }

    /// Changes the tape, and what comes next where it is playing.
    private func change(_ change: (PlaylistTapeModel) -> Void) {
        guard let model else { return }
        let before = model.entries.prefix(model.tape.endIndex).map(\.trackId)
        change(model)
        guard actions.isPlaying(playlist.id) else { return }
        let onTape = Set(model.entries.prefix(model.tape.endIndex).map(\.id))
        Task {
            let songs = await model.songs(at: onTape)
            actions.refit(from: before, to: songs, of: model.playlistId)
            await deck.refresh(environment)
        }
    }

    // MARK: Playing

    /// One song starts the tape from there. Several play by themselves, and so do the songs
    /// of a genre.
    private func play(_ ids: Set<Int64>) {
        guard let model, let first = model.shownEntries.first(where: { ids.contains($0.id) }) else { return }
        let record = current
        let genre = genre.query
        Task {
            if ids.count > 1 {
                await actions.start(model.songs(at: ids), of: record, at: 0, shuffled: nil)
            } else if genre != nil {
                let songs = await model.songs(at: Set(model.shownEntries.map(\.id)))
                actions.start(songs, of: record, at: model.shownEntries.firstIndex(of: first) ?? 0, shuffled: nil)
            } else {
                actions.play(record, from: model.entries.firstIndex(of: first))
            }
        }
    }

    /// Play was pressed with nothing playing.
    private func playPicked() {
        guard let model else { return }
        if !selection.isEmpty {
            play(selection)
        } else if model.filter.isOn {
            play(Set(model.shownEntries.prefix(1).map(\.id)))
        } else {
            deckActions.play()
        }
    }
}

extension GenreFilter {
    /// The way the database reads ask for it.
    var query: String? {
        switch self {
        case .all: nil
        case .untagged: ""
        case let .genre(name): name
        }
    }
}
