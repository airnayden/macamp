// LibraryChatTranscriptView — the conversation, and the notice that explains why
// there is not one.
//
// It takes the place of the suggestions only once a conversation has started; "New
// conversation" brings them back.
import DesignSystem
import Services
import SwiftUI
import ViewModels

/// The conversation so far.
struct LibraryChatTranscriptView: View {
    let messages: [LibraryChatMessage]
    let isResponding: Bool
    let proposal: (UUID) -> AIProposal?
    let openProposal: (AIProposal) -> Void
    /// THE injection point for the download surface: `AssistantView.feedContent` builds
    /// this view where the composition root is in scope, and assigns these two there.
    /// Defaulted, so a transcript that says nothing about downloads shows none of it.
    var onDownloadSelected: ((ChatDownloadRequest) -> Void)?
    var isImportConfigured: () -> Bool = { true }
    /// The third of the same kind: what each suggestion row's download is doing, and
    /// the seam that primes it. Defaulted, so a transcript that says nothing about
    /// downloads reports no status either.
    var hooks: ChatSuggestionHooks = .inert

    @Environment(\.designTokens) private var tokens

    /// Lines much longer than this are hard to read.
    private static let width: CGFloat = 700

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    ForEach(Array(messages.enumerated()), id: \.element.id) { index, message in
                        LibraryChatMessageRow(
                            message: message,
                            index: index,
                            proposal: proposal,
                            openProposal: openProposal,
                            onDownloadSelected: onDownloadSelected,
                            isImportConfigured: isImportConfigured,
                            hooks: hooks
                        )
                        .id(message.id)
                    }
                    if isResponding {
                        respondingRow
                    }
                }
                .frame(maxWidth: Self.width, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, ScreenMetrics.inset + 8)
                .padding(.vertical, 10)
            }
            .accessibilityIdentifier("assistant.chat.transcript")
            // The transcript is append-only between resets, so the count changing is
            // exactly "a row arrived" — and the row scrolled to is resolved by
            // IDENTITY, which is what keeps the anchor correct as a row grows.
            .onChange(of: messages.count) { _, _ in
                guard let id = messages.last?.id else { return }
                withAnimation(.easeInOut(duration: tokens.motion.standard)) {
                    proxy.scrollTo(id, anchor: .bottom)
                }
            }
        }
    }
}

private extension LibraryChatTranscriptView {
    var respondingRow: some View {
        HStack(spacing: 10) {
            ProgressView()
                .controlSize(.small)
                .accessibilityHidden(true)
            Text(LibraryChatStrings.respondingLabel)
                .font(.system(size: 14, weight: .medium))
        }
        .padding(.horizontal, 18)
        .frame(height: 48)
        .hiFiCard()
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(LibraryChatStrings.respondingLabel))
        .accessibilityIdentifier("assistant.chat.responding")
    }
}

// MARK: - Why there is no conversation

/// The honest explanation, shown only after the listener has actually asked for one.
///
/// Never on launch: a Mac that cannot run Apple Intelligence still answers single
/// requests perfectly well through the heuristic tier, and badging that pane as
/// broken on sight would be a lie about a feature that works — the rule
/// `AssistantView`'s own header already states for the Apple Intelligence caption.
struct LibraryChatNoticeView: View {
    let availability: LibraryChatAvailability

    var body: some View {
        if let message = Self.message(for: availability) {
            HiFiNotice(text: Text(message))
                .accessibilityElement(children: .combine)
                .accessibilityLabel(Text(LibraryChatStrings.unavailableTitle) + Text(verbatim: ": ") + Text(message))
                .accessibilityIdentifier("assistant.chat.unavailable")
        }
    }

    /// Exhaustive with no `default:` — ``LibraryChatAvailability`` is repo-internal,
    /// so a new state must be given copy here before the shell compiles.
    static func message(for availability: LibraryChatAvailability) -> LocalizedStringResource? {
        switch availability {
        case .ready, .intelligenceOff, .consentRequired:
            // `.intelligenceOff` is a screen of its own, and
            // `.consentRequired` is answered by offering the sheet, not by prose.
            nil
        case .appleIntelligenceUnavailable:
            LibraryChatStrings.unavailableOnDevice
        case .providerCannotChat:
            LibraryChatStrings.unavailableProviderCannotChat
        case .providerNeedsModel:
            LibraryChatStrings.unavailableNeedsModel
        case .consentDeclined:
            LibraryChatStrings.unavailableConsentDeclined
        }
    }
}
