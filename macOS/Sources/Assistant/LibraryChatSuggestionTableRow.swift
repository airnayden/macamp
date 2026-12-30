// LibraryChatSuggestionTableRow — one missing song: what it is, what its download is doing,
// and the two things that can be done about it.
//
// Split from `LibraryChatSuggestionTable.swift` to keep both files inside SwiftLint's
// strict 400-line ceiling. That file holds the decisions (which status reads in which
// colour, whether a button can be pressed, what the identifiers are); this one holds the
// drawing.
//
// Everything the row renders is a PLAIN VALUE it was handed. It reads no
// `AppEnvironment`, resolves no status of its own and opens nothing itself: the two
// actions are injected closures, so the composition suite can drive every decision
// behind it without a host.
import DesignSystem
import SwiftUI

struct ChatSuggestionTableRow: View {
    let suggestion: LinkableSuggestion
    /// The key this row can be PICKED by, or `nil` when it draws neither a tick nor a
    /// Download button — the one row with no title to look up.
    let selectionKey: String?
    /// Whether the rows of this list have ticks. One alone has nothing to choose from.
    let hasTicks: Bool
    let status: ChatDownloadRowStatus
    let identifierPrefix: String
    @Binding var isSelected: Bool
    let onOpen: () -> Void
    let onDownload: () -> Void

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 12) {
            if hasTicks { tick }
            VStack(alignment: .leading, spacing: 1) {
                // Track data, so both render verbatim.
                Text(verbatim: suggestion.title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(tokens.hifi.text.resolve(scheme))
                if let artist = suggestion.artist, !artist.isEmpty {
                    Text(verbatim: artist)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                }
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            ChatSuggestionStatusLabel(
                status: status,
                identifier: LibraryChatSuggestionList.statusIdentifier(prefix: identifierPrefix, rowKey: rowKey)
            )
            if offersDownload { downloadKey }
            link
        }
        .frame(height: 48)
        .contentShape(Rectangle())
        .contextMenu {
            if selectionKey != nil {
                Button(action: onDownload) { Text(LibraryChatStrings.suggestionDownloadAction) }
                    .disabled(!LibraryChatSuggestionList.downloadButtonEnabled(status: status))
            }
            Button { LibraryChatSuggestionList.copy(suggestion) } label: {
                Text(LibraryChatStrings.suggestionCopyLink)
            }
        }
    }

    private var rowKey: String {
        LibraryChatSuggestionList.rowKey(suggestion)
    }

    /// While it is under way there is nothing to press, and once it is there nobody needs it
    /// twice; the menu still has it for those who do.
    private var offersDownload: Bool {
        selectionKey != nil
            && LibraryChatSuggestionList.downloadButtonEnabled(status: status)
            && LibraryChatSuggestionList.statusTone(for: status) != .success
    }

    /// The tick, or the room it would have taken.
    @ViewBuilder
    private var tick: some View {
        if let selectionKey {
            SongCheckbox(isOn: isSelected, name: LibraryChatStrings.downloadSelectLabel(name: suggestion.name)) {
                isSelected.toggle()
            }
            .padding(.trailing, -8)
            .accessibilityIdentifier(
                LibraryChatSuggestionList.selectionIdentifier(prefix: identifierPrefix, rowKey: selectionKey)
            )
        } else {
            Color.clear.frame(width: SongColumns.checkWidth - 8, height: 1)
        }
    }

    private var downloadKey: some View {
        MetalButton(LibraryChatStrings.suggestionDownloadAction, icon: "arrow.down", action: onDownload)
            .help(Text(LibraryChatStrings.suggestionDownloadRowHelp))
            .accessibilityLabel(Text(LibraryChatStrings.suggestionDownloadRowLabel(name: suggestion.name)))
            .accessibilityIdentifier(
                LibraryChatSuggestionList.rowDownloadIdentifier(prefix: identifierPrefix, rowKey: rowKey)
            )
    }

    /// Opens the video or a search for it in the browser. The identifier names which of the
    /// two promises it makes.
    @ViewBuilder
    private var link: some View {
        let label = suggestion.kind.label(name: suggestion.name)
        Group {
            if suggestion.kind == .search, selectionKey == nil {
                MetalButton(AssistantScreenStrings.searchYouTube, icon: "magnifyingglass", action: onOpen)
                    .help(Text(suggestion.kind.help))
                    .accessibilityLabel(Text(label))
            } else {
                GlyphButton(
                    suggestion.kind == .video ? "arrow.up.right.square" : "magnifyingglass",
                    label,
                    action: onOpen
                )
            }
        }
        .accessibilityIdentifier(LibraryChatSuggestionList.identifier(prefix: identifierPrefix, suggestion))
    }
}
