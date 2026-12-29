import DesignSystem
import Metadata
import Persistence
import Services
import SwiftUI
import ViewModels

struct ArtistsGridView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(NavigationModel.self) private var nav
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @State private var model: ArtistsBrowserModel?
    @State private var selectedArtist: ArtistRecord?
    @State private var selectedAlbum: AlbumRecord?
    @State private var sortAscending = true
    @State private var searchText = ""

    var body: some View {
        Group {
            if let selectedAlbum {
                AlbumDetailView(album: selectedAlbum, onBack: { self.selectedAlbum = nil })
                    .id(selectedAlbum.id)
            } else if let selectedArtist {
                ArtistDetailView(
                    artist: selectedArtist,
                    onBack: { self.selectedArtist = nil },
                    onAlbumSelected: { selectedAlbum = $0 }
                )
                .id(selectedArtist.id) // each page loads its own albums, once
            } else {
                mainContent
            }
        }
        .task { await start() }
        .onChange(of: environment.libraryFolders.contentMark) { _, _ in
            Task { await model?.refresh() }
        }
        .task(id: nav.artistDetail) { await openAskedFor() }
    }

    /// An artist asked for from elsewhere comes up over whatever this screen was showing,
    /// one of the same artist's albums included.
    private func openAskedFor() async {
        guard let artistId = nav.artistDetail else { return }
        let record = try? await environment.database.writer.read { try ArtistRecord.fetchOne($0, key: artistId) }
        guard !Task.isCancelled else { return }
        if let record {
            selectedAlbum = nil
            selectedArtist = record
        }
        nav.artistDetail = nil
    }

    @ViewBuilder
    private var mainContent: some View {
        if let model {
            if model.items.isEmpty, !model.isFiltering {
                if model.isLoading {
                    StateView.loading()
                } else {
                    StateView(
                        systemImage: LibrarySection.artists.systemImage,
                        title: LibraryGridStrings.artistsEmpty,
                        message: nil
                    )
                }
            } else {
                VStack(spacing: 0) {
                    sortBar
                    Divider()
                    if model.items.isEmpty {
                        NoMatchesView(message: nil)
                    } else {
                        grid(model)
                    }
                }
                .onChange(of: searchText) { _, text in model.setFilter(text) }
                .onChange(of: sortAscending) { _, ascending in
                    model.setOrder(ascending ? .ascending : .descending)
                }
            }
        } else {
            StateView.loading()
        }
    }

    private var sortBar: some View {
        HStack(spacing: tokens.spacing.small) {
            HStack(spacing: tokens.spacing.xSmall) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(tokens.colors.textTertiary.resolve(scheme))
                    .font(tokens.typography.caption.font)
                TextField(String(localized: MacAMPStrings.filterArtists), text: $searchText)
                    .accessibilityLabel(Text(MacAMPStrings.filterArtists))
                    .accessibilityIdentifier("library.filterArtists")
                    .textFieldStyle(.plain)
                    .font(tokens.typography.callout.font)
                    .frame(maxWidth: 160)
                if !searchText.isEmpty {
                    Button { searchText = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(tokens.colors.textTertiary.resolve(scheme))
                            .font(.system(size: 10))
                    }
                    .buttonStyle(.plain)
                    .help(Text(MacAMPStrings.helpClearSearch))
                    .pointingHandCursor()
                }
            }
            .padding(.horizontal, tokens.spacing.small)
            .padding(.vertical, tokens.spacing.xxSmall)
            .background(Capsule(style: .continuous).fill(tokens.colors.surfaceRaised.resolve(scheme)))
            Spacer()
            Button {
                sortAscending.toggle()
            } label: {
                HStack(spacing: tokens.spacing.xxSmall) {
                    Image(systemName: "textformat")
                    Image(systemName: sortAscending ? "chevron.up" : "chevron.down")
                }
                .font(tokens.typography.caption.font)
                .foregroundStyle(tokens.colors.accent.resolve(scheme))
                .contentShape(Rectangle()) // the gap between the icons too
            }
            .buttonStyle(.plain)
            .help(Text(LibraryGridStrings.sortByName))
            .accessibilityIdentifier("library.sortArtistsByName")
            .pointingHandCursor()
        }
        .padding(.horizontal, tokens.spacing.medium)
        .padding(.vertical, tokens.spacing.xSmall)
    }

    private func grid(_ model: ArtistsBrowserModel) -> some View {
        ScrollView {
            LazyVGrid(
                columns: [GridItem(
                    .adaptive(minimum: LibraryGridMetrics.tileMinWidth),
                    spacing: tokens.spacing.medium
                )],
                spacing: tokens.spacing.medium
            ) {
                ForEach(model.items) { entry in
                    Button { selectedArtist = entry.artist } label: {
                        MediaGridTile(
                            title: entry.artist.name ?? String(localized: LibraryGridStrings.unknownArtist),
                            subtitle: LibraryGridStrings.albumCount(entry.albumCount),
                            fallbackIcon: "person.fill",
                            contentCount: entry.albumCount,
                            artworkLoader: { online in
                                await environment.artwork(
                                    for: entry.artist,
                                    maxPixel: LibraryGridMetrics.tileMinWidth,
                                    online: online
                                )
                            }
                        )
                    }
                    .buttonStyle(.plain)
                    .onAppear { model.loadMoreIfLast(entry) }
                }
            }
            .padding(tokens.spacing.medium)
        }
        .id(model.appliedOrder) // a new order starts at the top
        .background(tokens.colors.canvas.resolve(scheme).opacity(0.25))
    }

    private func start() async {
        guard model == nil else { return }
        let profileId = environment.profileService.activeProfile.id ?? ProfileRecord.guestID
        let model = ArtistsBrowserModel(repository: ArtistRepository(environment.database), profileId: profileId)
        self.model = model
        await model.loadInitial()
    }
}

struct ArtistDetailView: View {
    let artist: ArtistRecord
    var onBack: (() -> Void)?
    var onAlbumSelected: ((AlbumRecord) -> Void)?

    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @State private var model: ArtistAlbumsModel?
    @State private var artistInfo: ArtistInfo?
    @State private var heroImage: CGImage?
    @State private var infoLoaded = false
    @State private var showInfoSheet = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let onBack {
                HStack {
                    Button { onBack() } label: {
                        HStack(spacing: tokens.spacing.xSmall) {
                            Image(systemName: "chevron.left")
                            Text(verbatim: artistName)
                                .font(tokens.typography.headline.font)
                        }
                        .foregroundStyle(tokens.colors.accent.resolve(scheme))
                    }
                    .buttonStyle(.plain)
                    .help(Text(MacAMPStrings.helpBack))
                    .pointingHandCursor()
                    Spacer()
                }
                .padding(.horizontal, tokens.spacing.medium)
                .padding(.vertical, tokens.spacing.small)
                Divider()
            }
            artistHero
            artistBio
            albumGrid
        }
        .task { await start() }
        .task(id: settings.onlineCoversEnabled) { await loadHeroImage() }
        .sheet(isPresented: $showInfoSheet) {
            InfoSheetView(
                title: artistName,
                info: artistInfo?.biography,
                tags: artistInfo?.tags ?? [],
                isLoading: !infoLoaded
            )
            .environment(environment)
            .designTokens(tokens)
        }
        .task(id: artist.id) { await loadBio() }
    }

    private var artistName: String {
        artist.name ?? String(localized: LibraryGridStrings.unknownArtist)
    }

    private var artistHero: some View {
        HStack(alignment: .center, spacing: tokens.spacing.large) {
            HoverInfoButton(
                color: tokens.colors.textPrimary.resolve(scheme),
                help: InfoPanelStrings.artistHeading,
                action: { showInfoSheet = true },
                content: {
                    ZStack {
                        Circle()
                            .fill(tokens.colors.surfaceRaised.resolve(scheme))
                        if let heroImage {
                            Image(decorative: heroImage, scale: 1)
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                        } else {
                            Image(systemName: "person.fill")
                                .font(.system(size: 40))
                                .foregroundStyle(tokens.colors.textTertiary.resolve(scheme))
                        }
                    }
                    .frame(width: 120, height: 120)
                    .clipShape(Circle())
                }
            )
            Text(verbatim: artistName)
                .font(tokens.typography.displayMedium.font)
                .foregroundStyle(tokens.colors.textPrimary.resolve(scheme))
                .lineLimit(2)
                .accessibilityIdentifier("artist.name")
            Spacer(minLength: 0)
        }
        .padding(.horizontal, tokens.spacing.large)
        .padding(.vertical, tokens.spacing.medium)
    }

    @ViewBuilder
    private var artistBio: some View {
        if let text = artistInfo?.biography, !text.isEmpty {
            HoverInfoButton(
                font: .title3,
                color: tokens.colors.accent.resolve(scheme),
                alignment: .topTrailing,
                shadowRadius: 0,
                help: InfoPanelStrings.artistHeading,
                action: { showInfoSheet = true },
                content: {
                    VStack(alignment: .leading, spacing: tokens.spacing.xSmall) {
                        Text(InfoPanelStrings.artistHeading)
                            .font(tokens.typography.headline.font)
                            .foregroundStyle(tokens.colors.textPrimary.resolve(scheme))
                        Text(verbatim: text)
                            .font(tokens.typography.body.font)
                            .foregroundStyle(tokens.colors.textSecondary.resolve(scheme))
                            .fixedSize(horizontal: false, vertical: true)
                            .textSelection(.enabled)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, tokens.spacing.medium)
                    .padding(.vertical, tokens.spacing.small)
                }
            )
        }
    }

    @ViewBuilder
    private var albumGrid: some View {
        if let model {
            if model.albums.isEmpty, model.isLoading {
                StateView.loading()
            } else {
                ScrollView {
                    LazyVGrid(
                        columns: [GridItem(
                            .adaptive(minimum: LibraryGridMetrics.tileMinWidth),
                            spacing: tokens.spacing.medium
                        )],
                        spacing: tokens.spacing.medium
                    ) {
                        ForEach(model.albums, id: \.id) { album in
                            Button { onAlbumSelected?(album) } label: {
                                MediaGridTile(
                                    title: album.title ?? String(localized: LibraryGridStrings.untitledAlbum),
                                    subtitle: album.year.map(String.init),
                                    fallbackIcon: "music.note",
                                    artworkLoader: { online in
                                        await environment.artwork(
                                            for: album,
                                            maxPixel: LibraryGridMetrics.tileMinWidth,
                                            online: online
                                        )
                                    }
                                )
                            }
                            .buttonStyle(.plain)
                            .onAppear { model.loadMoreIfLast(album) }
                        }
                    }
                    .padding(tokens.spacing.medium)
                }
                .background(tokens.colors.canvas.resolve(scheme).opacity(0.25))
            }
        } else {
            StateView.loading()
        }
    }

    private func start() async {
        guard model == nil, let artistId = artist.id else { return }
        let profileId = environment.profileService.activeProfile.id ?? ProfileRecord.guestID
        let model = ArtistAlbumsModel(
            repository: AlbumRepository(environment.database),
            artistId: artistId,
            profileId: profileId
        )
        self.model = model
        await model.loadInitial()
    }

    /// Apart from ``start()``: an online lookup may take a while, and nothing else should
    /// wait for it.
    private func loadHeroImage() async {
        heroImage = await environment.artwork(
            for: artist,
            maxPixel: LibraryGridMetrics.heroArtworkWidth,
            online: settings.onlineCoversEnabled
        )
    }

    private func loadBio() async {
        defer { infoLoaded = true }
        guard settings.onlineDataEnabled else { return }
        let name = artist.name ?? artist.sortName
        guard !name.isEmpty else { return }
        artistInfo = await environment.infoService.artistInfo(name: name, mbid: artist.mbid)
    }
}
