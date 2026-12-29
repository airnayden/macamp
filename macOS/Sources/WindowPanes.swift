// WindowPanes — which panes the main window shows at which width.
//
// The song list is what the window is for, so the panes beside it give way first: below
// `panelFloatsBelow` the side panel no longer takes room of its own and opens over the
// list, below `railBelow` the sidebar shrinks to a strip of icons and opens over the
// list too. Nothing goes away at any width.
//
// Plain numbers with no view in sight, so the rules can be tested directly.
import CoreGraphics

struct WindowPanes: Equatable {
    enum Tier: Equatable {
        case small, medium, wide

        init(width: CGFloat) {
            self = switch width {
            case ..<WindowPanes.railBelow: .small
            case ..<WindowPanes.panelFloatsBelow: .medium
            default: .wide
            }
        }
    }

    static let railBelow: CGFloat = 980
    static let panelFloatsBelow: CGFloat = 1180

    static let sidebarWidth: CGFloat = 224
    static let railWidth: CGFloat = 78
    static let panelWidth: CGFloat = 340

    let tier: Tier
    /// The listener's choices, which only hold where there is room for them.
    let sidebarOpen: Bool
    let panelOpen: Bool
    /// Opened for a moment, over the list.
    let sidebarFloats: Bool
    let panelFloats: Bool

    /// The full sidebar, as opposed to the strip of icons.
    var showsFullSidebar: Bool {
        tier == .small ? sidebarFloats : sidebarOpen
    }

    var showsPanel: Bool {
        tier == .wide ? panelOpen : panelFloats
    }

    var isSidebarOverContent: Bool {
        tier == .small && sidebarFloats
    }

    var isPanelOverContent: Bool {
        tier != .wide && panelFloats
    }

    /// What the sidebar takes away from the content.
    var leading: CGFloat {
        showsFullSidebar && !isSidebarOverContent ? Self.sidebarWidth : Self.railWidth
    }

    var trailing: CGFloat {
        showsPanel && !isPanelOverContent ? Self.panelWidth : 0
    }
}
