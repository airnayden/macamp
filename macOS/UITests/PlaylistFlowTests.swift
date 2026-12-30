import XCTest

/// A playlist's page: the cassette it is laid out on, its name, and its songs.
final class PlaylistFlowTests: XCTestCase {
    /// `TapeUITestFixture.playlistName`; the six seeded songs are in it by title, two
    /// minutes each.
    private static let name = "Night Shift"
    private static let songs = 6

    private var app: XCUIApplication!
    private var seedPath: String!
    private var runID: String!

    override func setUpWithError() throws {
        continueAfterFailure = false
        let identifier = UUID().uuidString
        runID = identifier
        seedPath = (NSTemporaryDirectory() as NSString).appendingPathComponent("macamp-playlist-uitest-\(identifier)")
        app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(en)"]
        app.launchEnvironment["UITEST_SEED_PATH"] = seedPath
        app.launchEnvironment["UITEST_RUN_ID"] = identifier
        app.launchEnvironment["UITEST_SEED_FOLDER_TREE"] = "1"
        app.launchEnvironment["UITEST_SEED_TAPE"] = "1"
        app.launch()
        openPlaylist()
    }

    override func tearDownWithError() throws {
        app?.terminate()
        app = nil
        if let seedPath { try? FileManager.default.removeItem(atPath: seedPath) }
        if let runID { UserDefaults().removePersistentDomain(forName: "com.example.macamp.uitest.\(runID)") }
    }

    /// Twelve minutes of music are half a side of the shortest cassette, so nothing is left
    /// for its back. The back is there all the same, and says how much still fits on it.
    func testTheCassetteDecidesWhereTheTapeTurns() {
        XCTAssertTrue(title("Attic Take").waitForExistence(timeout: 10))
        XCTAssertFalse(element("playlist.side.front").exists, "a tape as long as the playlist has one side")
        XCTAssertFalse(element("playlist.side.back").exists)
        capture("The whole playlist")

        choose(cassette: "46")
        XCTAssertTrue(emptyBack.waitForExistence(timeout: 10))
        XCTAssertTrue(element("playlist.side.front").exists)
        XCTAssertEqual(rows.count, Self.songs)
        capture("On a cassette of 46 minutes")

        // The choice belongs to the playlist, so it is still there after a look elsewhere.
        element("sidebar.row.queue").click()
        XCTAssertTrue(element("playlist.page").waitForNonExistence(timeout: 10))
        openPlaylist()
        XCTAssertTrue(emptyBack.waitForExistence(timeout: 10))
    }

    func testASongCanBeDraggedToAnotherPlace() {
        XCTAssertTrue(title("Attic Take").waitForExistence(timeout: 10))
        XCTAssertLessThan(title("Attic Take").frame.minY, title("Loose Single").frame.minY)

        let lowerHalf = title("Loose Single").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 1))
            .withOffset(CGVector(dx: 0, dy: 14))
        title("Attic Take").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.4, thenDragTo: lowerHalf, withVelocity: .slow, thenHoldForDuration: 0.4)
        let hasMoved = expectation(for: NSPredicate { _, _ in
            self.title("Attic Take").frame.minY > self.title("Loose Single").frame.minY
        }, evaluatedWith: nil)
        wait(for: [hasMoved], timeout: 10)
        capture("A song in another place")

        element("sidebar.row.queue").click()
        XCTAssertTrue(element("playlist.page").waitForNonExistence(timeout: 10))
        openPlaylist()
        XCTAssertTrue(title("Attic Take").waitForExistence(timeout: 10))
        XCTAssertGreaterThan(title("Attic Take").frame.minY, title("Loose Single").frame.minY, "it was not saved")
    }

    func testAClickOnTheNameRenamesThePlaylist() {
        element("playlist.name").click()
        let field = app.textFields["playlist.name"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        app.typeKey("a", modifierFlags: .command)
        app.typeText("Late Train Home\r")

        XCTAssertTrue(field.waitForNonExistence(timeout: 5))
        XCTAssertTrue(named("Late Train Home", "playlist.name").waitForExistence(timeout: 5))
        XCTAssertTrue(app.outlines.staticTexts["Late Train Home"].waitForExistence(timeout: 5), "in the sidebar too")

        element("playlist.name").click()
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        app.typeText("Never Mind")
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(named("Late Train Home", "playlist.name").waitForExistence(timeout: 5), "Esc keeps the name")
    }

    func testSongsPlayAndCanBeTakenOut() {
        element("playlist.play").click()
        XCTAssertTrue(
            named("Attic Take", "player.identity").waitForExistence(timeout: 10),
            "the first song should play"
        )

        XCTAssertEqual(rows.count, Self.songs)
        app.buttons.matching(identifier: "playlist.remove").element(boundBy: 1).click()
        let lessOne = expectation(for: NSPredicate { _, _ in self.rows.count == Self.songs - 1 }, evaluatedWith: nil)
        wait(for: [lessOne], timeout: 10)
        XCTAssertFalse(element("playlist.songs").staticTexts["Aurora Anthem"].exists)
        capture("One song less")
    }

    // MARK: - Helpers

    private func openPlaylist() {
        let screen = element("sidebar.row.playlists")
        XCTAssertTrue(screen.waitForExistence(timeout: 30))
        screen.click()
        let tile = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'playlists.tile.' AND label CONTAINS %@", Self.name))
            .firstMatch
        XCTAssertTrue(tile.waitForExistence(timeout: 10))
        tile.click()
        XCTAssertTrue(named(Self.name, "playlist.name").waitForExistence(timeout: 10))
    }

    /// A narrow window has a menu in place of the row of lengths.
    private func choose(cassette minutes: String) {
        let length = element("playlist.cassette.\(minutes)")
        if length.exists {
            length.click()
        } else {
            element("playlist.cassette.menu").click()
            app.menuItems["\(minutes) min"].firstMatch.click()
        }
    }

    private var emptyBack: XCUIElement {
        app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier == 'playlist.side.back' AND label BEGINSWITH 'Side B, 0:00 used'")
        ).firstMatch
    }

    private func title(_ song: String) -> XCUIElement {
        element("playlist.songs").staticTexts[song].firstMatch
    }

    private var rows: XCUIElementQuery {
        app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'playlist.song.'"))
    }

    private func named(_ text: String, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier == %@ AND (value == %@ OR label == %@)", identifier, text, text)
        ).firstMatch
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
