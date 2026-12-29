import Testing

/// The wallpaper (`MacAMPBackdrop`) only reaches the screen when the scroll view
/// stops painting its own opaque background. That is a modifier pair with no runtime
/// value to assert, so it is pinned against the shipped source.
@Suite("SearchResultsBackdropTests")
struct SearchResultsBackdropTests {
    @Test("song lists hide their own scroll background and leave the wallpaper alone")
    func listLetsTheBackdropThrough() throws {
        let text = try Source.text("macOS/Sources/Songs/SongListPane.swift")

        #expect(text.contains(".scrollContentBackground(.hidden)"))
        // The shade belongs behind the words of a row, never behind the whole list.
        #expect(!text.contains("tokens.colors.canvas"))
    }
}
