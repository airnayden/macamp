// AIChatE2EUITests — the ai-chat-refinement epic driven end to end through the app.
//
// Three scenarios, all riding the SAME seam: `UITEST_CHAT_SCRIPT` substitutes a fake
// `ToolCallingConnector` at the composition root and short-circuits the surface's own
// availability gate. Everything under the connector is production code — the real
// `ToolLoopEngine`, the real merged `[AITool]`, the real `LibraryToolbox`, the real
// proposal filer, and for the MCP scenario the real `MCPClientManager` talking to a
// real spawned child process. Only the MODEL is scripted, which is what makes these
// tests about the app rather than about a mock of it.
//
// ── WHY THESE ARE XCUITESTS AND NOT COMPOSITION TESTS ────────────────────────
//
// Each claim here is about something a composition test structurally cannot see: that
// a filed proposal reaches the transcript as a CARD stating its size, that a tool
// result becomes a real track list with the library context menu attached, and that a
// namespaced MCP tool's answer comes back from another process.
//
// ── RUNNING THEM ─────────────────────────────────────────────────────────────
//
// XCUITest only initializes in an on-console GUI session, and this repo's evidence
// ledger records the off-console failure verbatim. The suite is therefore run under
// the todo-15 precondition protocol and is excluded from the required CI job, exactly
// as `uitest-smoke` is. Scenario (c) additionally needs the fixture server built:
//
//     swift build --package-path AIConnectorKit --product MCPFixtureServer
//
// and its path handed to the runner as `TEST_RUNNER_MACAMP_MCP_FIXTURE=<abs path>`;
// absent that, the `#filePath`-relative fallback finds the same binary.
import XCTest

final class AIChatE2EUITests: XCTestCase {
    var app: XCUIApplication!
    var seedPath: String!
    var audioPath: String!
    var runID: String!

    static let intelligenceKey = "com.example.macamp.settings.ai.intelligenceEnabled"

    override func setUpWithError() throws {
        continueAfterFailure = false
        let identifier = UUID().uuidString
        runID = identifier
        seedPath = (NSTemporaryDirectory() as NSString)
            .appendingPathComponent("macamp-aichat-e2e-\(identifier)")
        audioPath = (NSTemporaryDirectory() as NSString)
            .appendingPathComponent("macamp-aichat-audio-\(identifier)")
        app = XCUIApplication()
        app.launchEnvironment["UITEST_SEED_PATH"] = seedPath
        app.launchEnvironment["UITEST_RUN_ID"] = identifier
        app.launchArguments += ["-\(Self.intelligenceKey)", Self.xmlPlistBool(true)]
    }

    override func tearDownWithError() throws {
        app?.terminate()
        app = nil
        if let seedPath { try? FileManager.default.removeItem(atPath: seedPath) }
        if let audioPath { try? FileManager.default.removeItem(atPath: audioPath) }
        if let runID { UserDefaults().removePersistentDomain(forName: "com.example.macamp.uitest.\(runID)") }
    }
}

// MARK: - (a) An exact-count playlist reaches the transcript as a card of 25

extension AIChatE2EUITests {
    func testAskingForTwentyFiveTracksFilesAProposalCardOfTwentyFive() throws {
        try seedRealAudioLibrary(copies: 30)
        app.launchEnvironment["UITEST_CHAT_SCRIPT"] = "proposal25"
        app.launch()
        openAssistantPane()
        submitChat("make me a playlist of 25 rock songs")

        let card = firstElement(withIdentifierPrefix: "assistant.chat.proposal.")
        XCTAssertTrue(
            card.waitForExistence(timeout: 60),
            "the filed proposal should appear as a card in the transcript"
        )
        let words = card.descendants(matching: .any).matching(
            NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", "25 songs", "25 songs")
        ).firstMatch
        XCTAssertTrue(words.waitForExistence(timeout: 15), "the card should state the count the listener asked for")
        snap("t15a-proposal-card")

        card.click()
        XCTAssertTrue(
            element("assistant.proposalList").waitForExistence(timeout: 30),
            "clicking the card should open the suggestion"
        )
        let rows = app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier BEGINSWITH %@", "assistant.proposalTrack.")
        )
        XCTAssertEqual(rows.count, 25, "the panel should list exactly the 25 proposed tracks")
        snap("t15a-proposal-preview")
    }
}

// MARK: - (b) A track-list result renders real rows with the library context menu

extension AIChatE2EUITests {
    func testATrackListResultRendersRowsWhoseContextMenuPlays() throws {
        try seedRealAudioLibrary(copies: 5)
        app.launchEnvironment["UITEST_CHAT_SCRIPT"] = "trackList"
        app.launch()
        openAssistantPane()
        // Deliberately not a playlist ask: the corrective follow-up turn would append
        // a second assistant row and make the transcript indices ambiguous.
        submitChat("show me those five songs")

        let list = element("assistant.chat.tracks.1.0")
        XCTAssertTrue(list.waitForExistence(timeout: 60), "the tool result should render as a track list")
        let firstRow = element("assistant.chat.tracks.1.0.row.1")
        XCTAssertTrue(firstRow.waitForExistence(timeout: 15), "the first resolved id should have a row")
        snap("t15b-track-list")

        firstRow.rightClick()
        let play = app.menuItems.element(boundBy: 0)
        XCTAssertTrue(play.waitForExistence(timeout: 15), "the row should carry the library context menu")
        play.click()

        let identity = element("player.identity")
        XCTAssertTrue(identity.waitForExistence(timeout: 15), "the player bar should be on screen")
        XCTAssertTrue(
            waitUntil("the player bar names the played track") {
                Self.combinedText(identity).contains("Aurora Anthem")
            },
            "Play from the chat context menu should start the row the listener acted on, "
                + "player identity reads: \(Self.combinedText(identity))"
        )
        snap("t15b-context-menu-play")
    }
}

// MARK: - (c) An MCP tool answers from a real child process

extension AIChatE2EUITests {
    func testAnMCPToolRoundTripsThroughARealChildProcess() throws {
        let fixture = try XCTUnwrap(Self.fixtureServerPath(), "MCPFixtureServer must be built before this scenario")
        app.launchEnvironment["UITEST_CHAT_SCRIPT"] = "mcpEcho"
        app.launch()
        addConsentedFixtureServer(command: fixture)
        openAssistantPane()
        submitChat("ask the fixture server to echo something")

        let answer = element("assistant.chat.assistant.1")
        XCTAssertTrue(answer.waitForExistence(timeout: 90), "the scripted turn should produce an assistant answer")
        XCTAssertTrue(
            waitUntil("the transcript carries the child process's own words") {
                Self.combinedText(answer).contains(Self.echoedText)
            },
            "the echo tool's answer should reach the transcript through the real manager and transport, "
                + "transcript reads: \(Self.combinedText(answer))"
        )
        snap("t15c-mcp-echo")
    }

    /// The same scripted turn with NO server configured, which is what a listener sees
    /// when the one they added is unreachable: the loop answers the model with a
    /// sentence, that sentence lands in the transcript, and nothing crashes.
    func testAnUnreachableMCPToolAnswersWithASentenceRatherThanCrashing() {
        app.launchEnvironment["UITEST_CHAT_SCRIPT"] = "mcpEcho"
        app.launch()
        openAssistantPane()
        submitChat("ask the fixture server to echo something")

        let answer = element("assistant.chat.assistant.1")
        XCTAssertTrue(answer.waitForExistence(timeout: 90), "an unreachable tool must still produce an answer")
        // What was looked up stands behind a line of its own.
        let lookups = element("assistant.chat.lookups.1")
        XCTAssertTrue(lookups.waitForExistence(timeout: 30), "the answer should say that something was looked up")
        lookups.click()
        XCTAssertTrue(
            element("assistant.chat.tool.mcp__fixture__echo").waitForExistence(timeout: 30),
            "the unreachable tool should still be reported as an activity row in the transcript"
        )
        // The claim is that the loop ANSWERED rather than threw: a thrown failure
        // renders as `assistant.chat.failure.<index>`, so its absence beside a present
        // assistant bubble is exactly "reported as prose, not as a failure".
        XCTAssertFalse(
            firstElement(withIdentifierPrefix: "assistant.chat.failure.").exists,
            "an unknown tool must not surface as a chat failure banner"
        )
        XCTAssertEqual(app.state, .runningForeground, "an unreachable MCP tool must not take the app down")
        snap("t15c-mcp-unreachable")
    }
}
