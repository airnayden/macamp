// SearchState — looking for something, from anywhere in the app.
//
// The search panel opens over whatever is on screen and goes away once something was picked.
// The songs it finds can also be kept as a list in place of the screen; that list is there
// until another screen is chosen.
import SwiftUI

extension NavigationModel {
    /// Things lying over the whole window would hide the panel, so they go first.
    func openSearch() {
        showEQOverlay = false
        showProfileOverlay = false
        floatsSidebar = false
        withAnimation(Self.searchFade) { isSearchOpen = true }
    }

    /// Puts the panel away. The words stay only while the list of what they found does.
    func closeSearch() {
        withAnimation(Self.searchFade) { isSearchOpen = false }
        if !hasSearchText || !showsFoundSongs { endSearch() }
    }

    private static let searchFade = Animation.easeOut(duration: 0.12)

    func listFoundSongs() {
        withAnimation(Self.searchFade) { isSearchOpen = false }
        showsFoundSongs = true
        closeNowPlaying()
    }

    /// Back to the screen that was there before anything was looked for.
    func endSearch() {
        isSearchOpen = false
        showsFoundSongs = false
        searchText = ""
    }

    var hasSearchText: Bool {
        !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
