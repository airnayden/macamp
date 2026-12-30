// Detour — Settings and Sound: screens that are opened for a moment, from anywhere, and
// closed again.
//
// They stand where the chosen screen was and change nothing about what was chosen, so
// closing one leads back to exactly that, or to the full player if that is where it was
// opened from. Choosing something in the sidebar leaves it too.
import SwiftUI
import ViewModels

enum Detour: Equatable {
    case settings(SettingsSection)
    case sound
}

extension NavigationModel {
    func openSettings(_ section: SettingsSection? = nil) {
        if case .settings = detour, section == nil { return comeToFront() }
        open(.settings(section ?? .general))
    }

    /// Opens the page a setting is on, with that setting in view.
    func openSetting(_ setting: Setting) {
        soughtSetting = setting.id
        open(.settings(setting.section))
    }

    func openSound() {
        open(.sound)
    }

    /// The Sound key opens its screen and closes it again. Over the full player it always
    /// opens it, as the screen could not be seen behind it.
    func toggleSound() {
        if detour == .sound, !showNowPlayingOverlay { closeDetour() } else { open(.sound) }
    }

    private func open(_ detour: Detour) {
        if self.detour == nil || showNowPlayingOverlay { returnsToPlayer = showNowPlayingOverlay }
        // Not animated here: `PaneSplit` builds the screen first and then lets it in.
        self.detour = detour
        comeToFront()
    }

    /// Whatever lies over the window would hide it.
    private func comeToFront() {
        floatsSidebar = false
        guard isSearchOpen || showProfileOverlay || showNowPlayingOverlay else { return }
        withAnimation(.easeOut(duration: 0.2)) {
            isSearchOpen = false
            showProfileOverlay = false
            showNowPlayingOverlay = false
        }
    }

    func closeDetour() {
        guard detour != nil else { return }
        detour = nil
        if returnsToPlayer {
            withAnimation(.easeOut(duration: 0.2)) { showNowPlayingOverlay = true }
        }
        returnsToPlayer = false
    }

    /// Goes away without going back, because something else was chosen.
    func leaveDetour() {
        guard detour != nil else { return }
        detour = nil
        returnsToPlayer = false
    }

    /// Changes the screen behind an open Settings or Sound without closing it: the one that
    /// was there is gone (its folder removed, its feature switched off), nobody chose another.
    func fallBack(to destination: SidebarDestination) {
        guard destination != sidebar else { return }
        let (open, leadsToPlayer) = (detour, returnsToPlayer)
        sidebar = destination
        detour = open
        returnsToPlayer = leadsToPlayer
    }

    /// Whether the sidebar should mark this as where the listener is.
    func isShowing(_ destination: SidebarDestination) -> Bool {
        detour == nil && sidebar == destination
    }

    var isInSettings: Bool {
        if case .settings = detour { true } else { false }
    }
}

/// The button at the top right that leads back, by Esc too.
struct DetourCloseButton: View {
    @Environment(NavigationModel.self) private var nav

    var body: some View {
        HeaderButton(icon: "xmark", title: MacAMPStrings.playerClose, action: nav.closeDetour)
            // Something lying over the window goes first.
            .keyboardShortcut(nav.isSearchOpen || nav.showProfileOverlay ? nil : .cancelAction)
            .accessibilityIdentifier("detour.close")
    }
}
