// FavouritesView — the user's favourited tracks, drag-reorderable with DB
// persistence (via the active profile's custom order in profileTrackState, same
// as the folder browser), filterable by genre, and wired to the bottom play bar
// through the reusable `PlayShuffleBar`.
//
// Favourites are a small, user-curated subset, so the whole set is loaded once
// (bounded `TrackRepository.favouriteTracks`) into a local array — the genre
// facets are derived client-side and reorder rewrites every row's position.
import DesignSystem
import Persistence
import Services
import SwiftUI
import ViewModels

struct FavouritesView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings
    @Environment(PlayIntent.self) private var playIntent
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    @State private var favourites: [TrackRecord] = []
    @State private var selection = Set<Int64>()
    @State private var selectedGenre: GenreFilter = .all
    @State private var genreOptions: [GenreFilter] = [.all]
    @State private var isLoading = false
    @State private var localFilter = ""

    var body: some View {
        VStack(spacing: 0) {
            if genreOptions.count > 1 {
                GenreFilterChipBar(options: genreOptions, selection: $selectedGenre)
                Divider()
            }
            content
        }
        .task(id: activeProfileId) { await load() }
        .onChange(of: playIntent.idlePlayToken) { _, _ in playSelectionOrFirst() }
        .onFavouriteChange(in: environment) { change in
            guard change.isFavourite else { return drop(change.trackIds) }
            Task { await load() }
        }
    }

    var genreTracks: [TrackRecord] {
        guard !selectedGenre.isAll else { return favourites }
        return favourites.filter { track in
            switch selectedGenre {
            case .all: true
            case .untagged: (track.genre ?? "").isEmpty
            case let .genre(name): track.genre == name
            }
        }
    }

    var displayTracks: [TrackRecord] {
        guard !localFilter.isEmpty else { return genreTracks }
        return genreTracks.filter { $0.matchesFilter(localFilter) }
    }
}

// MARK: - Content

private extension FavouritesView {
    /// Keyed on the list BEFORE the text filter: the field lives in the bar, so a
    /// term nothing matches must not take the bar away with the rows.
    @ViewBuilder
    var content: some View {
        if genreTracks.isEmpty {
            emptyOrLoading
        } else {
            VStack(spacing: 0) {
                PlayShuffleBar(
                    tracks: displayTracks,
                    source: .favourites,
                    filterText: $localFilter
                )
                Divider()
                if displayTracks.isEmpty {
                    NoMatchesView()
                } else {
                    trackList
                }
            }
        }
    }

    @ViewBuilder
    var emptyOrLoading: some View {
        if isLoading {
            StateView.loading()
                .synthwaveEmptyBackground()
        } else {
            StateView(
                systemImage: "heart",
                title: FavouritesStrings.emptyTitle,
                message: FavouritesStrings.emptyMessage
            )
            .accessibilityIdentifier("favourites.emptyState")
            .synthwaveEmptyBackground()
        }
    }

    var trackList: some View {
        List(selection: $selection) {
            ForEach(Array(displayTracks.enumerated()), id: \.element.id) { index, track in
                row(track, position: index + 1)
                    .tag(track.id ?? 0)
                    .moveDisabled(!canReorder)
            }
            .onMove(perform: move)
        }
        .scrollContentBackground(.hidden)
        .background(tokens.colors.canvas.resolve(scheme).opacity(0.25))
        .contextMenu(forSelectionType: Int64.self) { ids in
            contextMenu(for: ids)
        } primaryAction: { ids in
            play(ids)
        }
    }

    func row(_ track: TrackRecord, position: Int) -> some View {
        TrackListRow(
            number: position,
            title: track.title ?? track.filePath,
            artist: track.artistName,
            artistId: track.artistId,
            duration: track.duration,
            isPlaying: isPlaying(track),
            availability: track.availability,
            isFavourite: true,
            onToggleFavourite: { removeFavourite(track) },
            karaokeState: environment.karaokeRowState(
                filePath: track.filePath,
                enabled: settings.karaokeEnabled
            ),
            onRequestKaraokeRender: environment.karaokeRenderAction(
                filePath: track.filePath,
                enabled: settings.karaokeEnabled
            ),
            onDequeueKaraoke: environment.karaokeDequeueAction(
                filePath: track.filePath,
                enabled: settings.karaokeEnabled
            )
        )
    }
}

// MARK: - Context menu

private extension FavouritesView {
    @ViewBuilder
    func contextMenu(for ids: Set<Int64>) -> some View {
        Button { play(ids) } label: {
            Label { Text(MacAMPStrings.menuPlay) } icon: { Image(systemName: "play.fill") }
        }
        Button { playNext(ids) } label: {
            Label { Text(MacAMPStrings.menuPlayNext) } icon: { Image(systemName: "text.insert") }
        }
        Button { enqueue(ids) } label: {
            Label { Text(MacAMPStrings.menuAddToQueue) } icon: { Image(systemName: "text.append") }
        }
        KaraokeRenderMenuButton(
            filePaths: refs(for: ids).map(\.filePath),
            enabled: settings.karaokeEnabled
        )
        Divider()
        Button(role: .destructive) { removeFavourites(ids) } label: {
            Label { Text(FavouritesStrings.remove) } icon: { Image(systemName: "heart.slash") }
        }
    }
}

// MARK: - Loading + helpers

private extension FavouritesView {
    var activeProfileId: Int64 {
        environment.profileService.activeProfile.id ?? ProfileRecord.guestID
    }

    func load() async {
        isLoading = true
        defer { isLoading = false }
        let repository = TrackRepository(environment.database)
        let profileId = activeProfileId
        let loaded = await (try? Task.detached {
            try repository.favouriteTracks(profileId: profileId).map(\.track)
        }.value) ?? []
        favourites = loaded
        computeGenreOptions()
    }

    func computeGenreOptions() {
        let genres = Set(favourites.compactMap { track -> String? in
            guard let value = track.genre, !value.isEmpty else { return nil }
            return value
        })
        let includesUntagged = favourites.contains { ($0.genre ?? "").isEmpty }
        let facets = LibraryGenreFacets(genres: genres.sorted(), includesUntagged: includesUntagged)
        genreOptions = GenreFilter.options(from: facets)
        if !genreOptions.contains(selectedGenre) { selectedGenre = .all }
    }

    func isPlaying(_ track: TrackRecord) -> Bool {
        guard let trackID = track.id else { return false }
        return trackID == environment.player.currentTrack?.trackID
    }
}

// MARK: - Actions

private extension FavouritesView {
    /// A drag reports positions in the rows ON SCREEN, while `move` applies them to the
    /// whole list — so with rows hidden by the genre chip or the text filter it would
    /// move a different track, and save that order.
    var canReorder: Bool {
        selectedGenre.isAll && localFilter.isEmpty
    }

    func move(from source: IndexSet, to destination: Int) {
        guard canReorder else { return }
        favourites.move(fromOffsets: source, toOffset: destination)
        environment.coordinator.reorderQueue(favourites.map { TrackRef(record: $0) })
        environment.queue.refresh()
        let updates = favourites.enumerated().compactMap { offset, track -> (trackId: Int64, position: Int)? in
            guard let trackId = track.id else { return nil }
            return (trackId: trackId, position: offset)
        }
        let repository = TrackRepository(environment.database)
        let profileId = activeProfileId
        Task { try? await repository.updateCustomPositions(profileId: profileId, updates) }
    }

    func refs(for ids: Set<Int64>) -> [TrackRef] {
        displayTracks.filter { ids.contains($0.id ?? 0) }.map { TrackRef(record: $0) }
    }

    func play(_ ids: Set<Int64>) {
        let allRefs = displayTracks.map { TrackRef(record: $0) }
        guard !allRefs.isEmpty else { return }
        let clickedId = ids.first
        let startIndex = allRefs.firstIndex(where: { $0.trackID == clickedId }) ?? 0
        environment.coordinator.setQueue(allRefs, startingAt: startIndex, source: .favourites)
        environment.queue.refresh()
    }

    func playSelectionOrFirst() {
        if !selection.isEmpty { play(selection) }
        else if let first = displayTracks.first?.id { play([first]) }
    }

    func enqueue(_ ids: Set<Int64>) {
        let selected = refs(for: ids)
        guard !selected.isEmpty else { return }
        environment.coordinator.enqueueManual(contentsOf: selected)
        environment.queue.refresh()
    }

    func playNext(_ ids: Set<Int64>) {
        let selected = refs(for: ids)
        guard !selected.isEmpty else { return }
        environment.coordinator.playNextManual(contentsOf: selected)
        environment.queue.refresh()
    }

    func removeFavourite(_ track: TrackRecord) {
        guard let trackId = track.id else { return }
        drop([trackId])
        TrackRowActions(environment: environment).toggleFavourite(track, wasFavourite: true)
    }

    func drop(_ ids: Set<Int64>) {
        guard favourites.contains(where: { ids.contains($0.id ?? 0) }) else { return }
        favourites.removeAll { ids.contains($0.id ?? 0) }
        computeGenreOptions()
    }

    func removeFavourites(_ ids: Set<Int64>) {
        drop(ids)
        let count = ids.count
        let repository = TrackRepository(environment.database)
        let profileId = activeProfileId
        Task {
            for trackId in ids {
                try? await repository.setFavourite(profileId: profileId, trackId: trackId, isFavourite: false)
            }
            environment.announceFavourites(
                FavouriteChange(profileId: profileId, trackIds: ids, isFavourite: false)
            )
        }
        environment.toast.show(
            text: "\(String(localized: FavouritesStrings.removedToast)) (\(count))",
            icon: "heart.slash"
        )
    }
}

#Preview {
    FavouritesView()
        .environment(AppEnvironment.preview())
        .environment(AppSettings.preview)
        .environment(PlayIntent())
        .designTokens(.standard)
        .frame(width: 720, height: 480)
}
