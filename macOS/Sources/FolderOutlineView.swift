// FolderOutlineView — the main window's hierarchical folder browser.
//
// A `.folder` destination used to render one flat, RECURSIVE track list. It now
// renders an outline: the browsed directory's immediate subfolders first (each with
// its recursive track count), then that directory's own direct files. A subfolder's
// chevron expands it INLINE, indented, to any depth; a double-click on the row
// navigates the sidebar selection into it instead.
//
// Written as a ``LibraryBrowserView`` extension — the `LibraryBrowserSearch.swift` /
// `LibraryBrowserPagination.swift` precedent — so the outline reuses the browser's
// existing context menu, playback and favourite actions verbatim, and so
// `LibraryBrowserView.swift` stays inside SwiftLint's type-body budget. `folderList`
// moved here from that file for the same reason.
import DesignSystem
import Persistence
import Services
import SwiftUI
import ViewModels

/// The `.task(id:)` key that rebuilds the outline: a different folder, a profile
/// switch, or a completed import all invalidate every loaded level.
struct FolderOutlineKey: Hashable {
    let rootPath: String
    let profileId: Int64
    let revision: Int
}

// MARK: - Routing

extension LibraryBrowserView {
    /// The browser's list.
    ///
    /// The outline owns `.folder` destinations; the flat keyset list keeps every
    /// other mode — All Tracks, a genre window, and a live in-view search, whose
    /// ranked results span the whole subtree and so belong to no single level.
    @ViewBuilder
    var browseContent: some View {
        if let filterRootPath, !localSearch.showsResults {
            folderOutline(rootPath: filterRootPath)
        } else {
            folderList
        }
    }

    var folderList: some View {
        songPane(order: order, onOpen: play) { columns in
            ForEach(derivedRows) { row in
                songRow(
                    row.track,
                    columns: columns,
                    fade: row.id == derivedRows.last?.id ? .below : .never,
                    onPlay: { playOrPause(row.track) }
                )
                .tag(row.id)
                .itemProvider { SongDrag.provider(for: row.track) }
                .onAppear { loadMoreIfNeeded(row) }
            }
        }
    }

    /// The frame both lists share: headings, rows, menu, and the bar for a selection.
    func songPane(
        order: SongOrder?,
        onOpen: @escaping (Set<Int64>) -> Void,
        @ViewBuilder rows: @escaping (SongColumns) -> some View
    ) -> some View {
        SongListPane(
            selection: $selection,
            showsSelectionBar: isChecking || selection.count > 1,
            order: order,
            albumsAreRare: hasFewAlbums,
            onSort: order == nil ? nil : { self.order = $0 ?? .title },
            songs: records,
            onOpen: onOpen,
            menu: { ids in
                if !ids.isEmpty {
                    SongMenu(
                        songs: records(for: ids),
                        sheets: sheets,
                        canDelete: true,
                        onPlay: { play(ids) },
                        extra: {}
                    )
                }
            },
            bar: { selectionBar },
            rows: rows
        )
    }

    private var hasFewAlbums: Bool {
        if let outline, filterRootPath != nil, !localSearch.showsResults, !outline.rootFileRows.isEmpty {
            return albumsAreRare(among: outline.rootFileRows.lazy.map(\.track))
        }
        return albumsAreRare(among: derivedRows.lazy.map(\.track))
    }

    func songRow(
        _ track: TrackRecord,
        columns: SongColumns,
        indent: CGFloat = 0,
        fade: WordShadeFade = .never,
        onPlay: @escaping () -> Void
    ) -> some View {
        let id = track.id ?? 0
        let isCurrent = isCurrent(track)
        let facts = marks.facts.facts[id]
        return SongRow(
            track: track,
            state: SongRowState(
                isCurrent: isCurrent,
                isPlaying: isCurrent && environment.player.isPlaying,
                isSelected: selection.contains(id),
                isChecking: isChecking || selection.count > 1,
                isFavourite: marks.isFavourite(track),
                plays: facts?.plays,
                bpm: facts?.bpm,
                hasLyrics: facts?.hasLyrics ?? false,
                karaoke: environment.karaokeRowState(filePath: track.filePath, enabled: settings.karaokeEnabled)
            ),
            columns: columns,
            actions: SongRowActions(
                play: onPlay,
                toggleSelection: { toggleSelection(id) },
                toggleFavourite: { marks.toggleFavourite(track, in: environment) },
                makeKaraoke: environment.karaokeRenderAction(
                    filePath: track.filePath,
                    enabled: settings.karaokeEnabled
                ),
                dequeueKaraoke: environment.karaokeDequeueAction(
                    filePath: track.filePath,
                    enabled: settings.karaokeEnabled
                )
            ),
            indent: indent,
            fade: fade
        )
    }

    var selectionBar: some View {
        let picked = records(for: selection)
        let paths = picked.map(\.filePath)
            .filter { environment.canRequestKaraokeRender(filePath: $0, enabled: settings.karaokeEnabled) }
        return SongSelectionBar(
            count: selection.count,
            onPlayNext: { rowActions.playNext(picked.map { TrackRef(record: $0) }) },
            onEditTags: { sheets.editTags(picked) },
            onMakeKaraoke: paths.isEmpty ? nil : { paths.forEach(environment.requestKaraokeRender) },
            onClear: { selection.removeAll() },
            playlistItems: { SongPlaylistChoices(songs: picked, sheets: sheets) }
        )
    }

    func folderOutline(rootPath: String) -> some View {
        outlineList
            .task(id: outlineKey(rootPath)) { await configureOutline(rootPath: rootPath) }
            .onChange(of: selectedGenre) { _, genre in outline?.genreFilter = genre }
            .onChange(of: settings.folderSort.browser) { _, sort in outline?.filesSort = sort }
    }
}

// MARK: - Outline list

private extension LibraryBrowserView {
    /// Two `ForEach`es, not one: the browsed root's own files are always the
    /// contiguous trailing block of the outline, so putting them in their own loop is
    /// what lets `.onMove` cover the root level and nothing else — no index
    /// translation, and a nested level is structurally unreorderable.
    ///
    /// Subfolder rows carry no `.tag`, so they are not selection items and the
    /// collection context menu never builds anything for them.
    @ViewBuilder
    var outlineList: some View {
        if let outline {
            songPane(order: nil, onOpen: { playOutline($0, outline: outline) }, rows: { columns in
                ForEach(outline.subtreeRows) { row in
                    outlineRow(row, columns: columns, outline: outline)
                }
                ForEach(outline.rootFileRows) { file in
                    outlineFileRow(file, columns: columns, outline: outline)
                        .moveDisabled(!canReorderOutlineRoot)
                }
                .onMove(perform: moveOutlineRootFiles)
            })
            .onChange(of: outline.rootFileRows.count + outline.subtreeRows.count, initial: true) { _, _ in
                loadFacts(for: shownTracks)
            }
        } else {
            Color.clear
        }
    }

    @ViewBuilder
    func outlineRow(
        _ row: FolderOutlineRow,
        columns: SongColumns,
        outline: FolderOutlineViewModel
    ) -> some View {
        switch row {
        case let .folder(folder):
            FolderOutlineFolderRow(
                folder: folder,
                onToggle: { Task { await outline.toggle(folder.path) } },
                onOpen: { openFolder(folder.path) },
                endsList: outline.endsWith(row)
            )
            .padding(.leading, FolderTreeMetrics.indent(for: folder.depth))
        case let .file(file):
            outlineFileRow(file, columns: columns, outline: outline)
        }
    }

    func outlineFileRow(
        _ file: FolderOutlineFile,
        columns: SongColumns,
        outline: FolderOutlineViewModel
    ) -> some View {
        songRow(
            file.track,
            columns: columns,
            indent: FolderTreeMetrics.indent(for: file.depth),
            fade: outline.fade(of: file),
            onPlay: {
                if isCurrent(file.track) {
                    environment.player.togglePlayPause()
                } else {
                    playOutline([file.trackId], outline: outline)
                }
            }
        )
        .tag(file.trackId)
        .itemProvider { SongDrag.provider(for: file.track) }
        .onAppear { Task { await outline.prefetchFilesIfNeeded(file) } }
    }
}

// MARK: - Outline actions

private extension LibraryBrowserView {
    /// Today's ``FolderReorderPolicy`` rule plus the search clause: a live in-view
    /// query replaces the rows wholesale, so a drag would persist positions that
    /// describe no folder's real order.
    var canReorderOutlineRoot: Bool {
        canReorderOutline && localFilter.isEmpty
    }

    func outlineKey(_ rootPath: String) -> FolderOutlineKey {
        FolderOutlineKey(
            rootPath: rootPath,
            profileId: activeProfileId,
            revision: environment.libraryFolders.revision
        )
    }

    func configureOutline(rootPath: String) async {
        let model = FolderOutlineViewModel(
            repository: TrackRepository(environment.database),
            rootPath: rootPath,
            activeProfileId: activeProfileId,
            filesSort: settings.folderSort.browser
        )
        model.genreFilter = selectedGenre
        outline = model
        await model.load()
    }

    /// Queues the visible files of the clicked row's OWN level, so a double-click in
    /// a nested folder plays that folder rather than the whole subtree.
    func playOutline(_ ids: Set<Int64>, outline: FolderOutlineViewModel) {
        guard let clickedId = ids.first,
              let levelPath = outline.levelPath(forTrack: clickedId)
        else { return }
        let refs = outline.visibleFiles(in: levelPath).map { TrackRef(record: $0) }
        guard !refs.isEmpty else { return }
        let startIndex = refs.firstIndex(where: { $0.trackID == clickedId }) ?? 0
        environment.coordinator.setQueue(refs, startingAt: startIndex, source: playbackSource)
        environment.queue.refresh()
    }

    func moveOutlineRootFiles(from source: IndexSet, to destination: Int) {
        guard let outline,
              let reordered = outline.moveRootFiles(
                  from: source,
                  to: destination,
                  isEnabled: canReorderOutlineRoot
              )
        else { return }
        environment.coordinator.reorderQueue(reordered.map { TrackRef(record: $0) })
        environment.queue.refresh()
    }

    /// Navigates the sidebar selection into `path`.
    ///
    /// `MainWindowContent.folderPath(for:)` resolves a `.folder(rootId:)` through
    /// `FolderSidebarViewModel.path(forId:)`, which maps only the nodes the SIDEBAR
    /// tree has MATERIALIZED — a synthesized id for a folder the sidebar never
    /// expanded resolves to `nil` and would silently fall back to All Tracks.
    /// Expanding the ancestor chain first registers the node (and reveals it in the
    /// tree), so the id resolves by the time the selection changes.
    func openFolder(_ path: String) {
        guard let filterRootPath else { return }
        let sidebar = environment.libraryFolders.sidebar
        let chain = Self.ancestorChain(from: filterRootPath, to: path)
        Task {
            for ancestor in chain {
                await sidebar.expand(ancestor)
                await sidebar.loadChildren(of: ancestor)
            }
            nav.sidebar = .folder(rootId: FolderSidebarViewModel.stableRootId(forPath: path))
        }
    }

    /// Every directory from `root` down to `path`'s parent, top-down.
    static func ancestorChain(from root: String, to path: String) -> [String] {
        var chain: [String] = []
        var current = (path as NSString).deletingLastPathComponent
        while current.count >= root.count, current.hasPrefix(root) {
            chain.append(current)
            let parent = (current as NSString).deletingLastPathComponent
            if parent == current { break }
            current = parent
        }
        return chain.reversed()
    }
}

private extension FolderOutlineViewModel {
    /// Whether nothing is listed below this row.
    func endsWith(_ row: FolderOutlineRow) -> Bool {
        let last = rootFileRows.last.map { FolderOutlineRow.file($0).id } ?? subtreeRows.last?.id
        return row.id == last
    }

    /// The browsed folder's own songs stand under its subfolders, whose rows are shaded
    /// only behind their names.
    func fade(of file: FolderOutlineFile) -> WordShadeFade {
        let isLast = endsWith(.file(file))
        let isFirst = !subtreeRows.isEmpty && file.id == rootFileRows.first?.id
        return isFirst ? (isLast ? .around : .above) : (isLast ? .below : .never)
    }
}
