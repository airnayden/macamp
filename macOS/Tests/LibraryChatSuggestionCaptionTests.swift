@testable import MacAMP
import Testing

/// What a list of suggestions says below its button, and what its controls are found by.
@Suite("Library chat suggestion captions")
@MainActor
struct LibraryChatSuggestionCaptionTests {
    // MARK: The captions

    @Test("the no-playlist caption appears only when the turn named no playlist")
    func theNoPlaylistCaptionIsDrivenByTheTarget() throws {
        let rows = try SelectionFixture.linkable([SelectionFixture.video("dQw4w9WgXcQ")])

        #expect(LibraryChatSuggestionList.showsNoPlaylistCaption(rows, isEnabled: true, appendTarget: nil))
        #expect(!LibraryChatSuggestionList.showsNoPlaylistCaption(
            rows,
            isEnabled: true,
            appendTarget: .playlist(42)
        ))
    }

    @Test("the import warning appears only while the import preview says nothing is imported")
    func theImportWarningIsDrivenByThePreview() throws {
        let rows = try SelectionFixture.linkable([SelectionFixture.video("dQw4w9WgXcQ")])

        #expect(LibraryChatSuggestionList.showsImportWarning(rows, isEnabled: true, isImportConfigured: false))
        #expect(!LibraryChatSuggestionList.showsImportWarning(rows, isEnabled: true, isImportConfigured: true))
    }

    // MARK: Identifiers

    @Test("each checkbox is addressed by its row key, and the button by the list's prefix")
    func identifiersFollowTheListsScheme() {
        let prefix = "assistant.chat.suggestions.2.0"

        #expect(
            LibraryChatSuggestionList.selectionIdentifier(prefix: prefix, rowKey: "dQw4w9WgXcQ")
                == "assistant.chat.suggestions.2.0.select.dQw4w9WgXcQ"
        )
        #expect(
            LibraryChatSuggestionList.selectionIdentifier(prefix: prefix, rowKey: "q:harrow|quarry")
                == "assistant.chat.suggestions.2.0.select.q:harrow|quarry"
        )
        #expect(
            LibraryChatSuggestionList.downloadIdentifier(prefix: prefix)
                == "assistant.chat.suggestions.2.0.downloadSelected"
        )
    }
}
