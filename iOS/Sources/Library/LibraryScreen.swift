// LibraryScreen — songs, albums and artists, one tap apart.
//
// Each of the three reads its own pages from the database and keeps what it has read while the
// listener looks at another. The filter is one for songs and albums: a genre narrows both.
import DesignSystem
import Persistence
import Services
import SwiftUI
import ViewModels

struct LibraryScreen: View {
    /// Goes up when the tab is tapped while it is open: back to the start.
    var popSignal = 0
    /// An album to go to, asked for in the player. Set back once it is open.
    var wanted: Binding<AlbumRecord?> = .constant(nil)

    @AppStorage("com.example.macamp.library.scope") private var scope = LibraryScope.songs
    @State private var filter = LibraryFilter()
    @State private var path = NavigationPath()

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                ScreenTitle(scope.label) {
                    if scope != .artists { LibraryFilterMenu(filter: $filter, sortsSongs: scope == .songs) }
                    ImportButton()
                }
                HiFiSegments(
                    MacAMPStrings.libraryTitle,
                    selection: $scope,
                    choices: LibraryScope.allCases.map { .init($0, $0.label, identifier: "library.\($0.rawValue)") },
                    height: 46,
                    fillsWidth: true
                )
                .frame(maxWidth: 520)
                .padding(.horizontal, ScreenLayout.edge)
                .padding(.top, 2)
                .padding(.bottom, 6)
                .frame(maxWidth: .infinity, alignment: .leading)
                switch scope {
                case .songs: AllSongs(filter: filter)
                case .albums: AllAlbums(genre: filter.genre)
                case .artists: AllArtists()
                }
            }
            .onStage()
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: AlbumRecord.self) { AlbumDetailView(album: $0) }
            .navigationDestination(for: ArtistRecord.self) { ArtistDetailView(artist: $0) }
        }
        .onChange(of: popSignal) { path = NavigationPath() }
        .onChange(of: wanted.wrappedValue, initial: true) { _, album in
            guard let album else { return }
            path = NavigationPath([album])
            wanted.wrappedValue = nil
        }
    }
}

/// What the library is narrowed to, and in which order its songs stand.
struct LibraryFilter: Hashable {
    var genre = GenreFilter.all
    var order = SongOrder.title
}

// MARK: - Filter

private struct LibraryFilterMenu: View {
    @Binding var filter: LibraryFilter
    let sortsSongs: Bool

    @Environment(AppEnvironment.self) private var environment
    @State private var genres: [GenreFilter] = [.all]

    var body: some View {
        Menu {
            Picker(selection: $filter.genre) {
                ForEach(genres) { genre in Text(verbatim: genre.shownName).tag(genre) }
            } label: {
                Text(MacAMPStrings.genre)
            }
            .pickerStyle(.menu)
            if sortsSongs {
                Picker(selection: $filter.order) {
                    Text(MacAMPStrings.tagsFieldTitle).tag(SongOrder.title)
                    Text(MacAMPStrings.tagsFieldArtist).tag(SongOrder(.artist))
                    Text(MacAMPStrings.tagsFieldAlbum).tag(SongOrder(.album))
                    Text(MacAMPStrings.mostPlayed).tag(SongOrder(.plays, .descending))
                } label: {
                    Text(MacAMPStrings.sortBy)
                }
                .pickerStyle(.menu)
            }
        } label: {
            Image(systemName: filter.genre
                .isAll ? "line.3.horizontal.decrease" : "line.3.horizontal.decrease.circle.fill")
        }
        .accessibilityLabel(Text(MacAMPStrings.genreFilterAccessibilityLabel))
        .accessibilityValue(Text(verbatim: filter.genre.shownName))
        .accessibilityIdentifier("library.filter")
        .task(id: environment.libraryRevision) { await loadGenres() }
    }

    private func loadGenres() async {
        let repository = TrackRepository(environment.database)
        guard let found = try? await repository.distinctGenres(profileId: environment.activeProfileId) else { return }
        genres = GenreFilter.options(from: found)
        if !genres.contains(filter.genre) { filter.genre = .all }
    }
}

private extension GenreFilter {
    var shownName: String {
        switch self {
        case .all: String(localized: MacAMPStrings.genreFilterAll)
        case .untagged: String(localized: MacAMPStrings.genreFilterUntagged)
        case let .genre(name): name
        }
    }
}

// MARK: - Songs

private struct AllSongs: View {
    let filter: LibraryFilter

    @Environment(AppEnvironment.self) private var environment
    @State private var model: SongListViewModel?

    var body: some View {
        Group {
            if let model, !model.tracks.isEmpty {
                SongList(
                    tracks: model.tracks,
                    source: .librarySection("songs"),
                    onReachEnd: { Task { try? await model.loadMore() } },
                    everySong: { await (try? model.everySong()) ?? model.tracks },
                    header: { summary(model) }
                )
            } else if model?.totals == nil {
                Waiting()
            } else {
                NothingHere(
                    icon: "music.note",
                    title: MacAMPStrings.libraryEmptyTitle,
                    message: MacAMPStrings.libraryEmptyMessage
                )
            }
        }
        .task(id: LoadKey(filter: filter, revision: environment.libraryRevision)) { await load() }
    }

    private struct LoadKey: Hashable {
        let filter: LibraryFilter
        let revision: Int
    }

    private func summary(_ model: SongListViewModel) -> some View {
        let play = { (shuffled: Bool) in
            Task {
                let songs = await (try? model.everySong()) ?? model.tracks
                environment.playAll(songs, shuffled: shuffled, source: .librarySection("songs"))
            }
        }
        return ListSummary(
            text: SongCountStrings.short(
                count: model.totals?.count ?? model.tracks.count,
                seconds: model.totals?.seconds ?? 0
            ),
            onPlay: { _ = play(false) },
            onShuffle: { _ = play(true) }
        )
    }

    /// The old list stays up until the new one is read.
    private func load() async {
        let wanted = if let model, model.genre == filter.genre, model.order == filter.order {
            model
        } else {
            SongListViewModel(
                repository: TrackRepository(environment.database),
                profileId: environment.activeProfileId,
                genre: filter.genre,
                order: filter.order
            )
        }
        if model == nil { model = wanted }
        guard await (try? wanted.load()) != nil, !Task.isCancelled else { return }
        model = wanted
    }
}

// MARK: - Albums

private struct AllAlbums: View {
    let genre: GenreFilter

    @Environment(AppEnvironment.self) private var environment
    @State private var model: AlbumsBrowserModel?

    var body: some View {
        Group {
            if let model, !model.items.isEmpty {
                ScrollView {
                    LazyVGrid(columns: CoverGrid.columns, spacing: 18) {
                        ForEach(model.items) { item in
                            NavigationLink(value: item.album) {
                                AlbumTile(album: item.album, detail: item.artistName)
                            }
                            .buttonStyle(.plain)
                            .onAppear { model.loadMoreIfLast(item) }
                        }
                    }
                    .padding(.horizontal, ScreenLayout.edge)
                    .padding(.vertical, 10)
                }
            } else if model?.isLoading ?? true {
                Waiting()
            } else {
                NothingHere(
                    icon: "square.stack",
                    title: MacAMPStrings.libraryEmptyTitle,
                    message: MacAMPStrings.libraryEmptyMessage
                )
            }
        }
        .task(id: environment.libraryRevision) {
            if let model { return await model.refresh() }
            let fresh = AlbumsBrowserModel(
                repository: AlbumRepository(environment.database),
                profileId: environment.activeProfileId,
                browse: browse
            )
            model = fresh
            await fresh.loadInitial()
        }
        .onChange(of: genre) { model?.setOrder(browse) }
    }

    private var browse: AlbumBrowse {
        AlbumBrowse(order: .title(.ascending), genre: genre.queryArgument)
    }
}

// MARK: - Artists

private struct AllArtists: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var model: ArtistsBrowserModel?

    var body: some View {
        Group {
            if let model, !model.items.isEmpty {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(model.items) { item in
                            NavigationLink(value: item.artist) {
                                ArtistRow(artist: item.artist, albums: item.albumCount)
                            }
                            .buttonStyle(.plain)
                            .onAppear { model.loadMoreIfLast(item) }
                        }
                    }
                    .padding(.vertical, 6)
                }
            } else if model?.isLoading ?? true {
                Waiting()
            } else {
                NothingHere(
                    icon: "music.mic",
                    title: MacAMPStrings.libraryEmptyTitle,
                    message: MacAMPStrings.libraryEmptyMessage
                )
            }
        }
        .task(id: environment.libraryRevision) {
            if let model { return await model.refresh() }
            let fresh = ArtistsBrowserModel(
                repository: ArtistRepository(environment.database),
                profileId: environment.activeProfileId
            )
            model = fresh
            await fresh.loadInitial()
        }
    }
}

#Preview {
    LibraryScreen()
        .environment(AppEnvironment.preview())
        .environment(AppSettings.preview)
}
