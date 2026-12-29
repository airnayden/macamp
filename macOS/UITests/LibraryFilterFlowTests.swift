import XCTest

/// The in-view "Filter songs" field, driven the way a listener drives it: one
/// keystroke at a time.
///
/// The field used to live inside the list's non-empty branch, so the first
/// keystroke — which empties the list until the debounced query lands — tore the
/// field down mid-word. The rest of the word went to the window, which beeped at
/// it. Pasting survived because the whole term arrived in that one event. The
/// same branch took the field away for a term nothing matched, leaving no way to
/// clear it.
final class LibraryFilterFlowTests: XCTestCase {
    private static let matchingTitle = "Zephyr Waltz"
    private static let otherTitle = "Aurora Anthem"
    private static let unmatchedTerm = "qqqq"

    private var app: XCUIApplication!
    private var seedPath: String!
    private var runID: String!

    override func setUpWithError() throws {
        continueAfterFailure = false
        let identifier = UUID().uuidString
        runID = identifier
        seedPath = (NSTemporaryDirectory() as NSString).appendingPathComponent("macamp-filter-uitest-\(identifier)")
        app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(en)"]
        app.launchEnvironment["UITEST_SEED_PATH"] = seedPath
        app.launchEnvironment["UITEST_RUN_ID"] = identifier
        // Read by the album and artist tests; the others never look past the first rows.
        app.launchEnvironment["UITEST_SEED_ALBUM_GRID"] = name.contains("Import")
            ? "import" : name.contains("Grid") ? "1" : "0"
        app.launchEnvironment["UITEST_SEED_FOLDER_TREE"] = name.contains("Reorder") ? "1" : "0"
        app.launch()
    }

    override func tearDownWithError() throws {
        app?.terminate()
        app = nil
        if let seedPath { try? FileManager.default.removeItem(atPath: seedPath) }
        if let runID { UserDefaults().removePersistentDomain(forName: "com.example.macamp.uitest.\(runID)") }
    }

    func testTypingAWordKeepsTheFieldAndFiltersTheList() {
        let field = focusFilterField()

        app.typeText("zephyr")

        XCTAssertEqual(field.value as? String, "zephyr")
        XCTAssertTrue(row(Self.otherTitle).waitForNonExistence(timeout: 10))
        XCTAssertTrue(row(Self.matchingTitle).exists)
    }

    func testAnUnmatchedTermKeepsTheFieldAndClearsBackToTheList() {
        let field = focusFilterField()

        app.typeText(Self.unmatchedTerm)

        XCTAssertTrue(noMatches.waitForExistence(timeout: 10))
        XCTAssertEqual(field.value as? String, Self.unmatchedTerm)

        // Deleting back to empty must not cost the field its focus either: the
        // next word is typed straight in, with no second click.
        app.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: Self.unmatchedTerm.count))
        XCTAssertTrue(row(Self.otherTitle).waitForExistence(timeout: 10))
        app.typeText("aurora")
        XCTAssertEqual(field.value as? String, "aurora")
        XCTAssertTrue(row(Self.matchingTitle).waitForNonExistence(timeout: 10))
    }

    func testFavouritesKeepTheFieldWhenNothingMatches() {
        XCTAssertTrue(row(Self.matchingTitle).waitForExistence(timeout: 30))
        app.buttons["Add to Favourites"].firstMatch.click()
        element("sidebar.row.favourites").click()
        let field = focusFilterField("favourites.filter")

        app.typeText(Self.unmatchedTerm)

        XCTAssertTrue(noMatches.waitForExistence(timeout: 10))
        XCTAssertEqual(field.value as? String, Self.unmatchedTerm)
    }

    // MARK: - Albums and Artists

    func testAlbumsGridFilterReachesPastTheLoadedPage() {
        checkGridFilter(section: "albums", field: "Filter albums", lastTile: "Zulu Nights", firstTile: "Album 001")
    }

    func testArtistsGridFilterReachesPastTheLoadedPage() {
        checkGridFilter(section: "artists", field: "Filter artists", lastTile: "Zulu Quartet", firstTile: "Artist 001")
    }

    /// Types a term only an unloaded tile answers, then one nothing answers, then
    /// clears it — all without clicking the field a second time.
    private func checkGridFilter(section: String, field label: String, lastTile: String, firstTile: String) {
        let sidebarRow = element("sidebar.row.\(section)")
        XCTAssertTrue(sidebarRow.waitForExistence(timeout: 30))
        sidebarRow.click()
        XCTAssertTrue(tile(firstTile).waitForExistence(timeout: 15))
        let field = app.textFields[label]
        field.click()

        app.typeText("zulu")
        XCTAssertTrue(tile(lastTile).waitForExistence(timeout: 10))
        XCTAssertTrue(tile(firstTile).waitForNonExistence(timeout: 10))

        app.typeText("qq")
        XCTAssertTrue(noMatches.waitForExistence(timeout: 10))
        XCTAssertEqual(field.value as? String, "zuluqq")

        app.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: "zuluqq".count))
        XCTAssertTrue(tile(firstTile).waitForExistence(timeout: 10))
        app.typeText("001")
        XCTAssertEqual(field.value as? String, "001")
    }

    func testAlbumsGridSortReachesPastTheLoadedPage() {
        checkGridSort(section: "albums", last: "Zulu Nights", first: "Album 001") { turn in
            // The first choice in the menu is what to sort by, the second in which direction.
            for choice in turn == 0 ? ["Name", "Z to A"] : ["A to Z"] {
                element("library.sortAlbums").click()
                app.menuItems[choice].firstMatch.click()
            }
        }
    }

    func testArtistsGridSortReachesPastTheLoadedPage() {
        checkGridSort(section: "artists", last: "Zulu Quartet", first: "Artist 001") { _ in
            element("library.sortArtistsByName").click()
        }
    }

    /// Reversing the order must bring up the tile that sorts last, which was never
    /// loaded, and start at the top of the new order.
    private func checkGridSort(section: String, last: String, first: String, reverse: (Int) -> Void) {
        let sidebarRow = element("sidebar.row.\(section)")
        XCTAssertTrue(sidebarRow.waitForExistence(timeout: 30))
        sidebarRow.click()
        XCTAssertTrue(tile(first).waitForExistence(timeout: 15))
        XCTAssertFalse(tile(last).exists)

        reverse(0)
        XCTAssertTrue(tile(last).waitForExistence(timeout: 10))
        XCTAssertTrue(tile(last).isHittable, "the new order should start at the top")
        XCTAssertFalse(tile(first).exists)

        reverse(1)
        XCTAssertTrue(tile(first).waitForExistence(timeout: 10))
        XCTAssertFalse(tile(last).exists)
    }

    func testAlbumsGridFillsInDuringAnImport() throws {
        try checkGridImport(section: "albums", empty: "No albums yet", last: "Zulu Nights", first: "Album 001")
    }

    func testArtistsGridFillsInDuringAnImport() throws {
        try checkGridImport(section: "artists", empty: "No artists yet", last: "Zulu Quartet", first: "Artist 001")
    }

    /// A first folder added while the grid is open: what has been imported so far shows
    /// up while the rest is still coming, and the rest once it is in.
    private func checkGridImport(section: String, empty: String, last: String, first: String) throws {
        let sidebarRow = element("sidebar.row.\(section)")
        XCTAssertTrue(sidebarRow.waitForExistence(timeout: 30))
        sidebarRow.click()
        XCTAssertTrue(app.staticTexts[empty].waitForExistence(timeout: 15))

        app.typeKey(",", modifierFlags: .command)
        app.selectSettingsSection("library")
        // The empty page behind the Settings window has such a button too.
        app.windows.containing(.any, identifier: "preferences.sidebar").firstMatch
            .buttons["Add Folder…"].firstMatch.click()

        XCTAssertTrue(tile(last).waitForExistence(timeout: 10), "an import in progress should already show")
        XCTAssertTrue(element("sidebar.importProgress").exists)
        XCTAssertFalse(tile(first).exists)

        try Data().write(to: URL(fileURLWithPath: seedPath).appendingPathComponent("finish-import"))
        XCTAssertTrue(tile(first).waitForExistence(timeout: 10), "the finished import should show")
    }

    // MARK: - Favourites order

    /// "l" leaves the 2nd and 6th favourite on screen. A drag between those two reports
    /// rows 1 and 2, which in the whole list are other tracks — so it must do nothing.
    /// The same gesture on the unfiltered list then proves the drag itself works.
    func testFavouritesReorderOnlyWhileUnfiltered() {
        let titles = [
            Self.otherTitle, Self.matchingTitle, "Root Overture", "Nested Encore", "Attic Take", "Loose Single",
        ]
        XCTAssertTrue(row("Loose Single").waitForExistence(timeout: 30))
        for _ in titles {
            app.buttons["Add to Favourites"].firstMatch.click()
        }
        element("sidebar.row.favourites").click()
        XCTAssertTrue(app.buttons["Remove from Favourites"].firstMatch.waitForExistence(timeout: 10))
        XCTAssertEqual(topToBottom(titles), titles)

        _ = focusFilterField("favourites.filter")
        app.typeText("l")
        XCTAssertTrue(row(Self.otherTitle).waitForNonExistence(timeout: 10))
        drag(Self.matchingTitle, below: "Loose Single")
        _ = focusFilterField("favourites.filter")
        app.typeText(XCUIKeyboardKey.delete.rawValue)
        XCTAssertTrue(row(Self.otherTitle).waitForExistence(timeout: 10))
        XCTAssertEqual(topToBottom(titles), titles, "a filtered drag changed the saved order")

        drag(Self.otherTitle, below: Self.matchingTitle)
        XCTAssertEqual(topToBottom(titles).prefix(2), [Self.matchingTitle, Self.otherTitle])
    }

    private func drag(_ title: String, below target: String) {
        let destination = row(target).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 1))
            .withOffset(CGVector(dx: 0, dy: 14))
        row(title).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.5, thenDragTo: destination, withVelocity: .slow, thenHoldForDuration: 0.4)
    }

    private func topToBottom(_ titles: [String]) -> [String] {
        titles.sorted { row($0).frame.minY < row($1).frame.minY }
    }

    // MARK: - Elements

    private var noMatches: XCUIElement {
        element("library.filter.noMatches")
    }

    private func tile(_ title: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", title)).firstMatch
    }

    private func focusFilterField(_ identifier: String = "library.filterTracks") -> XCUIElement {
        let field = app.textFields[identifier]
        XCTAssertTrue(field.waitForExistence(timeout: 30))
        field.click()
        return field
    }

    private func row(_ title: String) -> XCUIElement {
        app.staticTexts[title].firstMatch
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }
}
