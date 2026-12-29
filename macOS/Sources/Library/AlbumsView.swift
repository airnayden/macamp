// AlbumsView — every album as a cover. A click picks one and shows its songs in the right
// panel, a double-click plays it.
import DesignSystem
import Persistence
import Services
import SwiftUI
import ViewModels

struct AlbumsView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings
    @Environment(NavigationModel.self) private var nav
    @Environment(PlayIntent.self) private var playIntent
    @Environment(\.windowTier) private var tier
    @State private var model: AlbumsBrowserModel?
    @State private var filter = ""
    @State private var genre = GenreFilter.all
    @State private var genres = [GenreFilter.all]
    @State private var sheets = SongSheets()

    var body: some View {
        VStack(spacing: 0) {
            header
            ImportBanner(progress: environment.libraryFolders.importProgress)
            content
        }
        .songSheets(sheets) { await model?.refresh() }
        .task(id: profile) { await start() }
        .onChange(of: environment.libraryFolders.contentMark) { _, _ in
            Task {
                await model?.refresh()
                await loadGenres()
            }
        }
        .onChange(of: filter) { _, text in model?.setFilter(text) }
        .onChange(of: browse) { _, browse in model?.setOrder(browse) }
        .onChange(of: playIntent.idlePlayToken) { _, _ in playPicked() }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("albums.view")
    }

    private var header: some View {
        ScreenHeader(title: String(localized: LibraryGridStrings.albumsTitle)) {
            if hasControls {
                HeaderFilterField(
                    prompt: MacAMPStrings.filterAlbums,
                    identifier: "library.filterAlbums",
                    text: $filter
                )
            }
        } buttons: {
            if hasControls {
                if genres.count > 1 { GenreMenu(options: genres, selection: $genre) }
                AlbumSortMenu(order: Bindable(settings).albumOrder)
            }
            RightPanelButton()
        }
    }

    /// They stay while a filter matches nothing: the field is what brings the albums back.
    private var hasControls: Bool {
        guard let model else { return false }
        return !model.items.isEmpty || model.isFiltering || !genre.isAll
    }

    @ViewBuilder
    private var content: some View {
        if let model, !model.items.isEmpty {
            grid(model)
        } else if let model, !model.isLoading {
            if model.isFiltering || !genre.isAll {
                NoMatchesView(message: nil)
            } else {
                EmptyScreen(
                    icon: LibrarySection.albums.systemImage,
                    title: LibraryGridStrings.albumsEmpty,
                    message: LibraryGridStrings.albumsEmptyMessage
                ) {
                    AddFolderButton()
                }
            }
        } else {
            LoadingScreen()
        }
    }

    // MARK: Grid

    private func grid(_ model: AlbumsBrowserModel) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVGrid(columns: CoverGrid.columns, alignment: .leading, spacing: CoverGrid.rowGap) {
                    if case .added = model.appliedOrder.order {
                        ForEach(ArrivalPeriod.sections(of: model.items, addedAt: \.addedAt), id: \.period) { section in
                            Section {
                                tiles(section.items, of: model)
                            } header: {
                                SectionHeading(section.period.heading)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.top, 4)
                                    .padding(.bottom, -8)
                            }
                        }
                    } else {
                        tiles(model.items, of: model)
                    }
                }
                .padding(.horizontal, ScreenMetrics.inset + 10)
                .padding(.top, 6)
                .padding(.bottom, 28)
            }
            .onAppear { scrollToPicked(proxy) }
            .onChange(of: nav.pickedAlbum) { _, _ in scrollToPicked(proxy) }
        }
        .id(model.appliedOrder) // a new order starts at the top
    }

    private func tiles(_ entries: [AlbumWithTrackCount], of model: AlbumsBrowserModel) -> some View {
        ForEach(entries) { entry in
            AlbumTile(
                album: entry.album,
                subtitle: entry.artistName,
                songCount: entry.trackCount,
                sheets: sheets
            )
            .onAppear { model.loadMoreIfLast(entry) }
        }
    }

    /// Brings an album opened from elsewhere into view. One that is not loaded yet is only
    /// shown in the panel.
    private func scrollToPicked(_ proxy: ScrollViewProxy) {
        guard let album = nav.pickedAlbum else { return }
        proxy.scrollTo(Optional(album))
    }

    // MARK: Loading

    private var profile: Int64 {
        TrackRowActions(environment: environment).activeProfileId
    }

    private var browse: AlbumBrowse {
        let name: String? = switch genre {
        case .all: nil
        case .untagged: ""
        case let .genre(name): name
        }
        return AlbumBrowse(order: settings.albumOrder, genre: name)
    }

    private func start() async {
        await pickPlayingAlbum()
        let model = AlbumsBrowserModel(
            repository: AlbumRepository(environment.database),
            profileId: profile,
            browse: browse
        )
        if !filter.isEmpty { model.setFilter(filter) }
        self.model = model
        await model.loadInitial()
        await loadGenres()
    }

    private func loadGenres() async {
        let facets = try? await TrackRepository(environment.database).distinctGenres(profileId: profile)
        genres = GenreFilter.options(from: facets ?? LibraryGenreFacets(genres: [], includesUntagged: false))
        if !genres.contains(genre) { genre = .all }
    }

    /// The panel starts with the album that is playing, if there is one and nothing else
    /// was picked.
    private func pickPlayingAlbum() async {
        guard nav.pickedAlbum == nil, let id = environment.player.currentTrack?.trackID else { return }
        let song = try? await environment.database.writer.read { try TrackRecord.fetchOne($0, key: id) }
        guard nav.pickedAlbum == nil, let album = song?.albumId else { return }
        nav.pickedAlbum = album
        nav.rightPanelTab = .album
    }

    /// Play was pressed with nothing playing. The panel answers for itself when it shows an
    /// album: a song may be picked there.
    private func playPicked() {
        guard nav.shownPanelTab != .album || !nav.panes(tier).showsPanel,
              let album = nav.pickedAlbum ?? model?.items.first?.id
        else { return }
        AlbumActions(environment: environment).play(album)
    }
}

/// One album in a grid.
struct AlbumTile: View {
    let album: AlbumRecord
    let subtitle: String?
    var songCount = 0
    let sheets: SongSheets

    @Environment(AppEnvironment.self) private var environment
    @Environment(NavigationModel.self) private var nav

    var body: some View {
        CoverTile(
            title: album.title ?? String(localized: LibraryGridStrings.untitledAlbum),
            subtitle: subtitle,
            icon: "music.note",
            isPicked: album.id != nil && album.id == nav.pickedAlbum && nav.panelTabs.contains(.album),
            contentCount: songCount,
            artwork: { online in
                await environment.artwork(for: album, maxPixel: CoverGrid.tileWidth * 2, online: online)
            },
            onOpen: { if let id = album.id { nav.pickAlbum(id) } },
            onPlay: { if let id = album.id { AlbumActions(environment: environment).play(id) } }
        )
        .contextMenu {
            if let id = album.id { AlbumMenu(albumId: id, artistId: album.artistId, sheets: sheets) }
        }
        .onDrag { SongDrag(albumId: album.id).provider }
    }
}

/// An album as a small cover with its name beside it, where there is no room for a tile.
struct AlbumChip: View {
    let album: AlbumRecord
    let sheets: SongSheets

    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings
    @Environment(NavigationModel.self) private var nav
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @State private var cover: CGImage?

    var body: some View {
        let isPicked = album.id != nil && album.id == nav.pickedAlbum
        Button { if let id = album.id { nav.pickAlbum(id) } } label: {
            HStack(spacing: 10) {
                ArtworkView(image: cover, cornerRadius: 4, shadow: tokens.elevation.none)
                    .frame(width: 36, height: 36)
                Text(verbatim: album.title ?? String(localized: LibraryGridStrings.untitledAlbum))
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle((isPicked ? tokens.hifi.gold : tokens.hifi.text).resolve(scheme))
                    .lineLimit(1)
                    .frame(maxWidth: 180)
                    .fixedSize()
            }
            .padding(.leading, 6)
            .padding(.trailing, 14)
            .frame(height: 48)
            .hiFiCard(cornerRadius: 9)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .simultaneousGesture(TapGesture(count: 2).onEnded {
            if let id = album.id { AlbumActions(environment: environment).play(id) }
        })
        .pointingHandCursor()
        .contextMenu {
            if let id = album.id { AlbumMenu(albumId: id, artistId: album.artistId, sheets: sheets) }
        }
        .onDrag { SongDrag(albumId: album.id).provider }
        .task(id: settings.onlineCoversEnabled) {
            let found = await environment.artwork(for: album, maxPixel: 72, online: settings.onlineCoversEnabled)
            guard !Task.isCancelled else { return }
            cover = found
        }
    }
}

/// Lets the listener point MacAMP at their music.
struct AddFolderButton: View {
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        HeaderButton(icon: "plus", title: FileAccessStrings.addFolder, tone: .primary) {
            Task { await environment.libraryAccess.requestAccess() }
        }
    }
}

extension ArrivalPeriod {
    var heading: LocalizedStringResource {
        switch self {
        case .today: LibraryGridStrings.addedToday
        case .yesterday: LibraryGridStrings.addedYesterday
        case .thisWeek: LibraryGridStrings.addedThisWeek
        case .thisMonth: LibraryGridStrings.addedThisMonth
        case .unknown: LibraryGridStrings.addedSomeTime
        case let .month(year, month): LibraryGridStrings.month(year: year, month: month)
        }
    }
}

#Preview {
    AlbumsView()
        .environment(AppEnvironment.preview())
        .environment(AppSettings.preview)
        .environment(NavigationModel())
        .environment(PlayIntent())
        .designTokens(.standard)
        .frame(width: 900, height: 600)
}
