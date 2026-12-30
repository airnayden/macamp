// SidebarRow — the face of one line in the sidebar.
//
// The list underneath is the system's, with its keyboard, its chevrons and VoiceOver;
// only the look is ours. A row may also take songs that are dragged onto it.
import DesignSystem
import SwiftUI

enum SidebarIcon {
    case symbol(String)
    case tape(TapeLabel)
}

struct SidebarRow: View {
    let icon: SidebarIcon
    let title: Text
    var count: Int?
    /// A word of warning at the end of the row.
    var note: LocalizedStringResource?
    let isSelected: Bool
    /// Where songs let go on this row end up; `nil` for a row that takes none.
    var dropTarget: SongDropTarget?
    var place = Place.list

    /// Where the row stands, which decides how far it reaches to the sides.
    enum Place {
        case list
        /// It can open, so the room in front of it belongs to its chevron.
        case tree
        /// Outside the system's list, which is what keeps room at the sides.
        case foot
    }

    @Environment(AppEnvironment.self) private var environment
    @State private var isHovered = false
    @State private var isTargeted = false

    var body: some View {
        if let dropTarget {
            litFace.dropDestination(for: SongDrag.self) { songs, _ in
                environment.receive(songs, on: dropTarget)
            } isTargeted: { isTargeted = $0 }
        } else {
            litFace
        }
    }

    private var litFace: some View {
        SidebarRowFace(
            icon: icon, title: title, count: count, note: note,
            isSelected: isSelected, isHovered: isHovered, isTargeted: isTargeted
        )
        .litDial(isSelected)
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
        .sidebarOutset(place)
    }
}

private struct SidebarRowFace: View {
    let icon: SidebarIcon
    let title: Text
    let count: Int?
    let note: LocalizedStringResource?
    let isSelected: Bool
    let isHovered: Bool
    let isTargeted: Bool

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 9) {
            SidebarGlyph(icon: icon, isSelected: isSelected)
                .frame(width: 24)
            title
                .font(.system(size: 13.5, weight: isSelected ? .semibold : .medium))
                .foregroundStyle((isSelected ? tokens.hifi.text : tokens.hifi.label).resolve(scheme))
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 4)
            if let note {
                Text(note)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(tokens.colors.warning.resolve(scheme))
            }
            if let count, count > 0 {
                Text(count, format: .number)
                    .font(.system(size: 12, weight: .medium).monospacedDigit())
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
            }
        }
        .padding(.horizontal, 6)
        .frame(height: 32)
        .background { SidebarHighlight(isSelected: isSelected, isHovered: isHovered, isTargeted: isTargeted) }
    }
}

struct SidebarGlyph: View {
    let icon: SidebarIcon
    let isSelected: Bool

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        switch icon {
        case let .symbol(name):
            Image(systemName: name)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle((isSelected ? tokens.hifi.gold : tokens.hifi.label).resolve(scheme))
                .accessibilityHidden(true)
        case let .tape(label):
            TapeIcon(label: label)
        }
    }
}

struct SidebarHighlight: View {
    let isSelected: Bool
    let isHovered: Bool
    var isTargeted = false

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isOnLitDial) private var isOnLitDial

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
        let veil = isOnLitDial ? 0 : isSelected ? 0.12 : isHovered ? 0.06 : 0
        shape
            .fill(tokens.hifi.veil.resolve(scheme).opacity(veil))
            .overlay {
                if isTargeted {
                    shape.fill(tokens.hifi.pick.resolve(scheme).opacity(0.2))
                    shape.strokeBorder(tokens.hifi.gold.resolve(scheme), lineWidth: 1.5)
                }
            }
    }
}

/// A small round-the-edge button in the sidebar: the pane toggle, the plus signs.
struct SidebarButton: View {
    let icon: String
    let help: LocalizedStringResource
    let action: () -> Void

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle((isHovered ? tokens.hifi.text : tokens.hifi.textSoft).resolve(scheme))
                .frame(width: 26, height: 24)
                .background(
                    tokens.hifi.veil.resolve(scheme).opacity(isHovered ? 0.1 : 0),
                    in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
        .onHover { isHovered = $0 }
        .help(Text(help))
        .accessibilityLabel(Text(help))
    }
}

/// Widens a line of the sidebar's list to the edges of the search field above it.
private struct SidebarOutset: ViewModifier {
    let place: SidebarRow.Place

    @Environment(\.sidebarListEdge) private var listEdge

    func body(content: Content) -> some View {
        content
            .padding(.leading, takesRoomBack ? SidebarMetrics.rowEdge - listEdge : 0)
            .padding(.trailing, place == .foot ? 0 : -SidebarMetrics.trailingGutter)
    }

    /// A folder leaves the room to the chevrons, as long as the list keeps any for them.
    private var takesRoomBack: Bool {
        switch place {
        case .list: true
        case .tree: listEdge < SidebarMetrics.edgeWithChevrons
        case .foot: false
        }
    }
}

extension View {
    func sidebarOutset(_ place: SidebarRow.Place = .list) -> some View {
        modifier(SidebarOutset(place: place))
    }

    /// Strips the system's list look off a sidebar row, which draws its own.
    func bareSidebarRow() -> some View {
        listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
    }
}
