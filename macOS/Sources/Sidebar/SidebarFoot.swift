import DesignSystem
import SwiftUI
import ViewModels

/// Downloads and Settings, which stay in reach however far the list above is scrolled.
struct SidebarFoot: View {
    let isRail: Bool

    @Environment(AppEnvironment.self) private var environment
    @Environment(NavigationModel.self) private var nav

    var body: some View {
        VStack(spacing: 2) {
            Button { nav.sidebar = .fixed(.downloads) } label: {
                face(
                    icon: LibrarySection.downloads.systemImage,
                    title: LibrarySection.downloads.label,
                    count: environment.downloadsModel.map(\.count),
                    isSelected: nav.isShowing(.fixed(.downloads))
                )
            }
            .accessibilityIdentifier(isRail ? "sidebar.rail.downloads" : "sidebar.row.downloads")
            Button { nav.openSettings() } label: {
                face(icon: "gearshape", title: SidebarStrings.settings, count: nil, isSelected: nav.isInSettings)
            }
            .accessibilityIdentifier(isRail ? "sidebar.rail.settings" : "sidebar.settings")
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
    }

    @ViewBuilder
    private func face(icon: String, title: LocalizedStringResource, count: Int?, isSelected: Bool) -> some View {
        if isRail {
            RailFace(icon: .symbol(icon), isSelected: isSelected, hasCount: (count ?? 0) > 0)
                .help(Text(title))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(title))
        } else {
            SidebarRow(icon: .symbol(icon), title: Text(title), count: count, isSelected: isSelected, place: .foot)
        }
    }
}
