// LibraryBrowserActions — the data loading, drag-import, and playback / playlist /
// favourite mutations behind ``LibraryBrowserView``.
//
// Split out of the view file purely to keep each source under the SwiftLint
// file-length and type-body-length limits; the members are internal (not private)
// because the view's body/menu/table in the sibling file invoke them. Every
// database touch routes through the shared view models / repositories.
import DesignSystem
import Persistence
import Services
import SwiftUI
import ViewModels

/// Composite `.task(id:)` key for ``LibraryBrowserView``'s initial load: pairs the
/// selected library-root filter with the active profile id, so a profile switch
/// re-fires the load even when `filterRootPath` is unchanged (the "All Tracks" case).
struct LibraryBrowserLoadKey: Hashable {
    let filterRootPath: String?
    let profileId: Int64
}

// MARK: - Loading + derived state

extension LibraryBrowserView {
    var activeProfileId: Int64 {
        environment.profileService.activeProfile.id ?? ProfileRecord.guestID
    }

    var playbackSource: PlaybackSource {
        if let filterRootPath {
            return .folder(path: filterRootPath)
        }
        return .librarySection(LibrarySection.allTracks.rawValue)
    }

    var loadKey: LibraryBrowserLoadKey {
        LibraryBrowserLoadKey(filterRootPath: filterRootPath, profileId: activeProfileId)
    }

    func handleDrop(_ urls: [URL]) -> Bool {
        let importer = DropImporter(scanner: environment.scanner)
        let access = environment.libraryAccess
        let plan = importer.plan(for: urls, existingRoots: access.roots.map(\.url))
        guard !plan.isEmpty else { return false }
        Task { await environment.libraryFolders.importDrop(plan) }
        return true
    }

    var addFolderAction: StateView.Action {
        StateView.Action(title: FileAccessStrings.addFolder, systemImage: "plus") {
            Task { await environment.libraryAccess.requestAccess() }
        }
    }

    func syncSourceTracks() {
        sourceTracks = if filterRootPath != nil {
            applyingGenreFilter(folderModel?.tracks ?? [])
        } else {
            songs?.tracks ?? []
        }
        rebuildDerivedRows()
    }

    var isLoadingTracks: Bool {
        if filterRootPath != nil {
            folderModel?.isLoading ?? false
        } else {
            songs?.isLoading ?? true
        }
    }

    /// Whether a drag may change the folder's own order.
    ///
    /// Under Name or Date added the row order is the QUERY's, so a drag would persist
    /// positions the next page load discards — the gate must close before the drag, not
    /// after.
    var canReorderOutline: Bool {
        FolderReorderPolicy.allowsReorder(
            filterRootPath: filterRootPath,
            isGenreFilterAll: selectedGenre.isAll,
            filesSort: settings.folderSort.browser
        )
    }

    func load() async {
        configureLocalSearch()
        await marks.load(environment)
        await loadGenreOptions()
        await reloadTracks()
    }

    func loadGenreOptions() async {
        let repository = TrackRepository(environment.database)
        let loaded: LibraryGenreFacets? = if let filterRootPath {
            try? await repository.distinctGenres(rootPath: filterRootPath)
        } else {
            try? await repository.distinctGenres(profileId: activeProfileId)
        }
        let facets = loaded ?? LibraryGenreFacets(genres: [], includesUntagged: false)
        genreOptions = GenreFilter.options(from: facets)
        if !genreOptions.contains(selectedGenre) {
            selectedGenre = .all
        }
    }

    /// Reads the active window again, from its first song.
    func reloadTracks() async {
        if let filterRootPath {
            await reloadFolder(filterRootPath)
        } else {
            await reloadSongs()
        }
    }

    /// The folder's window is topped up to a viewport-filling row count (bounded — see
    /// ``fillViewportIfNeeded()``) so a tall window does not paint one page and stall.
    private func reloadFolder(_ rootPath: String) async {
        let repository = TrackRepository(environment.database)
        let model = FolderBrowserViewModel(
            repository: repository,
            rootPath: rootPath,
            activeProfileId: activeProfileId
        )
        folderModel = model
        try? await model.loadInitial()
        syncSourceTracks()
        folderTotals = try? await repository.songTotals(rootPath: rootPath)
        await fillViewportIfNeeded()
    }

    /// The same list is read again in place and keeps its depth. Another genre, order or
    /// profile is another list; the old one stays on screen until the new one has its
    /// first songs, so a click on a heading never blinks.
    private func reloadSongs() async {
        let genre = selectedGenre
        let wanted = order
        let profileId = activeProfileId
        let model = if let songs, songs.genre == genre, songs.order == wanted, songs.profileId == profileId {
            songs
        } else {
            SongListViewModel(
                repository: TrackRepository(environment.database),
                profileId: profileId,
                genre: genre,
                order: wanted
            )
        }
        if songs == nil { songs = model }
        guard await (try? model.load(minimum: LibraryPagination.viewportFillTarget)) != nil,
              genre == selectedGenre, wanted == order, profileId == activeProfileId
        else { return }
        songs = model
        syncSourceTracks()
    }

    /// A heading was clicked. Search results are already here and only change places.
    func orderChanged() {
        rebuildDerivedRows()
        guard filterRootPath == nil else { return }
        Task { await reloadTracks() }
    }

    /// The plays of the song that just ended have gone up, and the one that just started
    /// may have had its lyrics found.
    func refreshFacts(finished: Int64?, started: Int64?) {
        let ids = [finished, started].compactMap(\.self).filter { marks.facts.facts[$0] != nil }
        guard !ids.isEmpty else { return }
        Task {
            try? await Task.sleep(for: .seconds(2))
            await marks.facts.refresh(ids)
        }
    }
}

// MARK: - Selection helpers + playback / playlist / favourite actions

extension LibraryBrowserView {
    /// The songs on screen, in the order they are drawn. An open folder shows levels the
    /// flat window behind it may not have reached yet, so it answers for itself.
    var shownTracks: [TrackRecord] {
        guard filterRootPath != nil, !localSearch.showsResults, let outline else {
            return derivedRows.map(\.track)
        }
        let nested = outline.subtreeRows.compactMap { row -> TrackRecord? in
            guard case let .file(file) = row else { return nil }
            return file.track
        }
        return nested + outline.rootFileRows.map(\.track)
    }

    func refs(for ids: Set<Int64>) -> [TrackRef] {
        records(for: ids).map { TrackRef(record: $0) }
    }

    func records(for ids: Set<Int64>) -> [TrackRecord] {
        shownTracks.filter { $0.id.map(ids.contains) ?? false }
    }

    /// The shared row-action bodies. This screen resolves ids against its own
    /// rendered order and hands the result over; the helper never sees a `Set`.
    var rowActions: TrackRowActions {
        TrackRowActions(environment: environment)
    }

    func editTagsLabel(for ids: Set<Int64>) -> Text {
        ids.count > 1 ? Text(MacAMPStrings.tagsMenuMulti(ids.count)) : Text(MacAMPStrings.tagsMenuSingle)
    }

    func editTags(_ ids: Set<Int64>) {
        guard let request = TrackRowActions.tagEditRequest(for: records(for: ids)) else { return }
        editedTracks = request.records
        tagEditRequest = request
    }

    /// Plays the list from the clicked song on — all of it, not only the rows that
    /// happen to be loaded.
    func play(_ ids: Set<Int64>) {
        let clicked = derivedRows.first { ids.contains($0.id) }?.id ?? ids.first
        Task {
            let refs = await wholeList().map { TrackRef(record: $0) }
            rowActions.play(refs, startingAt: clicked, source: playbackSource)
        }
    }

    func playAll(shuffled: Bool) {
        Task {
            let refs = await wholeList().map { TrackRef(record: $0) }
            guard !refs.isEmpty else { return }
            rowActions.play(shuffled ? refs.shuffled() : refs, startingAt: nil, source: playbackSource)
            environment.player.setShuffle(shuffled)
        }
    }

    /// The play button on a cover: pauses the song that is playing, starts any other.
    func playOrPause(_ track: TrackRecord) {
        if isCurrent(track) {
            environment.player.togglePlayPause()
        } else if let id = track.id {
            play([id])
        }
    }

    /// Every song the list stands for, in the order it shows them.
    ///
    /// A search is what is loaded: its best matches come first, and the rest are matches
    /// nobody has scrolled to.
    private func wholeList() async -> [TrackRecord] {
        if localSearch.showsResults { return derivedRows.map(\.track) }
        guard hasMoreTracks else { return derivedRows.map(\.track) }
        if let filterRootPath {
            let model = FolderBrowserViewModel(
                repository: TrackRepository(environment.database),
                rootPath: filterRootPath,
                pageSize: SongListViewModel.queueLimit,
                activeProfileId: activeProfileId
            )
            try? await model.loadInitial()
            return applyingGenreFilter(model.tracks)
        }
        return await (try? songs?.everySong()) ?? derivedRows.map(\.track)
    }

    func toggleSelection(_ id: Int64) {
        isChecking = true
        if selection.remove(id) == nil { selection.insert(id) }
    }

    func enqueue(_ ids: Set<Int64>) {
        rowActions.enqueue(refs(for: ids))
    }

    func playNext(_ ids: Set<Int64>) {
        rowActions.playNext(refs(for: ids))
    }

    /// In the order on screen: a `Set` has none, and songs picked from an album should
    /// not arrive in the playlist shuffled.
    func addTracks(_ ids: Set<Int64>, toPlaylist playlist: PlaylistRecord) {
        rowActions.addTracks(records(for: ids).compactMap(\.id), toPlaylist: playlist)
    }

    func createPlaylistAndAdd(named name: String, trackIds: Set<Int64>) {
        let ordered = records(for: trackIds).compactMap(\.id)
        Task {
            guard let playlist = try? await environment.playlists.createPlaylist(named: name),
                  let playlistId = playlist.id
            else { return }
            for trackId in ordered {
                try? await environment.playlists.addTrack(trackId, toPlaylist: playlistId)
            }
            try? await environment.playlists.loadInitialPlaylists()
            environment.toast.show(
                text: "\(String(localized: MacAMPStrings.menuAddToPlaylist)) \(name)",
                icon: "music.note.list"
            )
        }
    }

    /// Whether the track menu offers "More Like This".
    ///
    /// The bundle is `.nlCreation`, not `.organization`: the action produces a NEW
    /// playlist through the very code path a typed request takes — the same
    /// ``AssistantViewModel``, the same ``MixGeneratorService``, the same
    /// `createPlaylist` proposal — and that view model's availability probe is
    /// already composed against `.nlCreation`. Gating the menu on `.organization`
    /// while its view model answers to `.nlCreation` would be two switches for one
    /// feature. `.organization` covers rewriting a list the listener already has,
    /// which is what the playlist "Organize…" menu does.
    ///
    /// ABSENT rather than disabled when the bundle is off.
    var showsMoreLikeThis: Bool {
        environment.intelligence != nil && settings.isEnabled(.nlCreation)
    }

    /// The track a similarity mix would be seeded from: the first of `ids` in the
    /// order the listener sees.
    ///
    /// Display order rather than `ids.first` — a `Set` iterates nondeterministically,
    /// so seeding from it would build a different mix each time the same rows were
    /// right-clicked.
    func seedTrack(for ids: Set<Int64>) -> TrackRecord? {
        records(for: ids).first
    }

    /// The menu item's label, naming the seed whenever there is one to name.
    ///
    /// Falls back to the unqualified wording only when the seed has no title — a row
    /// showing a bare file name would otherwise put a path fragment in a menu.
    static func moreLikeThisLabel(for seed: TrackRecord?) -> LocalizedStringResource {
        guard let title = seed?.title, !title.isEmpty else { return AIActionStrings.moreLikeThis }
        return AIActionStrings.moreLikeThisNamed(track: title)
    }

    @ViewBuilder
    func moreLikeThisMenuItem(_ ids: Set<Int64>) -> some View {
        if showsMoreLikeThis {
            let seed = seedTrack(for: ids)
            let isSeedable = seed?.availability == .present
            Button { moreLikeThis(ids) } label: {
                Label {
                    Text(Self.moreLikeThisLabel(for: seed))
                } icon: {
                    Image(systemName: "wand.and.stars")
                }
            }
            .disabled(!isSeedable)
            .help(isSeedable ? AIActionStrings.moreLikeThisHelp : AIActionStrings.moreLikeThisUnavailable)
            .accessibilityIdentifier("track.action.moreLikeThis")
        }
    }

    /// Proposes a playlist built around the selected track, then hands it to the
    /// window's review sheet.
    ///
    /// A `missing` or `externalOffline` seed is refused HERE as well as in the menu:
    /// the item is greyed out rather than hidden so the listener sees WHY, and the
    /// guard means a keyboard route to the same action cannot get past it. Writes
    /// nothing — the proposal is reviewed before anything is saved.
    func moreLikeThis(_ ids: Set<Int64>) {
        guard let assistant = environment.intelligence?.assistant,
              let seed = seedTrack(for: ids),
              let trackId = seed.id,
              seed.availability == .present
        else { return }
        let title = seed.title ?? (seed.filePath as NSString).lastPathComponent
        let profileId = activeProfileId
        Task { @MainActor in
            let proposal = await assistant.proposeMix(
                from: .similaritySeed(trackId: trackId),
                named: String(localized: AIActionStrings.moreLikeName(track: title)),
                profileId: profileId
            )
            guard let proposal else {
                environment.toast.show(text: String(localized: AIActionStrings.nothingToPropose))
                return
            }
            nav.pendingProposal = proposal
        }
    }

    func isCurrent(_ track: TrackRecord) -> Bool {
        guard let trackId = track.id else { return false }
        return trackId == environment.player.currentTrack?.trackID
    }
}
