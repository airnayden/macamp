// FavouritesView — the songs with a heart, in the order the listener put them in.
//
// They are read all at once: a heart is given by hand, so there are never many, and only a
// whole list can be put in another order.
import DesignSystem
import Persistence
import Services
import SwiftUI
import ViewModels

struct FavouritesView: View {
    @Environment(AppEnvironment.self) private var environment

    @State private var favourites: [TrackRecord] = []
    @State private var hasLoaded = false
    @State private var genre = GenreFilter.all
    @State private var genres = [GenreFilter.all]
    @State private var text = ""

    private nonisolated static let limit = 20000

    var body: some View {
        let shown = FavouritesFilter(genre: genre, text: text).songs(of: favourites)
        VStack(spacing: 0) {
            header(shown)
            if !shown.isEmpty {
                table(shown)
            } else if !favourites.isEmpty {
                NoMatchesView()
            } else if hasLoaded {
                EmptyScreen(
                    icon: "heart",
                    title: FavouritesStrings.emptyTitle,
                    message: FavouritesStrings.emptyMessage
                )
                .accessibilityIdentifier("favourites.emptyState")
            } else {
                LoadingScreen()
            }
        }
        .task(id: actions.activeProfileId) { await load() }
        .onFavouriteChange(in: environment) { change in
            guard change.isFavourite else { return drop(change.trackIds) }
            Task { await load() }
        }
    }

    private func table(_ shown: [TrackRecord]) -> some View {
        SongTable(
            songs: shown,
            source: .favourites,
            identifier: "favourites.song",
            onMove: canReorder ? { move(from: $0, to: $1) } : nil,
            onChange: load
        ) { picked in
            Divider()
            Button { remove(Set(picked.compactMap(\.id))) } label: {
                Label { Text(FavouritesStrings.remove) } icon: { Image(systemName: "heart.slash") }
            }
        }
    }

    private func header(_ shown: [TrackRecord]) -> some View {
        ScreenHeader(
            title: String(localized: FavouritesStrings.title),
            detail: shown.isEmpty ? nil : SongListStrings.summary(
                count: shown.count,
                seconds: shown.reduce(0) { $0 + ($1.duration ?? 0) }
            ),
            shortDetail: shown.isEmpty ? nil : SongListStrings.count(shown.count)
        ) {
            if !favourites.isEmpty {
                HeaderFilterField(prompt: MacAMPStrings.filterTracks, identifier: "favourites.filter", text: $text)
            }
        } buttons: {
            if !favourites.isEmpty {
                if genres.count > 1 { GenreMenu(options: genres, selection: $genre) }
                PlayAllButtons(songs: shown, source: .favourites)
            }
            RightPanelButton()
        }
    }
}

/// What the genre menu and the filter field leave of the list.
struct FavouritesFilter {
    let genre: GenreFilter
    let text: String

    func songs(of favourites: [TrackRecord]) -> [TrackRecord] {
        let wanted = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !genre.isAll || !wanted.isEmpty else { return favourites }
        return favourites.filter { matchesGenre($0) && (wanted.isEmpty || $0.says(wanted)) }
    }

    private func matchesGenre(_ song: TrackRecord) -> Bool {
        switch genre {
        case .all: true
        case .untagged: (song.genre ?? "").isEmpty
        case let .genre(name): song.genre == name
        }
    }
}

private extension TrackRecord {
    /// Whether its title, artist or album has `text` in it.
    func says(_ text: String) -> Bool {
        [title, artistName, albumTitle].compactMap(\.self).contains {
            $0.range(of: text, options: [.caseInsensitive, .diacriticInsensitive]) != nil
        }
    }
}

// MARK: - Loading and changing

private extension FavouritesView {
    var actions: TrackRowActions {
        TrackRowActions(environment: environment)
    }

    func load() async {
        let repository = TrackRepository(environment.database)
        let profileId = actions.activeProfileId
        let loaded = await (try? Task.detached {
            try repository.favouriteTracks(profileId: profileId, limit: Self.limit).map(\.track)
        }.value) ?? []
        guard !Task.isCancelled else { return }
        favourites = loaded
        hasLoaded = true
        readGenres()
    }

    func readGenres() {
        let named = Set(favourites.compactMap(\.genre).filter { !$0.isEmpty })
        genres = GenreFilter.options(from: LibraryGenreFacets(
            genres: named.sorted(),
            includesUntagged: favourites.contains { ($0.genre ?? "").isEmpty }
        ))
        if !genres.contains(genre) { genre = .all }
    }

    /// With songs hidden, a place on screen is not the song's place in the list.
    var canReorder: Bool {
        genre.isAll && text.isEmpty
    }

    func move(from source: IndexSet, to destination: Int) {
        favourites.move(fromOffsets: source, toOffset: destination)
        if environment.currentSource == .favourites {
            environment.coordinator.reorderQueue(favourites.map { TrackRef(record: $0) })
            environment.queue.refresh()
        }
        let places = favourites.enumerated().compactMap { place, song in
            song.id.map { (trackId: $0, position: place) }
        }
        let repository = TrackRepository(environment.database)
        let profileId = actions.activeProfileId
        Task { try? await repository.updateCustomPositions(profileId: profileId, places) }
    }

    func drop(_ ids: Set<Int64>) {
        guard favourites.contains(where: { ids.contains($0.id ?? 0) }) else { return }
        favourites.removeAll { ids.contains($0.id ?? 0) }
        readGenres()
    }

    func remove(_ ids: Set<Int64>) {
        drop(ids)
        let repository = TrackRepository(environment.database)
        let profileId = actions.activeProfileId
        Task {
            for id in ids {
                try? await repository.setFavourite(profileId: profileId, trackId: id, isFavourite: false)
            }
            environment.announceFavourites(
                FavouriteChange(profileId: profileId, trackIds: ids, isFavourite: false)
            )
        }
        environment.toast.show(
            text: "\(String(localized: FavouritesStrings.removedToast)) (\(ids.count))",
            icon: "heart.slash"
        )
    }
}

/// "Shuffle" and "Play all" over a list of songs that are all here.
struct PlayAllButtons: View {
    let songs: [TrackRecord]
    let source: PlaybackSource
    var engagesKaraoke = false

    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        HeaderButton(icon: "shuffle", title: MacAMPStrings.playlistShuffle) { play(shuffled: true) }
            .disabled(songs.isEmpty)
            .accessibilityIdentifier("songs.shuffle")
        HeaderButton(icon: "play.fill", title: SongListStrings.playAll, tone: .primary) { play(shuffled: false) }
            .disabled(songs.isEmpty)
            .accessibilityIdentifier("songs.playAll")
    }

    private func play(shuffled: Bool) {
        let refs = songs.map { TrackRef(record: $0) }
        guard !refs.isEmpty else { return }
        TrackRowActions(environment: environment).play(
            shuffled ? refs.shuffled() : refs,
            startingAt: nil,
            source: source,
            engagingKaraoke: engagesKaraoke
        )
        environment.player.setShuffle(shuffled)
    }
}

#Preview {
    FavouritesView()
        .environment(AppEnvironment.preview())
        .environment(AppSettings.preview)
        .environment(NavigationModel())
        .environment(PlayIntent())
        .designTokens(.standard)
        .frame(width: 720, height: 480)
}
