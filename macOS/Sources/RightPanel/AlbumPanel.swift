// AlbumPanel — the picked album in the right panel: its cover, what it is, and its songs.
//
// The songs behave as they do in every other list: click, shift- and command-click pick
// them, a double-click plays the album from there, and the menu is the same one.
import DesignSystem
import Metadata
import Persistence
import Services
import SwiftUI
import ViewModels

struct AlbumPanel: View {
    let albumId: Int64

    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings
    @Environment(NavigationModel.self) private var nav
    @Environment(PlayIntent.self) private var playIntent
    /// The window disables the panel while it is out of sight.
    @Environment(\.isEnabled) private var isEnabled
    @State private var album: AlbumRecord?
    @State private var songs: [TrackRecord] = []
    @State private var info: AlbumInfo?
    @State private var isLoaded = false
    @State private var selection = Set<Int64>()
    @State private var marks = SongMarks()
    @State private var sheets = SongSheets()

    var body: some View {
        List(selection: $selection) {
            if let album {
                AlbumPanelHead(album: album, songs: songs, sheets: sheets)
                    .padding(.bottom, 10)
                    .panelRow()
                ForEach(discs, id: \.number) { disc in
                    if discs.count > 1 {
                        PanelHeading(RightPanelStrings.disc(disc.number))
                            .padding(.top, 10)
                            .padding(.bottom, 4)
                            .panelRow()
                    }
                    ForEach(disc.songs, id: \.id) { song in
                        row(song)
                    }
                }
                if let text = SongAboutModel.text(info?.description) {
                    ReadingText(InfoPanelStrings.albumHeading, text, tags: info?.tags ?? [])
                        .padding(.top, 20)
                        .padding(.bottom, 14)
                        .panelRow()
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .environment(\.defaultMinListRowHeight, 1)
        .background { BareListStyle() }
        .contextMenu(forSelectionType: Int64.self) { ids in
            if !ids.isEmpty { SongMenu(songs: records(ids), sheets: sheets, onPlay: { play(ids) }, extra: {}) }
        } primaryAction: { play($0) }
        .overlay {
            if isLoaded, album == nil || songs.isEmpty {
                HiFiNote(title: LibraryGridStrings.albumsEmpty).padding(PanelMetrics.inset)
            }
        }
        .songSheets(sheets) { await load() }
        .task(id: LoadKey(profile: profile, content: environment.libraryFolders.contentMark)) { await load() }
        .task(id: InfoKey(title: album?.title, artist: artist, isOnline: settings.onlineDataEnabled)) {
            await lookUp()
        }
        .onFavouriteChange(in: environment) { marks.apply($0.trackIds, isFavourite: $0.isFavourite) }
        .onChange(of: playIntent.idlePlayToken) { _, _ in
            if isEnabled { play(selection) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("album.panel")
    }

    private func row(_ song: TrackRecord) -> some View {
        let isCurrent = song.id != nil && song.id == environment.player.currentTrack?.trackID
        return AlbumSongRow(
            song: song,
            state: SongRowState(
                isCurrent: isCurrent,
                isPlaying: isCurrent && environment.player.isPlaying,
                isSelected: song.id.map(selection.contains) ?? false,
                isFavourite: marks.isFavourite(song),
                karaoke: environment.karaokeRowState(filePath: song.filePath, enabled: settings.karaokeEnabled)
            ),
            // Said only where it says something new: on a compilation.
            artist: song.artistName == artist ? nil : song.artistName,
            actions: SongRowActions(
                play: { isCurrent ? environment.player.togglePlayPause() : play(Set([song.id].compactMap(\.self))) },
                toggleSelection: {},
                toggleFavourite: { marks.toggleFavourite(song, in: environment) },
                makeKaraoke: environment.karaokeRenderAction(
                    filePath: song.filePath,
                    enabled: settings.karaokeEnabled
                ),
                dequeueKaraoke: environment.karaokeDequeueAction(
                    filePath: song.filePath,
                    enabled: settings.karaokeEnabled
                )
            )
        )
        .tag(song.id ?? 0)
        .itemProvider { SongDrag.provider(for: song) }
        .panelRow(inset: PanelMetrics.inset - 8)
        .accessibilityIdentifier("album.song.\(song.id ?? 0)")
    }

    private struct Disc {
        let number: Int
        var songs: [TrackRecord]
    }

    private var discs: [Disc] {
        songs.reduce(into: []) { discs, song in
            let number = song.discNumber ?? 1
            if discs.last?.number == number {
                discs[discs.count - 1].songs.append(song)
            } else {
                discs.append(Disc(number: number, songs: [song]))
            }
        }
    }

    private var artist: String? {
        AlbumPanelHead.artist(of: songs)
    }

    // MARK: Loading

    private var profile: Int64 {
        TrackRowActions(environment: environment).activeProfileId
    }

    private struct LoadKey: Equatable {
        let profile: Int64
        let content: LibraryFolderCoordinator.ContentMark
    }

    private struct InfoKey: Equatable {
        let title: String?
        let artist: String?
        let isOnline: Bool
    }

    private func load() async {
        let id = albumId
        await marks.load(environment)
        let found = try? await environment.database.writer.read { try AlbumRecord.fetchOne($0, key: id) }
        let songs = await AlbumActions(environment: environment).songs(of: id)
        guard !Task.isCancelled else { return }
        album = found ?? nil
        self.songs = songs
        isLoaded = true
    }

    private func lookUp() async {
        guard settings.onlineDataEnabled, let title = album?.title, !title.isEmpty else {
            info = nil
            return
        }
        let found = await environment.infoService.albumInfo(title: title, artist: artist, mbid: nil)
        guard !Task.isCancelled else { return }
        info = found
    }

    // MARK: Playing

    private func records(_ ids: Set<Int64>) -> [TrackRecord] {
        songs.filter { $0.id.map(ids.contains) ?? false }
    }

    /// The album, from the first of the given songs on.
    private func play(_ ids: Set<Int64>) {
        AlbumActions(environment: environment).play(songs, of: albumId, from: records(ids).first?.id)
    }
}

private extension View {
    func panelRow(inset: CGFloat = PanelMetrics.inset) -> some View {
        listRowInsets(EdgeInsets(top: 0, leading: inset, bottom: 0, trailing: inset))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
    }
}

/// Cover, names, and the buttons for the album as a whole.
private struct AlbumPanelHead: View {
    let album: AlbumRecord
    let songs: [TrackRecord]
    let sheets: SongSheets

    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @State private var cover: CGImage?

    private static let coverSize: CGFloat = 200

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ArtworkView(image: cover, cornerRadius: 7, shadow: tokens.elevation.medium)
                .frame(width: Self.coverSize, height: Self.coverSize)
                .contextMenu { menu }
            Text(verbatim: album.title ?? String(localized: LibraryGridStrings.untitledAlbum))
                .font(.system(size: 21, weight: .semibold))
                .tracking(-0.3)
                .foregroundStyle(tokens.hifi.text.resolve(scheme))
                .textSelection(.enabled)
                .padding(.top, 16)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("album.title")
            if let artist = Self.artist(of: songs) {
                ArtistLink(name: artist, artistId: songs.first?.artistId ?? album.artistId)
                    .font(.system(size: 14, weight: .medium))
                    .hiFiInk()
                    .padding(.top, 3)
            }
            Text(verbatim: summary)
                .font(.system(size: 13.5, weight: .medium))
                .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                .padding(.top, 3)
            HStack(spacing: 10) {
                HeaderButton(icon: "play.fill", title: MacAMPStrings.menuPlay, tone: .primary) {
                    AlbumActions(environment: environment).play(songs, of: album.id ?? 0)
                }
                .accessibilityIdentifier("album.play")
                HeaderButton(icon: "shuffle", title: LibraryGridStrings.shuffle) {
                    AlbumActions(environment: environment).play(songs, of: album.id ?? 0, shuffled: true)
                }
                .accessibilityIdentifier("album.shuffle")
            }
            .disabled(songs.isEmpty)
            .padding(.top, 14)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 8)
        .task(id: CoverKey(isOnline: settings.onlineCoversEnabled, songs: songs.count)) {
            let image = await environment.artwork(
                for: album,
                maxPixel: Self.coverSize * 2,
                online: settings.onlineCoversEnabled
            )
            guard !Task.isCancelled else { return }
            cover = image
        }
    }

    @ViewBuilder
    private var menu: some View {
        if let id = album.id {
            AlbumMenu(albumId: id, artistId: songs.first?.artistId ?? album.artistId, sheets: sheets)
        }
    }

    private struct CoverKey: Equatable {
        let isOnline: Bool
        let songs: Int
    }

    /// `2023, 12 songs, 51 minutes`.
    private var summary: String {
        let songs = SongListStrings.summary(
            count: songs.count,
            seconds: songs.reduce(0) { $0 + ($1.duration ?? 0) }
        )
        return album.year.map { "\($0), \(songs)" } ?? songs
    }

    /// Whom the album is by: its album artist, or the artist all its songs share.
    static func artist(of songs: [TrackRecord]) -> String? {
        if let owner = songs.first?.albumArtist, !owner.isEmpty { return owner }
        let names = Set(songs.compactMap(\.artistName).filter { !$0.isEmpty })
        return names.count == 1 ? names.first : nil
    }
}

private struct AlbumSongRow: View {
    let song: TrackRecord
    let state: SongRowState
    let artist: String?
    let actions: SongRowActions

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 8) {
            number
                .frame(width: 24, alignment: .leading)
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: song.displayTitle)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(
                        state.isCurrent
                            ? CoverGlow.macAMP.glyph(for: scheme).color
                            : tokens.hifi.text.resolve(scheme)
                    )
                    .help(Text(verbatim: song.displayTitle))
                if let artist, !artist.isEmpty {
                    Text(verbatim: artist)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                }
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            if let karaoke = state.karaoke {
                KaraokeBadge(state: karaoke, onDequeue: actions.dequeueKaraoke).hiFiInk()
            } else if isHovered, let make = actions.makeKaraoke {
                KaraokeRenderButton(action: make).hiFiInk()
            }
            if isHovered || state.isFavourite {
                FavouriteButton(isFavourite: state.isFavourite, action: actions.toggleFavourite)
                    .font(.system(size: 13))
                    .hiFiInk()
            }
            if let duration = song.duration {
                Text(verbatim: SongWaveGeometry.clock(duration))
                    .font(.system(size: 13, weight: .medium).monospacedDigit())
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
            }
        }
        .padding(.horizontal, 8)
        .frame(height: artist == nil ? 38 : 46)
        .opacity(song.availability == .present ? 1 : 0.55)
        .background {
            if state.isSelected || state.isCurrent || isHovered {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(
                        state.isSelected
                            ? tokens.hifi.pick.resolve(scheme).opacity(0.2)
                            : tokens.hifi.veil.resolve(scheme).opacity(state.isCurrent ? 0.12 : 0.07)
                    )
            }
        }
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(state.isSelected ? .isSelected : [])
    }

    /// The song's number, which turns into its play button under the pointer.
    private var number: some View {
        Button(action: actions.play) {
            Group {
                if isHovered {
                    Image(systemName: state.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(tokens.hifi.text.resolve(scheme))
                } else if state.isCurrent {
                    Image(systemName: "waveform")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(CoverGlow.macAMP.glyph(for: scheme).color)
                        .symbolEffect(.variableColor.iterative.reversing, isActive: state.isPlaying && !reduceMotion)
                } else {
                    Text(verbatim: song.trackNumber.map(String.init) ?? "")
                        .font(.system(size: 13, weight: .medium).monospacedDigit())
                        .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                }
            }
            .frame(width: 24, height: 34, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
        .help(Text(state.isPlaying ? MacAMPStrings.helpPause : MacAMPStrings.menuPlay))
        .accessibilityLabel(Text(state.isPlaying ? MacAMPStrings.helpPause : MacAMPStrings.menuPlay))
    }
}
