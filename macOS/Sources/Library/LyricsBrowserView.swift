// LyricsBrowserView — every song whose words are saved. Picking one shows its lyrics in the
// right panel without playing it.
import DesignSystem
import Lyrics
import Persistence
import Services
import SwiftUI
import ViewModels

struct LyricsBrowserView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings
    @Environment(NavigationModel.self) private var nav

    /// The songs of the loaded rows. They follow a moment after the rows themselves.
    @State private var songs: [TrackRecord] = []
    @State private var hasLoaded = false

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(
                title: String(localized: LibrarySection.lyrics.label),
                detail: model.totalCount > 0 ? SongListStrings.count(model.totalCount) : nil
            ) {
                EmptyView()
            } buttons: {
                if !songs.isEmpty {
                    HeaderButton(icon: "magnifyingglass", title: MacAMPStrings.lyricsBrowserFindLine) {
                        nav.openSearch()
                    }
                    .accessibilityIdentifier("lyrics.findLine")
                }
                RightPanelButton()
            }
            if !songs.isEmpty {
                SongTable(
                    songs: songs,
                    source: .librarySection(LibrarySection.lyrics.rawValue),
                    identifier: "lyrics.song",
                    onPick: preview,
                    onReachEnd: { Task { try? await model.loadMore() } },
                    synced: Set(model.tracks.lazy.filter(\.isSynced).map(\.trackId)),
                    onChange: { await readSongs(again: true) },
                    extra: { _ in }
                )
            } else if hasLoaded, model.tracks.isEmpty {
                EmptyScreen(
                    icon: LibrarySection.lyrics.systemImage,
                    title: MacAMPStrings.lyricsBrowserEmptyTitle,
                    message: MacAMPStrings.lyricsBrowserEmptyMessage
                )
            } else {
                LoadingScreen()
            }
        }
        .task(id: activeProfileId) {
            model.activeProfileId = activeProfileId
            try? await model.loadInitial()
            hasLoaded = true
        }
        .task(id: model.tracks.map(\.trackId)) { await readSongs(again: false) }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("lyrics.view")
    }
}

private extension LyricsBrowserView {
    var model: LyricsBrowserViewModel {
        environment.lyricsBrowser
    }

    var activeProfileId: Int64 {
        TrackRowActions(environment: environment).activeProfileId
    }

    /// - Parameter again: also the songs that are here already, after their tags were edited.
    func readSongs(again: Bool) async {
        let ids = model.tracks.map(\.trackId)
        var known = Dictionary(
            uniqueKeysWithValues: again ? [] : songs.compactMap { song in song.id.map { ($0, song) } }
        )
        let repository = TrackRepository(environment.database)
        let missing = ids.filter { known[$0] == nil }
        for start in stride(from: 0, to: missing.count, by: TrackRepository.tracksPerRead) {
            let chunk = Array(missing[start ..< min(start + TrackRepository.tracksPerRead, missing.count)])
            for song in await (try? repository.tracks(ids: chunk)) ?? [] {
                if let id = song.id { known[id] = song }
            }
        }
        guard !Task.isCancelled else { return }
        songs = ids.compactMap { known[$0] }
    }

    /// Shows the words of the song picked last. Whether they may be looked up online is the
    /// listener's setting for the whole app.
    func preview(_ ids: Set<Int64>) {
        guard ids.count == 1, let row = model.tracks.first(where: { ids.contains($0.trackId) }) else { return }
        model.select(row.trackRef, options: settings.onlineLyricsEnabled ? .online : .offline)
        nav.revealRightPanel(.lyrics)
    }
}

#Preview {
    LyricsBrowserView()
        .environment(AppEnvironment.preview())
        .environment(AppSettings.preview)
        .environment(NavigationModel())
        .environment(PlayIntent())
        .designTokens(.standard)
        .frame(width: 720, height: 480)
}
