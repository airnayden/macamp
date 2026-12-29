import DesignSystem
import Persistence
import Services
import SwiftUI
import ViewModels

/// The song list: every song of the library, or one folder of it.
///
/// Only the loaded window lives in memory — the list renders the visible rows, and a row
/// near the end pulls the next page (never the whole 100k-song library). With no
/// `filterRootPath` it shows every song through ``SongListViewModel``, sorted by the
/// database; with one it shows that folder as an outline (`FolderOutlineView.swift`).
///
/// Loading, playback, menus, paging and search live in sibling extensions
/// (`LibraryBrowser*.swift`) so this file stays within the line budget; the members they
/// touch are therefore internal rather than private.
struct LibraryBrowserView: View {
    /// When non-nil, the browser shows only the tracks under this library-root
    /// folder (the sidebar `.folder(rootId:)` selection); nil shows every song.
    var filterRootPath: String?
    /// Proposes a mix of forgotten favourites; `nil` where that is switched off.
    var onSurpriseMe: (() -> Void)?

    @Environment(AppEnvironment.self) var environment
    @Environment(AppSettings.self) var settings
    @Environment(NavigationModel.self) var nav
    @Environment(PlayIntent.self) private var playIntent
    @Environment(\.designTokens) var tokens
    @Environment(\.colorScheme) var scheme

    @State var selection = Set<Int64>()
    /// A checkbox was used, so every row offers one until the selection is empty again.
    @State var isChecking = false
    @State var localFilter = ""
    /// Non-empty filter text replaces the rows below with ranked FTS5 results and
    /// leaves the browse window untouched, so clearing it restores the list for
    /// free. Wired in `LibraryBrowserSearch.swift`.
    @State var localSearch = LibraryLocalSearchModel()
    /// Snapshot of the active track list, refreshed via `syncSourceTracks()` after
    /// each load, so the list is driven by one `@State` whichever model filled it.
    @State var sourceTracks: [TrackRecord] = []
    /// The rendered rows, derived once per change rather than per body evaluation.
    /// Rebuilt only by ``rebuildDerivedRows()`` (`LibraryBrowserRows.swift`), which
    /// documents every trigger.
    @State var derivedRows: [LibraryTrackRow] = []
    /// `derivedRows`' row id → position, so the scroll prefetch locates a row in
    /// O(1) instead of scanning the window on every `onAppear`.
    @State var rowIndexById: [Int64: Int] = [:]
    @State var order = SongOrder.title
    @State var songs: SongListViewModel?
    @State var folderModel: FolderBrowserViewModel?
    @State var folderTotals: SongTotals?
    @State var marks = SongMarks()
    @State var selectedGenre: GenreFilter = .all
    @State var genreOptions: [GenreFilter] = [.all]
    @State var tagEditRequest: TagEditorRequest?
    /// Songs handed to the tag editor, whose covers may have changed when it closes.
    @State var editedTracks: [TrackRecord] = []
    @State var replayGainWriteRequest: ReplayGainWriteRequest?
    @State var integrityReportRequest: IntegrityReportRequest?
    @State var newPlaylistRequest: NewPlaylistRequest?
    @State var deleteTracksConfirm: Set<Int64>?
    @State private var isDropTargeted = false
    @State var prefetchGate = LibraryPrefetchGate()
    /// Per-level outline state for a `.folder` destination; nil in every other mode.
    /// Built and driven in `FolderOutlineView.swift`.
    @State var outline: FolderOutlineViewModel?

    var body: some View {
        withSheets(
            VStack(spacing: 0) {
                header
                content
            }
            .dropDestination(for: URL.self, action: { urls, _ in
                handleDrop(urls)
            }, isTargeted: { targeted in
                isDropTargeted = targeted
            })
            .overlay { dropOverlay }
            .animation(.easeInOut(duration: 0.15), value: isDropTargeted)
            .task(id: loadKey) { await load() }
            .onAppear { Task { await load() } }
            .onChange(of: selectedGenre) { _, _ in
                rebuildDerivedRows()
                Task { await reloadTracks() }
            }
            .onChange(of: order) { _, _ in orderChanged() }
            .onChange(of: environment.libraryFolders.revision) { _, _ in
                Task { await reloadTracks() }
            }
            .onChange(of: localSearch.showsResults) { _, _ in searchModeChanged() }
            .onChange(of: localSearch.results) { _, _ in rebuildDerivedRows() }
            .onChange(of: selection) { _, ids in
                if ids.isEmpty { isChecking = false }
            }
            .onChange(of: environment.player.currentTrack?.trackID) { previous, current in
                refreshFacts(finished: previous, started: current)
            }
            .onFavouriteChange(in: environment) { change in
                marks.apply(change.trackIds, isFavourite: change.isFavourite)
            }
            .onChange(of: playIntent.idlePlayToken) { _, _ in playSelectionOrFirst() }
        )
    }

    @ViewBuilder
    private var content: some View {
        if !showsTrackControls {
            if isLoadingTracks {
                StateView.loading()
                    .synthwaveEmptyBackground()
            } else {
                StateView.empty(action: addFolderAction)
                    .synthwaveEmptyBackground()
            }
        } else {
            filteredContent
        }
    }
}

// MARK: - Header

private extension LibraryBrowserView {
    var header: some View {
        ScreenHeader(
            title: headerTitle,
            detail: headerTotals.map { SongListStrings.summary(count: $0.count, seconds: $0.seconds) },
            shortDetail: headerTotals.map { SongListStrings.count($0.count) }
        ) {
            if showsTrackControls {
                HeaderFilterField(prompt: MacAMPStrings.filterTracks, text: localFilterBinding)
            }
        } buttons: {
            if showsTrackControls {
                if genreOptions.count > 1 {
                    GenreMenu(options: genreOptions, selection: $selectedGenre)
                }
                if filterRootPath != nil {
                    FolderBrowserSortMenu(settings: settings)
                }
                if let onSurpriseMe {
                    HeaderButton(
                        icon: "sparkles",
                        title: AIActionStrings.surpriseMeHelp,
                        isIconOnly: true,
                        action: onSurpriseMe
                    )
                    .accessibilityIdentifier("library.action.surpriseMe")
                }
                HeaderButton(icon: "shuffle", title: MacAMPStrings.playlistShuffle) { playAll(shuffled: true) }
                HeaderButton(icon: "play.fill", title: SongListStrings.playAll, tone: .primary) {
                    playAll(shuffled: false)
                }
                .accessibilityIdentifier("library.playAll")
            }
            RightPanelButton()
        }
    }

    var headerTitle: String {
        filterRootPath.map { ($0 as NSString).lastPathComponent }
            ?? String(localized: MacAMPStrings.sidebarAllTracks)
    }

    /// How many songs the list stands for — the whole of it, not only the loaded rows.
    var headerTotals: SongTotals? {
        let totals = filterRootPath == nil ? songs?.totals : selectedGenre.isAll ? folderTotals : nil
        guard let totals, totals.count > 0, !localSearch.showsResults else { return nil }
        return totals
    }

    func playSelectionOrFirst() {
        if !selection.isEmpty { play(selection) }
        else if let first = derivedRows.first?.id { play([first]) }
    }

    @ViewBuilder
    var dropOverlay: some View {
        if isDropTargeted {
            ZStack {
                RoundedRectangle(cornerRadius: tokens.radii.medium)
                    .strokeBorder(tokens.hifi.gold.resolve(scheme), lineWidth: 2)
                Label {
                    Text(MacAMPStrings.dropImportHint)
                } icon: {
                    Image(systemName: "square.and.arrow.down.fill")
                }
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(tokens.hifi.text.resolve(scheme))
                .padding(.horizontal, 18)
                .hiFiControl(isActive: true)
            }
            .allowsHitTesting(false)
            .transition(.opacity)
        }
    }
}

#Preview {
    LibraryBrowserView()
        .environment(AppEnvironment.preview())
        .environment(AppSettings.preview)
        .environment(NavigationModel())
        .environment(PlayIntent())
        .designTokens(.standard)
        .frame(width: 900, height: 480)
}
