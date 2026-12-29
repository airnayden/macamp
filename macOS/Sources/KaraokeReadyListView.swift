// KaraokeReadyListView — the songs that have a karaoke version. Whatever is played from here
// plays without the singer, unlike from every other list.
//
// They are read all at once: making one takes minutes, so there are never very many, and the
// filter has to look through all of them.
import DesignSystem
import Persistence
import Services
import SwiftUI
import ViewModels

struct KaraokeReadyListView: View {
    @Environment(AppEnvironment.self) private var environment

    @State private var model: KaraokeReadyListViewModel?

    var body: some View {
        let shown = model?.filteredRows.map(\.track) ?? []
        VStack(spacing: 0) {
            header(shown)
            if !shown.isEmpty {
                SongTable(
                    songs: shown,
                    source: .karaokeReady,
                    identifier: "karaokeReadyList.song",
                    engagesKaraoke: true,
                    onChange: load
                ) { picked in
                    Divider()
                    Button(role: .destructive) { removeKaraokeVersions(of: picked) } label: {
                        Label {
                            Text(MacAMPStrings.karaokeReadyRemove(picked.count))
                        } icon: {
                            Image(systemName: "trash")
                        }
                    }
                }
            } else if model?.tracks.isEmpty == false {
                NoMatchesView()
            } else if model?.hasLoaded == true {
                EmptyScreen(
                    icon: LibrarySection.karaoke.systemImage,
                    title: MacAMPStrings.karaokeReadyEmptyTitle,
                    message: MacAMPStrings.karaokeReadyEmptyMessage
                )
            } else {
                LoadingScreen()
            }
        }
        .task(id: loadKey) { await load() }
    }

    private func header(_ shown: [TrackRecord]) -> some View {
        ScreenHeader(
            title: String(localized: LibrarySection.karaoke.label),
            detail: shown.isEmpty ? nil : SongListStrings.summary(
                count: shown.count,
                seconds: shown.reduce(0) { $0 + ($1.duration ?? 0) }
            ),
            shortDetail: shown.isEmpty ? nil : SongListStrings.count(shown.count)
        ) {
            if let model, !model.tracks.isEmpty {
                @Bindable var model = model
                HeaderFilterField(
                    prompt: MacAMPStrings.filterTracks,
                    identifier: "karaokeReadyList.searchField",
                    text: $model.searchQuery
                )
            }
        } buttons: {
            if model?.tracks.isEmpty == false {
                PlayAllButtons(songs: shown, source: .karaokeReady, engagesKaraoke: true)
            }
            RightPanelButton()
        }
    }

    private var loadKey: KaraokeReadyLoadKey {
        KaraokeReadyLoadKey(
            profileId: TrackRowActions(environment: environment).activeProfileId,
            version: environment.karaokeReadyStore.version,
            libraryRevision: environment.libraryFolders.revision
        )
    }
}

/// Re-keys `.task` when profile scope, library roots, or the ready set changes.
/// `version` never changes for progress ticks, so the list reloads only when
/// its resolved contents can differ.
struct KaraokeReadyLoadKey: Equatable {
    let profileId: Int64
    let version: Int
    let libraryRevision: Int
}

// MARK: - Loading and removing

private extension KaraokeReadyListView {
    func load() async {
        let profileId = TrackRowActions(environment: environment).activeProfileId
        let model = model ?? KaraokeReadyListViewModel(
            repository: TrackRepository(environment.database),
            activeProfileId: profileId
        )
        self.model = model
        model.activeProfileId = profileId
        try? await model.load(paths: Array(environment.karaokeReadyStore.readyPaths))
    }

    /// Deletes the karaoke versions and leaves the songs themselves alone.
    ///
    /// The rows go when the cache says what it still has, so nothing is taken out of the
    /// list by hand. A version that is playing or about to is kept, and the toast says so.
    func removeKaraokeVersions(of songs: [TrackRecord]) {
        guard let cache = environment.karaokeCache, !songs.isEmpty else { return }
        let paths = songs.map(\.filePath)
        let toast = environment.toast
        Task {
            let removed = await (try? cache.remove(sourcePaths: paths)) ?? 0
            toast.show(text: Self.removalToast(removed: removed, requested: paths.count), icon: "trash")
        }
    }

    static func removalToast(removed: Int, requested: Int) -> String {
        if removed == 0 {
            return String(localized: MacAMPStrings.karaokeReadyKeptInUseToast)
        }
        return removed < requested
            ? MacAMPStrings.karaokeReadyRemovedKeptInUseToast(removed)
            : MacAMPStrings.karaokeReadyRemovedToast(removed)
    }
}

#Preview {
    KaraokeReadyListView()
        .environment(AppEnvironment.preview())
        .environment(AppSettings.preview)
        .environment(NavigationModel())
        .environment(PlayIntent())
        .designTokens(.standard)
        .frame(width: 720, height: 480)
}
