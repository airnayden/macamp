// WelcomeScreen — the first thing anyone sees of MacAMP: the whole picture, and one question.
//
// Only while there is no music at all. It goes as soon as there is some, and as soon as
// something else is chosen: the button beside the window's own three brings the sidebar, and
// Settings, Sound and the search open from here as from everywhere else.
import DesignSystem
import GRDB
import Persistence
import SwiftUI
import ViewModels

struct WelcomeScreen: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(NavigationModel.self) private var nav
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    /// Between the window's edge and the case, and the least there is.
    private static let edge: CGFloat = 56

    var body: some View {
        question
            .padding(28)
            .frame(width: 392)
            .metalCase()
            .padding(.leading, Self.edge)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .overlay(alignment: .topLeading) {
                SidebarButton(icon: "sidebar.leading", help: MacAMPStrings.helpToggleSidebar, action: nav.endWelcome)
                    .padding(.leading, 84)
                    .frame(height: SidebarMetrics.titleBarHeight)
                    .accessibilityIdentifier("welcome.sidebar")
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("welcome")
    }

    private var question: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(WelcomeStrings.title)
                .font(.system(size: 25, weight: .semibold))
                .tracking(-0.3)
                .foregroundStyle(tokens.hifi.text.resolve(scheme))
                .accessibilityAddTraits(.isHeader)
            Text(WelcomeStrings.message)
                .font(.system(size: 14, weight: .medium))
                .lineSpacing(4)
                .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                .padding(.top, 10)
            VStack(spacing: 8) {
                key(WelcomeStrings.chooseFolder, icon: "folder", weight: .bold) {
                    Task { await environment.libraryAccess.requestAccess() }
                }
                .buttonStyle(HiFiControlStyle(tone: .primary, fillsWidth: true, height: 40))
                .keyboardShortcut(.defaultAction)
                .accessibilityIdentifier("welcome.chooseFolder")
                key(WelcomeStrings.download, icon: "arrow.down.to.line", weight: .semibold) {
                    nav.sidebar = .fixed(.downloads)
                    nav.asksForDownloadLink = true
                }
                .buttonStyle(HiFiKeyStyle(height: 40))
                .accessibilityIdentifier("welcome.download")
            }
            .padding(.top, 20)
            Text(WelcomeStrings.promise)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                .padding(.top, 17)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func key(
        _ title: LocalizedStringResource,
        icon: String,
        weight: Font.Weight,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                Text(title).lineLimit(1)
            }
            .font(.system(size: 14, weight: weight))
            .frame(maxWidth: .infinity)
        }
        .pointingHandCursor()
    }
}

// MARK: - When it shows

extension NavigationModel {
    /// Settings and the like stand in front of it, and lead back to it.
    var showsWelcome: Bool {
        isWelcoming && detour == nil && !showsFoundSongs
    }

    func endWelcome() {
        guard isWelcoming else { return }
        withAnimation(.easeOut(duration: 0.3)) { isWelcoming = false }
    }
}

extension AppEnvironment {
    /// Neither a folder to look in nor a single song.
    var hasNoMusic: Bool {
        guard libraryAccess.roots.isEmpty else { return false }
        return (try? database.writer.read { try TrackRecord.all().isEmpty($0) }) ?? false
    }
}

#Preview {
    WelcomeScreen()
        .background { MacAMPBackdrop(strength: .open) }
        .frame(width: 1100, height: 620)
        .environment(AppEnvironment.preview())
        .environment(AppSettings.preview)
        .environment(NavigationModel())
        .designTokens(.standard)
}
