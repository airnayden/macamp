import DesignSystem
import Persistence
import Services
import SwiftUI
import ViewModels

enum LibraryGridMetrics {
    static let tileMinWidth: CGFloat = 150
    static let heroArtworkWidth: CGFloat = 220
}

struct AlbumsGridView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(NavigationModel.self) private var nav
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @State private var model: AlbumsBrowserModel?
    @State private var selectedAlbum: AlbumRecord?
    @State private var sortAscending = true
    @State private var sortByYear = false
    @State private var searchText = ""

    var body: some View {
        Group {
            if let selectedAlbum {
                AlbumDetailView(album: selectedAlbum, onBack: { self.selectedAlbum = nil })
                    .id(selectedAlbum.id) // each page loads its own songs, once
            } else {
                mainContent
            }
        }
        .task { await start() }
        .onChange(of: environment.libraryFolders.contentMark) { _, _ in
            Task { await model?.refresh() }
        }
        .task(id: nav.albumDetail) { await openAskedFor() }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("albums.view")
    }

    private func openAskedFor() async {
        guard let albumId = nav.albumDetail else { return }
        let record = try? await environment.database.writer.read { try AlbumRecord.fetchOne($0, key: albumId) }
        guard !Task.isCancelled else { return }
        if let record { selectedAlbum = record }
        nav.albumDetail = nil
    }

    @ViewBuilder
    private var mainContent: some View {
        if let model {
            if model.items.isEmpty, !model.isFiltering {
                if model.isLoading {
                    StateView.loading()
                } else {
                    StateView(
                        systemImage: LibrarySection.albums.systemImage,
                        title: LibraryGridStrings.albumsEmpty,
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
                .onChange(of: order) { _, order in model.setOrder(order) }
            }
        } else {
            StateView.loading()
        }
    }

    private var order: AlbumBrowseOrder {
        let direction: SortDirection = sortAscending ? .ascending : .descending
        return sortByYear ? .year(direction) : .title(direction)
    }

    private var sortBar: some View {
        HStack(spacing: tokens.spacing.small) {
            HStack(spacing: tokens.spacing.xSmall) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(tokens.colors.textTertiary.resolve(scheme))
                    .font(tokens.typography.caption.font)
                TextField(String(localized: MacAMPStrings.filterAlbums), text: $searchText)
                    .accessibilityLabel(Text(MacAMPStrings.filterAlbums))
                    .accessibilityIdentifier("library.filterAlbums")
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
                sortByYear = false
                sortAscending.toggle()
            } label: {
                HStack(spacing: tokens.spacing.xxSmall) {
                    Image(systemName: "textformat")
                    Image(systemName: sortAscending && !sortByYear ? "chevron.up" : "chevron.down")
                }
                .font(tokens.typography.caption.font)
                .foregroundStyle(!sortByYear ? tokens.colors.accent.resolve(scheme) : tokens.colors.textTertiary
                    .resolve(scheme))
                .contentShape(Rectangle()) // the gap between the icons too
            }
            .buttonStyle(.plain)
            .help(Text(LibraryGridStrings.sortByName))
            .accessibilityIdentifier("library.sortAlbumsByName")
            .pointingHandCursor()

            Button {
                sortByYear = true
                sortAscending.toggle()
            } label: {
                HStack(spacing: tokens.spacing.xxSmall) {
                    Image(systemName: "calendar")
                    Image(systemName: sortAscending && sortByYear ? "chevron.up" : "chevron.down")
                }
                .font(tokens.typography.caption.font)
                .foregroundStyle(sortByYear ? tokens.colors.accent.resolve(scheme) : tokens.colors.textTertiary
                    .resolve(scheme))
                .contentShape(Rectangle()) // the gap between the icons too
            }
            .buttonStyle(.plain)
            .help(Text(LibraryGridStrings.sortByYear))
            .pointingHandCursor()
        }
        .padding(.horizontal, tokens.spacing.medium)
        .padding(.vertical, tokens.spacing.xSmall)
    }

    private func grid(_ model: AlbumsBrowserModel) -> some View {
        ScrollView {
            LazyVGrid(
                columns: [GridItem(
                    .adaptive(minimum: LibraryGridMetrics.tileMinWidth),
                    spacing: tokens.spacing.medium
                )],
                spacing: tokens.spacing.medium
            ) {
                ForEach(model.items) { entry in
                    Button { selectedAlbum = entry.album } label: {
                        MediaGridTile(
                            title: entry.album.title ?? String(localized: LibraryGridStrings.untitledAlbum),
                            subtitle: entry.album.year.map(String.init),
                            fallbackIcon: "music.note",
                            contentCount: entry.trackCount,
                            artworkLoader: { online in
                                await environment.artwork(
                                    for: entry.album,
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
        let model = AlbumsBrowserModel(repository: AlbumRepository(environment.database), profileId: profileId)
        self.model = model
        await model.loadInitial()
    }
}
