// ArtistPage — one artist: their songs, the most played first, and their albums beside
// them. In a narrow window the albums stand above the songs instead.
import DesignSystem
import Metadata
import Persistence
import Services
import SwiftUI
import ViewModels

struct ArtistPage: View {
    let artist: ArtistRecord
    let onBack: () -> Void

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @State private var songs: [TrackRecord] = []
    @State private var totals: ArtistTotals?
    @State private var albums: ArtistAlbumsModel?
    @State private var sheets = SongSheets()

    private static let besideFrom: CGFloat = 860
    private static let stripFrom: CGFloat = 640
    private static let smallTile: CGFloat = 112

    var body: some View {
        GeometryReader { proxy in
            let isWide = proxy.size.width >= Self.besideFrom
            let isTall = proxy.size.height >= Self.stripFrom
            VStack(spacing: 0) {
                topRow
                ArtistHead(
                    artist: artist,
                    totals: totals,
                    pictureSize: isTall ? 148 : 96,
                    onPlay: { play(shuffled: $0) }
                )
                HStack(alignment: .top, spacing: 0) {
                    VStack(spacing: 0) {
                        if !isWide { albumStrip(isTall: isTall) }
                        songList
                    }
                    if isWide, hasAlbums { albumColumn }
                }
            }
        }
        .songSheets(sheets) { await load() }
        .task(id: LoadKey(profile: actions.activeProfileId, content: environment.libraryFolders.contentMark)) {
            await load()
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("artist.page")
    }

    private var topRow: some View {
        HStack {
            Button(action: onBack) {
                HStack(spacing: 6) {
                    Image(systemName: "chevron.left").font(.system(size: 11, weight: .bold))
                    Text(LibraryGridStrings.allArtists).font(.system(size: 13.5, weight: .semibold))
                }
                .foregroundStyle(tokens.hifi.gold.resolve(scheme))
                .padding(.vertical, 8)
                .contentShape(Rectangle())
                .wordShade(height: 30, fade: .around)
            }
            .buttonStyle(.plain)
            .help(Text(MacAMPStrings.helpBack))
            .pointingHandCursor()
            .accessibilityIdentifier("artist.back")
            Spacer()
            RightPanelButton()
        }
        .padding(.leading, ScreenMetrics.inset + 10)
        .padding(.trailing, ScreenMetrics.inset + 6)
        .padding(.top, 18)
        .background { WindowHandle() }
    }

    // MARK: Songs

    private var songList: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeading((totals?.plays ?? 0) > 0 ? LibraryGridStrings.mostPlayed : LibraryGridStrings.songs)
                .padding(.leading, ScreenMetrics.inset + 10)
                .padding(.bottom, 4)
            SongTable(
                songs: songs,
                source: .artistDetail(id: artist.id ?? 0),
                identifier: "artist.song",
                isSortable: true,
                onChange: load
            )
        }
    }

    // MARK: Albums

    private var hasAlbums: Bool {
        albums?.albums.isEmpty == false
    }

    private var albumColumn: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeading(LibraryGridStrings.albumsTitle)
                .padding(.bottom, 8)
            ScrollView {
                LazyVGrid(
                    columns: Array(repeating: GridItem(.fixed(Self.smallTile), spacing: 16, alignment: .top), count: 2),
                    alignment: .leading,
                    spacing: 18
                ) { tiles }
                    .padding(4)
                    .padding(.bottom, 24)
            }
            .padding(.horizontal, -4)
        }
        .frame(width: Self.smallTile * 2 + 16)
        .padding(.trailing, ScreenMetrics.inset + 10)
        .padding(.leading, 6)
    }

    /// Covers in a row, and in a low window only their names.
    @ViewBuilder
    private func albumStrip(isTall: Bool) -> some View {
        if hasAlbums, !isTall, let albums {
            ScrollView(.horizontal) {
                LazyHStack(spacing: 8) {
                    ForEach(albums.albums, id: \.id) { album in
                        AlbumChip(album: album, sheets: sheets).onAppear { albums.loadMoreIfLast(album) }
                    }
                }
                .padding(.horizontal, ScreenMetrics.inset + 10)
            }
            .scrollIndicators(.never)
            .frame(height: 50)
            .padding(.bottom, 12)
        } else if hasAlbums {
            VStack(alignment: .leading, spacing: 6) {
                SectionHeading(LibraryGridStrings.albumsTitle)
                    .padding(.horizontal, ScreenMetrics.inset + 10)
                ScrollView(.horizontal) {
                    LazyHStack(alignment: .top, spacing: 16) { tiles }
                        .padding(.vertical, 5)
                        .padding(.horizontal, ScreenMetrics.inset + 10)
                }
                .scrollIndicators(.never)
                .frame(height: Self.smallTile + 54)
            }
            .padding(.bottom, 10)
        }
    }

    @ViewBuilder
    private var tiles: some View {
        if let albums {
            ForEach(albums.albums, id: \.id) { album in
                AlbumTile(album: album, subtitle: album.year.map(String.init), sheets: sheets)
                    .frame(width: Self.smallTile)
                    .onAppear { albums.loadMoreIfLast(album) }
            }
        }
    }

    // MARK: Loading and playing

    private struct LoadKey: Equatable {
        let profile: Int64
        let content: LibraryFolderCoordinator.ContentMark
    }

    private var actions: TrackRowActions {
        TrackRowActions(environment: environment)
    }

    private func load() async {
        guard let id = artist.id else { return }
        let repository = TrackRepository(environment.database)
        let profile = actions.activeProfileId
        let found = await (try? repository.songs(profileId: profile, artistId: id)) ?? []
        let counted = try? await repository.artistTotals(profileId: profile, artistId: id)
        let model = ArtistAlbumsModel(
            repository: AlbumRepository(environment.database),
            artistId: id,
            profileId: profile
        )
        await model.loadInitial()
        guard !Task.isCancelled else { return }
        songs = found
        totals = counted
        albums = model
    }

    private func play(shuffled: Bool) {
        let refs = songs.map { TrackRef(record: $0) }
        guard !refs.isEmpty else { return }
        actions.play(
            shuffled ? refs.shuffled() : refs,
            startingAt: nil,
            source: .artistDetail(id: artist.id ?? 0)
        )
        environment.player.setShuffle(shuffled)
    }
}

/// The picture, the name, what there is of them, and what was written about them.
private struct ArtistHead: View {
    let artist: ArtistRecord
    let totals: ArtistTotals?
    let pictureSize: CGFloat
    let onPlay: (_ shuffled: Bool) -> Void

    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @State private var picture: CGImage?
    @State private var info: ArtistInfo?
    @State private var showsAll = false

    var body: some View {
        HStack(alignment: .center, spacing: 26) {
            face
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: name)
                    .font(.system(size: pictureSize > 100 ? 44 : 32, weight: .semibold))
                    .tracking(-0.8)
                    .foregroundStyle(tokens.hifi.text.resolve(scheme))
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
                    .shadow(color: wordShadow, radius: 3, y: 1)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("artist.name")
                if let totals {
                    Text(verbatim: LibraryGridStrings.summary(
                        songs: totals.songs,
                        albums: totals.albums,
                        plays: totals.plays
                    ))
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(tokens.hifi.label.resolve(scheme))
                    .shadow(color: wordShadow, radius: 2, y: 1)
                    .wordShade(height: 32, fade: .around)
                    .padding(.top, 4)
                }
                about
                HStack(spacing: 10) {
                    HeaderButton(icon: "play.fill", title: MacAMPStrings.menuPlay, tone: .primary) { onPlay(false) }
                        .accessibilityIdentifier("artist.play")
                    HeaderButton(icon: "shuffle", title: LibraryGridStrings.shuffle) { onPlay(true) }
                }
                .disabled((totals?.songs ?? 0) == 0)
                .padding(.top, 14)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, ScreenMetrics.inset + 10)
        .padding(.top, 8)
        .padding(.bottom, 20)
        .task(id: settings.onlineCoversEnabled) {
            let found = await environment.artwork(for: artist, maxPixel: 320, online: settings.onlineCoversEnabled)
            guard !Task.isCancelled else { return }
            picture = found
        }
        .task(id: settings.onlineDataEnabled) { await lookUp() }
    }

    private var face: some View {
        Circle()
            .fill(tokens.hifi.panel.resolve(scheme).opacity(0.86))
            .overlay {
                if let picture {
                    Image(decorative: picture, scale: 1).resizable().scaledToFill()
                } else {
                    Image(systemName: "person.fill")
                        .font(.system(size: pictureSize * 0.3))
                        .foregroundStyle(tokens.hifi.textSoft.resolve(scheme).opacity(0.7))
                }
            }
            .clipShape(Circle())
            .overlay { Circle().strokeBorder(tokens.hifi.veil.resolve(scheme).opacity(0.12), lineWidth: 1) }
            .frame(width: pictureSize, height: pictureSize)
            .shadow(color: .black.opacity(scheme == .dark ? 0.55 : 0.25), radius: 14, y: 7)
            .accessibilityHidden(true)
    }

    /// The first lines of what was written, and all of it on request.
    @ViewBuilder
    private var about: some View {
        if let text = SongAboutModel.text(info?.biography) {
            HStack(alignment: .lastTextBaseline, spacing: 8) {
                Text(verbatim: text.replacingOccurrences(of: "\n", with: " "))
                    .font(.system(size: 13.5))
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                    .lineLimit(1)
                    .frame(maxWidth: 420, alignment: .leading)
                Button { showsAll = true } label: {
                    Text(LibraryGridStrings.readMore)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(tokens.hifi.gold.resolve(scheme))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .fixedSize()
                .pointingHandCursor()
                .accessibilityIdentifier("artist.readMore")
                .popover(isPresented: $showsAll, arrowEdge: .bottom) {
                    ScrollView {
                        ReadingText(InfoPanelStrings.artistHeading, text, tags: info?.tags ?? [])
                            .padding(18)
                    }
                    .frame(width: 420)
                    .frame(maxHeight: 420)
                }
            }
            .shadow(color: wordShadow, radius: 2, y: 1)
            .wordShade(height: 30, fade: .around)
            .padding(.top, 5)
        }
    }

    private var name: String {
        artist.name ?? String(localized: LibraryGridStrings.unknownArtist)
    }

    private var wordShadow: Color {
        scheme == .dark ? tokens.hifi.stage.dark.color.opacity(0.85) : .clear
    }

    private func lookUp() async {
        let name = artist.name ?? artist.sortName
        guard settings.onlineDataEnabled, !name.isEmpty else {
            info = nil
            return
        }
        let found = await environment.infoService.artistInfo(name: name, mbid: artist.mbid)
        guard !Task.isCancelled else { return }
        info = found
    }
}
