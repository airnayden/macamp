import XCTest

/// The phone remote in the settings: off until it is switched on, then with an address, and
/// with a code that is of use only while its window is open.
final class PhoneRemoteFlowTests: XCTestCase {
    /// Not the one people use, so a MacAMP that is open next to the tests stays out of this.
    private static let port = 46218

    private var app: XCUIApplication!
    private var seedPath: String!
    private var runID: String!

    override func setUpWithError() throws {
        continueAfterFailure = false
        let identifier = UUID().uuidString
        runID = identifier
        seedPath = (NSTemporaryDirectory() as NSString).appendingPathComponent("macamp-uitest-\(identifier)")

        app = XCUIApplication()
        app.launchArguments = [
            "-AppleLanguages", "(en)", "-AppleLocale", "en_US",
            "-com.example.macamp.settings.remote.port", "\(Self.port)",
        ]
        app.launchEnvironment["UITEST_SEED_PATH"] = seedPath
        app.launchEnvironment["UITEST_RUN_ID"] = identifier
        app.launch()

        XCTAssertTrue(element("player.bar").waitForExistence(timeout: 30), "main window should finish loading")
        app.typeKey(",", modifierFlags: .command)
        app.selectSettingsSection("remote")
    }

    override func tearDownWithError() throws {
        app?.terminate()
        app = nil
        if let seedPath { try? FileManager.default.removeItem(atPath: seedPath) }
        if let runID { UserDefaults().removePersistentDomain(forName: "com.example.macamp.uitest.\(runID)") }
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func status(of path: String) -> Int? {
        guard let url = URL(string: "http://127.0.0.1:\(Self.port)\(path)") else { return nil }
        let answered = expectation(description: path)
        var status: Int?
        let session = URLSession(configuration: .ephemeral)
        session.dataTask(with: url) { _, response, _ in
            status = (response as? HTTPURLResponse)?.statusCode
            answered.fulfill()
        }.resume()
        wait(for: [answered], timeout: 10)
        return status
    }

    private func waitUntil(_ isTrue: @escaping () -> Bool) -> Bool {
        let done = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in isTrue() }, object: nil)
        return XCTWaiter().wait(for: [done], timeout: 10) == .completed
    }

    func testItIsOffUntilItIsSwitchedOnAndAddsAPhone() {
        let toggle = element("preferences.remote.toggle")
        XCTAssertTrue(toggle.waitForExistence(timeout: 15))
        XCTAssertFalse(element("preferences.remote.address").exists, "off, it has no address")
        XCTAssertFalse(element("preferences.remote.add").exists, "and no phones to add")
        XCTAssertNil(status(of: "/"), "and nobody answers")

        toggle.click()
        XCTAssertTrue(
            element("addPhone.picture").waitForExistence(timeout: 15),
            "the first phone is the next thing to do"
        )
        let code = element("addPhone.code")
        XCTAssertTrue(code.exists)
        let first = code.label
        element("addPhone.new").click()
        XCTAssertTrue(waitUntil { code.label != first }, "another code")
        XCTAssertEqual(status(of: "/"), 200, "the page is there")
        XCTAssertEqual(status(of: "/api/v1/state"), 401, "but nothing of the music without a key")

        element("addPhone.done").click()
        XCTAssertTrue(waitUntil { !self.element("addPhone.picture").exists }, "the window closes")
        XCTAssertTrue(element("preferences.remote.address").exists)
        XCTAssertTrue(element("preferences.remote.add").exists)

        toggle.click()
        XCTAssertTrue(waitUntil { !self.element("preferences.remote.add").exists }, "off again, the rest goes")
        XCTAssertTrue(waitUntil { self.status(of: "/") == nil }, "and so does the page")
    }
}
