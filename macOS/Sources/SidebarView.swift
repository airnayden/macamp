import DesignSystem
import Persistence
import SwiftUI
import ViewModels

struct SidebarView: View {
    var folders: [FolderSidebarNode] = []
    var onRemoveFolder: ((Int64) -> Void)?
    var onNewPlaylist: () -> Void = {}

    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings
    @Environment(NavigationModel.self) private var nav
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    @State private var renameTarget: PlaylistRecord?
    @State private var renameText = ""
    @State private var deleteTarget: PlaylistRecord?
    @State private var listEdge = SidebarMetrics.edgeWithChevrons
    @State private var rowEnd = WindowPanes.sidebarWidth - SidebarMetrics.rowEdge - SidebarMetrics.trailingGutter

    private nonisolated static let listSpace = "sidebar.list"

    private var sidebarSelectionBinding: Binding<SidebarDestination?> {
        Binding(
            get: { nav.detour == nil ? nav.sidebar : nil },
            set: { if let newValue = $0 { nav.sidebar = newValue } }
        )
    }

    private func expansionBinding(_ section: SidebarSectionID) -> Binding<Bool> {
        Binding(
            get: { nav.isSectionExpanded(section) },
            set: { nav.sidebarSectionExpanded[section.rawValue] = $0 }
        )
    }

    /// `karaokeRender` is non-nil iff a separation model is bundled — the same
    /// authoritative gate `KaraokeBadge` uses (not the unwired availability seam).
    private var karaokeAvailable: Bool {
        settings.karaokeEnabled && environment.karaokeRender != nil
    }

    /// Gated on the SETTING alone, not on `environment.intelligence != nil`: the AI
    /// graph is rebuilt asynchronously off a `withObservationTracking` hop, so it
    /// trails the toggle by a runloop pass. The setting is the immediate,
    /// authoritative answer to "should this row exist", and it is the same value
    /// ``NavigationModel/reconcileAssistant(available:)`` is reconciled against —
    /// so the row and the selection can never disagree.
    private var assistantAvailable: Bool {
        settings.intelligenceEnabled
    }

    private var karaokeReadyCount: Int {
        environment.karaokeReadyBadge.resolvedCount
    }

    private var karaokeQueueCount: Int {
        let store = environment.karaokeQueueStore
        return (store.currentPath != nil ? 1 : 0) + store.pendingPaths.count
    }

    private var activeProfileId: Int64 {
        environment.profileService.activeProfile.id ?? ProfileRecord.guestID
    }

    /// Suggestions that wait for a decision.
    private var waitingProposals: Int? {
        let count = environment.intelligence?.proposals.proposals.count ?? 0
        return count == 0 ? nil : count
    }

    private var karaokeReadyBadgeLoadKey: KaraokeReadyBadgeLoadKey {
        KaraokeReadyBadgeLoadKey(
            readyVersion: environment.karaokeReadyStore.version,
            libraryRevision: environment.libraryFolders.revision,
            profileId: activeProfileId
        )
    }

    var body: some View {
        List(selection: sidebarSelectionBinding) {
            Section(isExpanded: expansionBinding(.library)) {
                ForEach(LibrarySection.libraryRowList) { row($0) }
            } header: {
                sectionHeader(MacAMPStrings.sidebarLibrarySection, id: .library)
            }
            if karaokeAvailable {
                Section(isExpanded: expansionBinding(.karaoke)) {
                    row(.karaoke, count: karaokeReadyCount)
                    row(.karaokeQueue, count: karaokeQueueCount)
                } header: {
                    sectionHeader(MacAMPStrings.sidebarKaraokeSection, id: .karaoke)
                }
            }
            if assistantAvailable {
                Section(isExpanded: expansionBinding(.intelligence)) {
                    row(.assistant, count: waitingProposals)
                } header: {
                    sectionHeader(AssistantPaneStrings.sidebarSection, id: .intelligence)
                }
            }
            Section(isExpanded: expansionBinding(.playlists)) {
                row(.playlists)
                ForEach(environment.playlists.playlists, id: \.playlist.id) { item in
                    playlistRow(item.playlist)
                }
                .onMove { from, destination in
                    environment.playlists.movePlaylists(from: from, to: destination)
                }
            } header: {
                HStack(spacing: 0) {
                    sectionHeader(MacAMPStrings.sidebarPlaylistsSection, id: .playlists)
                    Spacer(minLength: 0)
                    SidebarButton(icon: "plus", help: MacAMPStrings.helpNewPlaylist, action: onNewPlaylist)
                        .accessibilityIdentifier("sidebar.playlists.new")
                }
                .padding(.trailing, SidebarMetrics.headerInset)
                .headerWithButtons(rowEnd: rowEnd)
                .accessibilityElement(children: .contain)
            }
            Section(isExpanded: expansionBinding(.folders)) {
                if !folders.isEmpty {
                    SidebarFolderTreeSection(
                        roots: folders,
                        model: environment.libraryFolders.sidebar,
                        onRemoveFolder: onRemoveFolder
                    )
                }
            } header: {
                foldersSectionHeader
            }
        }
        .listStyle(.sidebar)
        .environment(\.defaultMinListRowHeight, 32)
        .environment(\.sidebarListEdge, listEdge)
        .coordinateSpace(.named(Self.listSpace))
        .accessibilityIdentifier("sidebar.list")
        .scrollContentBackground(.hidden)
        .background { BareListStyle() }
        // On the LIST, not inside the section: a collapsed Folders section renders no
        // content, so a selection change would otherwise go unrecorded.
        .onChange(of: nav.sidebar) { _, destination in
            environment.libraryFolders.sidebar.noteFolderSelection(destination)
        }
        .onChange(of: environment.libraryFolders.revision) { _, _ in
            if case let .folder(id) = nav.sidebar, environment.libraryFolders.sidebar.path(forId: id) == nil {
                nav.fallBack(to: .fixed(.allTracks))
            }
        }
        .task {
            nav.reconcileKaraoke(available: karaokeAvailable)
            nav.reconcileAssistant(available: assistantAvailable)
            if environment.playlists.playlists.isEmpty {
                try? await environment.playlists.loadInitialPlaylists()
            }
        }
        .task(id: karaokeReadyBadgeLoadKey) {
            await environment.karaokeReadyBadge.recompute(profileId: activeProfileId)
        }
        .onChange(of: settings.karaokeEnabled) { _, _ in
            nav.reconcileKaraoke(available: karaokeAvailable)
        }
        .onChange(of: settings.intelligenceEnabled) { _, _ in
            nav.reconcileAssistant(available: assistantAvailable)
        }
        .alert(
            Text(MacAMPStrings.sidebarRenamePlaylist),
            isPresented: Binding(
                get: { renameTarget != nil },
                set: { if !$0 { renameTarget = nil } }
            )
        ) {
            TextField(text: $renameText) { EmptyView() }
            Button(String(localized: MacAMPStrings.playlistCancel)) { renameTarget = nil }
            Button(String(localized: MacAMPStrings.playlistImportDone)) {
                guard let target = renameTarget, target.id != nil else { return }
                Task { try? await environment.playlists.renamePlaylist(target, to: renameText) }
                renameTarget = nil
            }
        }
        .alert(
            Text(MacAMPStrings.sidebarDeletePlaylist),
            isPresented: Binding(
                get: { deleteTarget != nil },
                set: { if !$0 { deleteTarget = nil } }
            )
        ) {
            Button(String(localized: MacAMPStrings.sidebarDeletePlaylist), role: .destructive) {
                guard let target = deleteTarget, let targetId = target.id else { return }
                let name = target.name
                Task {
                    _ = try? await environment.playlists.deletePlaylist(id: targetId)
                    try? await environment.playlists.loadInitialPlaylists()
                    environment.toast.show(
                        text: String(localized: MacAMPStrings.playlistDeletedToast) + " \"\(name)\""
                    )
                }
                if nav.sidebar == .playlist(id: targetId) { nav.sidebar = .fixed(.allTracks) }
                deleteTarget = nil
            }
        } message: {
            if let target = deleteTarget {
                Text(verbatim: "\"\(target.name)\"")
            }
        }
    }

    private func sectionHeader(_ title: LocalizedStringResource, id: SidebarSectionID) -> some View {
        Text(title)
            .font(tokens.heading(12))
            .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
            .padding(.leading, SidebarMetrics.headerInset)
            .accessibilityIdentifier("sidebar.section.\(id.rawValue)")
    }

    private var foldersSectionHeader: some View {
        HStack(spacing: 2) {
            sectionHeader(FolderSidebarStrings.section, id: .folders)
            Spacer(minLength: 0)
            if !folders.isEmpty {
                SidebarFolderSortMenu(settings: settings)
            }
            SidebarButton(icon: "plus", help: MacAMPStrings.helpAddFolder) {
                Task { await environment.libraryAccess.requestAccess() }
            }
            .accessibilityIdentifier("sidebar.folders.add")
        }
        .padding(.trailing, SidebarMetrics.headerInset)
        .headerWithButtons(rowEnd: rowEnd)
        .accessibilityElement(children: .contain)
    }

    private func row(_ section: LibrarySection, count: Int? = nil) -> some View {
        let destination = SidebarDestination.fixed(section)
        return SidebarRow(
            icon: .symbol(section.systemImage),
            title: Text(section.label),
            count: count,
            isSelected: nav.isShowing(destination),
            dropTarget: destination.dropTarget
        )
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named(Self.listSpace)).minX } action: { listEdge = $0 }
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named(Self.listSpace)).maxX } action: { rowEnd = $0 }
        .bareSidebarRow()
        .tag(destination)
        .accessibilityIdentifier("sidebar.row.\(section.rawValue)")
    }

    private func playlistRow(_ playlist: PlaylistRecord) -> some View {
        let destination = playlist.id.map { SidebarDestination.playlist(id: $0) } ?? .fixed(.playlists)
        return SidebarRow(
            icon: .tape(.label(forPlaylist: playlist.id)),
            title: Text(verbatim: playlist.name),
            isSelected: nav.isShowing(destination),
            dropTarget: .playlist(playlist)
        )
        .bareSidebarRow()
        .tag(destination)
        .contextMenu {
            Button(MacAMPStrings.sidebarRenamePlaylist) {
                renameText = playlist.name
                renameTarget = playlist
            }
            PlaylistOrganizeMenu(playlist: playlist)
            Divider()
            Button(MacAMPStrings.sidebarDeletePlaylist, role: .destructive) {
                deleteTarget = playlist
            }
        }
    }
}

// MARK: - Library row classification

extension LibrarySection {
    /// Exhaustive, no `default:` — a new ``LibrarySection`` case must be classified
    /// here (shown in the Library row list, or claimed by one of the dedicated
    /// sections below it) before the shell compiles.
    var appearsInLibraryRowList: Bool {
        switch self {
        case .allTracks, .albums, .artists, .favourites, .lyrics, .stats, .queue:
            true
        case .playlists, .karaoke, .karaokeQueue, .assistant, .downloads:
            // Rendered by their own dedicated sidebar sections or the sidebar's foot.
            false
        }
    }

    /// Display order is explicit (not `allCases`) so an enum declaration change can
    /// never silently reorder the sidebar; the filter keeps membership owned solely
    /// by ``appearsInLibraryRowList``.
    static var libraryRowList: [LibrarySection] {
        [.allTracks, .albums, .artists, .favourites, .lyrics, .stats, .queue]
            .filter(\.appearsInLibraryRowList)
    }
}

struct KaraokeReadyBadgeLoadKey: Equatable {
    let readyVersion: Int
    let libraryRevision: Int
    let profileId: Int64
}

#Preview {
    SidebarView(
        folders: [
            FolderSidebarNode(rootId: 1, path: "/Music/Library", name: "Library", isMissing: false),
            FolderSidebarNode(rootId: 2, path: "/Volumes/Archive", name: "Archive", isMissing: true),
        ]
    )
    .environment(AppEnvironment.preview())
    .environment(AppSettings.preview)
    .environment(NavigationModel())
    .designTokens(.standard)
    .frame(width: 220, height: 420)
}
