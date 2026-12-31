import XCTest

/// The full player: opening and closing it, its three faces, a playlist as a tape in the
/// deck, the way to an artist or an album, and the controls of Night drive that go away
/// by themselves.
final class NowPlayingFlowTests: XCTestCase {
    /// `TapeUITestFixture.playlistName`; the six seeded songs are in it by title.
    private static let tape = "Night Shift"
    private static let first = "Attic Take"
    /// Three of the songs, of two minutes each, fit on a side of six and a half minutes.
    private static let minutes = "13"
    private static let firstOfSideB = "Nested Encore"

    private var app: XCUIApplication!
    private var seedPath: String!
    private var runID: String!

    override func setUpWithError() throws {
        continueAfterFailure = false
        let identifier = UUID().uuidString
        runID = identifier
        seedPath = (NSTemporaryDirectory() as NSString).appendingPathComponent("macamp-player-uitest-\(identifier)")
        app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(en)"]
        app.launchEnvironment["UITEST_SEED_PATH"] = seedPath
        app.launchEnvironment["UITEST_RUN_ID"] = identifier
        app.launchEnvironment["UITEST_KARAOKE_FAKE"] = "1"
        app.launchEnvironment["UITEST_KARAOKE_ENABLED"] = "1"
    }

    override func tearDownWithError() throws {
        app?.terminate()
        app = nil
        if let seedPath { try? FileManager.default.removeItem(atPath: seedPath) }
        if let runID { UserDefaults().removePersistentDomain(forName: "com.example.macamp.uitest.\(runID)") }
    }

    func testAPlaylistPlaysAsATapeWithTwoSides() {
        app.launchEnvironment["UITEST_TAPE_MINUTES"] = Self.minutes
        launchWithTape()
        openPlayer()
        element("nowPlaying.tab.tapes").click()
        // By name: the assistant's mixes, still empty here, may stand on the shelf before it.
        let tape = app.buttons.matching(
            NSPredicate(format: "identifier == %@ AND label BEGINSWITH %@", "nowPlaying.tape", Self.tape)
        ).firstMatch
        XCTAssertTrue(tape.waitForExistence(timeout: 10), "the playlist should stand on the shelf")
        tape.click()

        XCTAssertTrue(deckSays("Cassette: \(Self.tape)"))
        XCTAssertTrue(titleSays(Self.first))
        capture("A playlist in the deck")

        element("nowPlaying.turnOver").click()
        XCTAssertTrue(titleSays(Self.firstOfSideB), "turning over plays the other side from its start")

        element("nowPlaying.turnOver").click()
        XCTAssertTrue(titleSays(Self.first))

        element("nowPlaying.tab.upNext").click()
        XCTAssertTrue(element("nowPlaying.upNext").staticTexts["Aurora Anthem"].waitForExistence(timeout: 5))
    }

    func testTheThreeFacesAndTheWaysOut() {
        launchWithTape()
        app.staticTexts[Self.first].firstMatch.doubleClick()
        openPlayer()
        XCTAssertTrue(deckSays("Cassette: \(Self.first)"))

        element("nowPlaying.flipCover").click()
        XCTAssertTrue(element("nowPlaying.cover").waitForExistence(timeout: 5))

        element("nowPlaying.mode.karaoke").click()
        XCTAssertTrue(element("nowPlaying.karaoke.make").waitForExistence(timeout: 5))
        capture("The karaoke stage")

        element("nowPlaying.close").click()
        XCTAssertTrue(element("nowPlaying.screen").waitForNonExistence(timeout: 5))

        openPlayer()
        XCTAssertTrue(element("nowPlaying.karaoke").waitForExistence(timeout: 5), "it opens as it was left")
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(element("nowPlaying.screen").waitForNonExistence(timeout: 5), "Esc closes it too")
    }

    /// Every seeded album holds one song of the same name, by an artist of its own.
    @MainActor
    func testTheArtistAndTheAlbumOpenTheirPages() {
        launch(seeds: ["UITEST_SEED_ALBUM_GRID"], showing: "Album 001")
        app.staticTexts["Album 001"].firstMatch.doubleClick()
        openPlayer()
        element("nowPlaying.artist").click()
        XCTAssertTrue(element("nowPlaying.screen").waitForNonExistence(timeout: 5), "the player makes way")
        XCTAssertTrue(says("Artist 001", "artist.name"))
        capture("The artist's page")

        // An album is picked on the page when the next artist is asked for.
        album("Album 001").click()
        XCTAssertTrue(says("Album 001", "album.title"), "its songs show beside the page")
        app.uncoverThePage()
        XCTAssertTrue(element("artist.name").waitForExistence(timeout: 5), "which stays")
        app.buttons["Next track"].firstMatch.click()
        openPlayer()
        XCTAssertTrue(titleSays("Album 002"))
        element("nowPlaying.artist").click()
        XCTAssertTrue(says("Artist 002", "artist.name"))
        XCTAssertTrue(
            album("Album 002").waitForExistence(timeout: 5),
            "with that artist's albums, not the last one's"
        )
        capture("The next artist's page")

        openPlayer()
        element("nowPlaying.album").click()
        XCTAssertTrue(element("nowPlaying.screen").waitForNonExistence(timeout: 5))
        XCTAssertTrue(says("Album 002", "album.title"))
        capture("The album among all albums")
        app.uncoverThePage()
        XCTAssertTrue(element("albums.view").waitForExistence(timeout: 5))
    }

    func testNightDrivePutsItsControlsAwayAndBringsThemBack() {
        launchWithTape()
        app.staticTexts[Self.first].firstMatch.doubleClick()
        openPlayer()
        element("nowPlaying.mode.drive").click()
        let menu = element("nowPlaying.timeOfNight")
        XCTAssertTrue(menu.waitForExistence(timeout: 5))
        capture("Night drive with its controls")

        let window = app.windows.firstMatch
        window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)).hover()
        XCTAssertTrue(waitUntil(menu, isHittable: false), "nobody moves the pointer, so the controls go")
        capture("Night drive alone")

        window.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.5)).hover()
        XCTAssertTrue(waitUntil(menu, isHittable: true), "the pointer moved, so they are back")

        menu.click()
        app.menuItems["Sunset"].firstMatch.click()
        XCTAssertTrue(waitUntil(menu, isHittable: true))
        capture("Night drive at sunset")
    }

    // MARK: - Helpers

    private func launchWithTape() {
        launch(seeds: ["UITEST_SEED_FOLDER_TREE", "UITEST_SEED_TAPE"], showing: Self.first)
    }

    private func launch(seeds: [String], showing song: String) {
        for seed in seeds {
            app.launchEnvironment[seed] = "1"
        }
        app.launch()
        XCTAssertTrue(app.staticTexts[song].firstMatch.waitForExistence(timeout: 30))
    }

    private func openPlayer() {
        element("player.cover").click()
        XCTAssertTrue(element("nowPlaying.screen").waitForExistence(timeout: 10), "the full player should open")
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    /// An album on the artist's page. The player bar's button says the same: the song that
    /// plays has its album's name.
    private func album(_ name: String) -> XCUIElement {
        app.buttons.matching(
            NSPredicate(format: "label CONTAINS %@ AND NOT identifier BEGINSWITH %@", name, "player.")
        ).firstMatch
    }

    private func deckSays(_ text: String) -> Bool {
        says(text, "nowPlaying.cassette")
    }

    private func titleSays(_ text: String) -> Bool {
        says(text, "nowPlaying.title")
    }

    private func says(_ text: String, _ identifier: String) -> Bool {
        app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier == %@ AND (value == %@ OR label == %@)", identifier, text, text)
        ).firstMatch.waitForExistence(timeout: 10)
    }

    private func waitUntil(_ element: XCUIElement, isHittable: Bool) -> Bool {
        let state = expectation(for: NSPredicate { _, _ in
            (element.exists && element.isHittable) == isHittable
        }, evaluatedWith: nil)
        return XCTWaiter().wait(for: [state], timeout: 12) == .completed
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
