// ArtistsView — every artist as a round picture. A click opens the artist's page.
import DesignSystem
import Persistence
import Services
import SwiftUI
import ViewModels

struct ArtistsView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(NavigationModel.self) private var nav
    @State private var model: ArtistsBrowserModel?
    @State private var opened: ArtistRecord?
    @State private var direction = SortDirection.ascending
    @State private var filter = ""

    var body: some View {
        Group {
            if let opened {
                ArtistPage(artist: opened, onBack: { self.opened = nil })
                    .id(opened.id) // each page loads its own songs, once
            } else {
                VStack(spacing: 0) {
                    header
                    content
                }
            }
        }
        .task(id: profile) { await start() }
        .task(id: nav.artistDetail) { await openAskedFor() }
        .onChange(of: environment.libraryFolders.contentMark) { _, _ in
            Task { await model?.refresh() }
        }
        .onChange(of: filter) { _, text in model?.setFilter(text) }
        .onChange(of: direction) { _, direction in model?.setOrder(direction) }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("artists.view")
    }

    private var header: some View {
        ScreenHeader(title: String(localized: LibraryGridStrings.artistsTitle)) {
            if hasControls {
                HeaderFilterField(
                    prompt: MacAMPStrings.filterArtists,
                    identifier: "library.filterArtists",
                    text: $filter
                )
            }
        } buttons: {
            if hasControls {
                HeaderButton(
                    icon: direction == .ascending ? "arrow.down" : "arrow.up",
                    title: direction == .ascending ? LibraryGridStrings.fromA : LibraryGridStrings.fromZ
                ) {
                    direction = direction == .ascending ? .descending : .ascending
                }
                .help(Text(LibraryGridStrings.sortByName))
                .accessibilityIdentifier("library.sortArtistsByName")
            }
            RightPanelButton()
        }
    }

    private var hasControls: Bool {
        guard let model else { return false }
        return !model.items.isEmpty || model.isFiltering
    }

    @ViewBuilder
    private var content: some View {
        if let model, !model.items.isEmpty {
            grid(model)
        } else if let model, !model.isLoading {
            if model.isFiltering {
                NoMatchesView(message: nil)
            } else {
                EmptyScreen(
                    icon: LibrarySection.artists.systemImage,
                    title: LibraryGridStrings.artistsEmpty,
                    message: LibraryGridStrings.artistsEmptyMessage
                ) {
                    AddFolderButton()
                }
            }
        } else {
            LoadingScreen()
        }
    }

    private func grid(_ model: ArtistsBrowserModel) -> some View {
        ScrollView {
            LazyVGrid(columns: CoverGrid.columns, alignment: .leading, spacing: CoverGrid.rowGap) {
                ForEach(model.items) { entry in
                    CoverTile(
                        title: entry.artist.name ?? String(localized: LibraryGridStrings.unknownArtist),
                        subtitle: entry.albumCount > 0 ? LibraryGridStrings.albumCount(entry.albumCount) : nil,
                        shape: .round,
                        icon: "person.fill",
                        contentCount: entry.albumCount,
                        artwork: { online in
                            await environment.artwork(
                                for: entry.artist,
                                maxPixel: CoverGrid.tileWidth * 2,
                                online: online
                            )
                        },
                        onOpen: { opened = entry.artist },
                        onPlay: { play(entry.artist) }
                    )
                    .onAppear { model.loadMoreIfLast(entry) }
                }
            }
            .padding(.horizontal, ScreenMetrics.inset + 10)
            .padding(.top, 6)
            .padding(.bottom, 28)
        }
        .id(model.appliedOrder) // a new order starts at the top
    }

    private var profile: Int64 {
        TrackRowActions(environment: environment).activeProfileId
    }

    private func start() async {
        let model = ArtistsBrowserModel(repository: ArtistRepository(environment.database), profileId: profile)
        self.model = model
        await model.loadInitial()
    }

    /// An artist asked for from elsewhere comes up over whatever this screen was showing.
    private func openAskedFor() async {
        guard let id = nav.artistDetail else { return }
        let record = try? await environment.database.writer.read { try ArtistRecord.fetchOne($0, key: id) }
        guard !Task.isCancelled else { return }
        if let record { opened = record }
        nav.artistDetail = nil
    }

    private func play(_ artist: ArtistRecord) {
        guard let id = artist.id else { return }
        let actions = TrackRowActions(environment: environment)
        let repository = TrackRepository(environment.database)
        Task {
            let songs = await (try? repository.songs(profileId: actions.activeProfileId, artistId: id)) ?? []
            actions.play(songs.map { TrackRef(record: $0) }, startingAt: nil, source: .artistDetail(id: id))
        }
    }
}

#Preview {
    ArtistsView()
        .environment(AppEnvironment.preview())
        .environment(AppSettings.preview)
        .environment(NavigationModel())
        .environment(PlayIntent())
        .designTokens(.standard)
        .frame(width: 900, height: 600)
}
