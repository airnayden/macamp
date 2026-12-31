import XCTest

/// The song list worked with the pointer: picking several songs, sorting by a heading, and
/// dragging songs into the sidebar.
final class SongListFlowTests: XCTestCase {
    private static let first = "Attic Take"
    private static let second = "Aurora Anthem"
    private static let last = "Zephyr Waltz"

    private var app: XCUIApplication!
    private var seedPath: String!
    private var runID: String!

    override func setUpWithError() throws {
        continueAfterFailure = false
        let identifier = UUID().uuidString
        runID = identifier
        seedPath = (NSTemporaryDirectory() as NSString).appendingPathComponent("macamp-songs-uitest-\(identifier)")
        app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(en)"]
        app.launchEnvironment["UITEST_SEED_PATH"] = seedPath
        app.launchEnvironment["UITEST_RUN_ID"] = identifier
        // Six songs instead of two.
        app.launchEnvironment["UITEST_SEED_FOLDER_TREE"] = "1"
        app.launch()
        XCTAssertTrue(song(Self.first).waitForExistence(timeout: 30), "the seeded songs should be listed")
    }

    override func tearDownWithError() throws {
        app?.terminate()
        app = nil
        if let seedPath { try? FileManager.default.removeItem(atPath: seedPath) }
        if let runID { UserDefaults().removePersistentDomain(forName: "com.example.macamp.uitest.\(runID)") }
    }

    func testBoxesPickSeveralSongsAndClearPutsThemAway() {
        song(Self.first).hover()
        let boxes = app.buttons.matching(NSPredicate(format: "label == %@", "Select"))
        XCTAssertTrue(boxes.firstMatch.waitForExistence(timeout: 5), "the song under the pointer should offer a box")
        XCTAssertEqual(boxes.count, 1)

        boxes.firstMatch.click()
        XCTAssertTrue(selectionSays("1 song selected"))
        XCTAssertGreaterThan(boxes.count, 2, "once one song is picked, every song should offer its box")
        boxes.element(boundBy: 1).click()
        XCTAssertTrue(selectionSays("2 songs selected"))
        capture("Two songs picked")

        element("songs.selection.clear").click()
        XCTAssertTrue(element("songs.selection.count").waitForNonExistence(timeout: 5))
    }

    @MainActor
    func testCommandAndShiftClickPickSongs() {
        song(Self.first).click()
        click(Self.last, holding: .command)
        XCTAssertTrue(selectionSays("2 songs selected"))

        song(Self.first).click()
        click(Self.last, holding: .shift)
        XCTAssertTrue(selectionSays("6 songs selected"))
    }

    func testAHeadingSortsTheListAndTurnsItRound() {
        XCTAssertLessThan(song(Self.first).frame.minY, song(Self.last).frame.minY)

        element("songs.sort.title").click()

        let turned = expectation(for: NSPredicate { _, _ in
            self.song(Self.first).frame.minY > self.song(Self.last).frame.minY
        }, evaluatedWith: nil)
        wait(for: [turned], timeout: 10)
    }

    @MainActor
    func testDraggingSelectedSongsToFavouritesAddsAllOfThem() {
        song(Self.first).click()
        click(Self.second, holding: .command)
        XCTAssertTrue(selectionSays("2 songs selected"))

        let favourites = element("sidebar.row.favourites")
        song(Self.first).press(forDuration: 0.4, thenDragTo: favourites, withVelocity: .slow, thenHoldForDuration: 0.4)
        favourites.click()

        XCTAssertTrue(song(Self.first).waitForExistence(timeout: 10), "the dragged song should be a favourite")
        XCTAssertTrue(song(Self.second).waitForExistence(timeout: 5), "so should the one selected with it")
        XCTAssertFalse(song(Self.last).exists)
    }

    func testThePlusBesidePlaylistsMakesANewOne() {
        clickThePlusBesidePlaylists()
    }

    /// A scroll bar that never goes away, as with a mouse, makes the sidebar's list narrower.
    func testThePlusBesidePlaylistsStaysPutBesideAScrollBar() {
        app.terminate()
        app.launchArguments += ["-AppleShowScrollBars", "Always"]
        app.launch()
        clickThePlusBesidePlaylists()
    }

    private func clickThePlusBesidePlaylists() {
        // The list folds a section's heading and its buttons into one element, which ends
        // with the button. Its place is taken before the pointer gets there: it must not
        // make way for the arrow that folds the section.
        let heading = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier CONTAINS %@", "sidebar.playlists.new")).firstMatch
        XCTAssertTrue(heading.waitForExistence(timeout: 30))
        let window = app.windows.firstMatch
        let plus = window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(
            dx: heading.frame.maxX - 13 - window.frame.minX,
            dy: heading.frame.midY - window.frame.minY
        ))
        plus.hover()
        capture("Pointer over the Playlists heading")
        plus.click()

        XCTAssertTrue(app.sheets.firstMatch.textFields.firstMatch.waitForExistence(timeout: 10))
    }

    @MainActor
    func testCommandCCopiesThePickedSongsAsWords() {
        let board = NSPasteboard.general
        let before = board.string(forType: .string)
        defer {
            board.clearContents()
            if let before { board.setString(before, forType: .string) }
        }
        board.clearContents()
        song(Self.first).click()
        click(Self.last, holding: .command)
        XCTAssertTrue(selectionSays("2 songs selected"))

        app.typeKey("c", modifierFlags: .command)

        let copied = expectation(for: NSPredicate { _, _ in
            let lines = (board.string(forType: .string) ?? "").split(separator: "\n")
            return lines.count == 2 && lines[0].hasSuffix(Self.first) && lines[1].hasSuffix(Self.last)
        }, evaluatedWith: nil)
        wait(for: [copied], timeout: 5)
    }

    func testAColumnCanBeAddedFromTheHeadings() {
        XCTAssertFalse(element("songs.sort.bpm").exists)
        element("songs.columns").click()
        app.menuItems["BPM"].firstMatch.click()
        XCTAssertTrue(element("songs.sort.bpm").waitForExistence(timeout: 5))
        capture("With the tempo")
    }

    func testTheHeaderMovesTheWindow() throws {
        guard #available(macOS 15.0, *) else { throw XCTSkip("the header moves the window from macOS 15 on") }
        let window = app.windows.firstMatch
        let before = window.frame.origin
        let title = element("screen.title").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))

        title.click(forDuration: 0.3, thenDragTo: title.withOffset(CGVector(dx: 60, dy: 40)))

        let moved = expectation(for: NSPredicate { _, _ in
            abs(window.frame.minX - before.x) > 20 && abs(window.frame.minY - before.y) > 10
        }, evaluatedWith: nil)
        wait(for: [moved], timeout: 5)
    }

    // MARK: - Helpers

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func song(_ title: String) -> XCUIElement {
        app.staticTexts[title].firstMatch
    }

    @MainActor
    private func click(_ title: String, holding modifier: XCUIElement.KeyModifierFlags) {
        XCUIElement.perform(withKeyModifiers: modifier) {
            app.staticTexts[title].firstMatch.click()
        }
    }

    private func selectionSays(_ text: String) -> Bool {
        let count = app.staticTexts.matching(
            NSPredicate(
                format: "identifier == %@ AND (value == %@ OR label == %@)",
                "songs.selection.count",
                text,
                text
            )
        ).firstMatch
        return count.waitForExistence(timeout: 5)
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
