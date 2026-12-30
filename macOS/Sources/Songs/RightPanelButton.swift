import SwiftUI

extension EnvironmentValues {
    /// How much room the main window has; see ``WindowPanes``.
    @Entry var windowTier: WindowPanes.Tier = .wide
}

/// Shows or hides the panel on the right. The last button of every screen's header.
struct RightPanelButton: View {
    @Environment(NavigationModel.self) private var nav
    @Environment(\.windowTier) private var tier

    var body: some View {
        HeaderButton(icon: "sidebar.trailing", title: MacAMPStrings.helpRightPanel, isIconOnly: true) {
            nav.toggleRightPanel(tier)
        }
        .accessibilityIdentifier("rightPanel.toggle")
    }
}
