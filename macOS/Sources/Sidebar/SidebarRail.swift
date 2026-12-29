// SidebarRail — the sidebar with only its icons, for narrow windows and for anyone who
// wants the room.
//
// Everything a listener goes to is still one click away; names are in the tooltips.
// Folders inside folders, renaming and the like need the full sidebar, which opens from
// the button at the top.
import DesignSystem
import Persistence
import SwiftUI
import ViewModels

struct SidebarRail: View {
    let onSearch: () -> Void
    let onToggle: () -> Void

    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings
    @Environment(NavigationModel.self) private var nav

    var body: some View {
        VStack(spacing: 4) {
            Color.clear.frame(height: SidebarMetrics.titleBarHeight)
            SidebarButton(icon: "sidebar.leading", help: MacAMPStrings.helpToggleSidebar, action: onToggle)
                .accessibilityIdentifier("sidebar.rail.toggle")
            SidebarButton(icon: "magnifyingglass", help: MacAMPStrings.searchPrompt, action: onSearch)
                .accessibilityIdentifier("sidebar.rail.search")
                .padding(.bottom, 4)
            ScrollView {
                VStack(spacing: 3) {
                    ForEach(sections, id: \.self) { section in
                        item(.fixed(section), icon: .symbol(section.systemImage), title: Text(section.label))
                    }
                    ForEach(environment.playlists.playlists, id: \.playlist.id) { entry in
                        if let id = entry.playlist.id {
                            item(
                                .playlist(id: id),
                                icon: .tape(.label(forPlaylist: id)),
                                title: Text(verbatim: entry.playlist.name),
                                dropTarget: .playlist(entry.playlist)
                            )
                        }
                    }
                    ForEach(environment.libraryFolders.sidebar.nodes) { node in
                        item(node.destination, icon: .symbol("folder"), title: Text(verbatim: node.name))
                    }
                }
            }
            .scrollIndicators(.never)
            SidebarFoot(isRail: true)
        }
        .padding(.bottom, 10)
        .frame(width: WindowPanes.railWidth)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("sidebar.rail")
    }

    private var sections: [LibrarySection] {
        var result = LibrarySection.libraryRowList
        if settings.karaokeEnabled, environment.karaokeRender != nil { result += [.karaoke, .karaokeQueue] }
        if settings.intelligenceEnabled { result.append(.assistant) }
        return result + [.playlists]
    }

    private func item(
        _ destination: SidebarDestination,
        icon: SidebarIcon,
        title: Text,
        dropTarget: SongDropTarget? = nil
    ) -> some View {
        RailItem(
            icon: icon,
            title: title,
            isSelected: nav.sidebar == destination,
            dropTarget: dropTarget ?? destination.dropTarget
        ) {
            nav.sidebar = destination
        }
    }
}

private struct RailItem: View {
    let icon: SidebarIcon
    let title: Text
    let isSelected: Bool
    let dropTarget: SongDropTarget?
    let action: () -> Void

    @Environment(AppEnvironment.self) private var environment
    @State private var isTargeted = false

    var body: some View {
        let button = Button(action: action) {
            RailFace(icon: icon, isSelected: isSelected, isTargeted: isTargeted)
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
        .help(title)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        if let dropTarget {
            button.dropDestination(for: SongDrag.self) { songs, _ in
                environment.receive(songs, on: dropTarget)
            } isTargeted: { isTargeted = $0 }
        } else {
            button
        }
    }
}

struct RailFace: View {
    let icon: SidebarIcon
    let isSelected: Bool
    var isTargeted = false
    /// A dot for a row whose number has no room here.
    var hasCount = false

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @State private var isHovered = false

    var body: some View {
        SidebarGlyph(icon: icon, isSelected: isSelected)
            .scaleEffect(1.12)
            .frame(width: 46, height: 30)
            .background { SidebarHighlight(isSelected: isSelected, isHovered: isHovered, isTargeted: isTargeted) }
            .overlay(alignment: .topTrailing) {
                if hasCount {
                    Circle().fill(tokens.hifi.gold.resolve(scheme)).frame(width: 6, height: 6).padding(5)
                }
            }
            .contentShape(Rectangle())
            .onHover { isHovered = $0 }
    }
}

extension SidebarDestination {
    /// Songs can be dropped on the favourites and the queue. Playlists carry their record
    /// and name themselves.
    var dropTarget: SongDropTarget? {
        switch self {
        case .fixed(.favourites): .favourites
        case .fixed(.queue): .queue
        case .fixed, .folder, .playlist: nil
        }
    }
}
