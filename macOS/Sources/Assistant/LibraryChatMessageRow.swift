// LibraryChatMessageRow — one exchange, drawn.
//
// ── PROSE COMES FROM `text`, ACTIVITY COMES FROM `events` ────────────────────
//
// Both tiers report an `.assistantText` EVENT and also fold the same prose into the
// turn's `text` (`AssistantChatEventMapping.answerText` derives one from the other on
// purpose, so they can never disagree). Rendering both would print every answer
// twice, so this row reads `text` for what was said and `events` ONLY for the tool
// calls. `.toolResult`'s SUMMARY is never drawn — it is the tool's model-facing
// prose, which is inspection payload and not copy (W1 note 2). Its `resultCount` is
// a different kind of thing: a number the tool computed from the rows it built, so
// it is drawn, through a localized template, beside the caption its call already
// earned. A lookup that reports no count renders exactly as it did before.
//
// ── THE ROW IS ONE ACCESSIBILITY ELEMENT WITH AN EXPLICIT LABEL ──────────────
//
// Measured on this platform and recorded: a SwiftUI `Text` publishes its string as
// the accessibility VALUE and leaves `label` EMPTY, and a bare
// `.accessibilityElement(children: .combine)` therefore yields a value-only element
// with no name. `AssistantStatusView` already carries the fix — combine, then set an
// EXPLICIT composed label that keeps the role prefix — and this file uses the same
// `spoken(_:_:)` shape so the two surfaces sound alike.
//
// Identifiers sit on the COMBINED element, which after `.combine` has no accessible
// children left to shadow it — the defect class that took two `AssistantFlowTests`
// cases down when an identifier sat on a container holding an SF Symbol.
import DesignSystem
import Persistence
import Services
import SwiftUI
import ViewModels

/// One message in the conversation, with everything that happened to produce it.
struct LibraryChatMessageRow: View {
    let message: LibraryChatMessage
    /// The row's position, used only to build unique accessibility identifiers.
    let index: Int
    /// Resolves a filed proposal so the card can state its size. `nil` once the
    /// proposal has been applied or discarded, which correctly hides the card.
    let proposal: (UUID) -> AIProposal?
    let openProposal: (AIProposal) -> Void
    /// Asked for the songs ticked in this row's suggestion lists. INJECTED rather than
    /// read from `AppEnvironment` so the composition suite can drive it with a recorder;
    /// `nil` hides the download surface entirely.
    var onDownloadSelected: ((ChatDownloadRequest) -> Void)?
    /// Advisory preview of whether a finished download would reach the library. Injected
    /// for the same reason, and defaulted so nothing that does not know about downloads
    /// has to say anything.
    var isImportConfigured: () -> Bool = { true }
    /// What each suggestion row's download is doing, and the seam that primes it.
    /// Injected and defaulted for the same reasons as the two above.
    var hooks: ChatSuggestionHooks = .inert

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    /// The live library rows behind this message's lookups. One read per message,
    /// off-main, from the `.task` below — never from `body`.
    @State private var tracks = ChatTrackResolver()

    /// Whether the lookups behind the answer are listed.
    @State private var showsLookups = false

    var body: some View {
        Group {
            switch message.role {
            case .listener:
                question.frame(maxWidth: .infinity, alignment: .trailing)
            case .assistant:
                answer.frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .task(id: message.id) { await resolveTracks() }
    }

    private func resolveTracks() async {
        await tracks.load(
            key: message.id,
            repository: TrackRepository(environment.database),
            profileId: environment.profileService.activeProfile.id ?? ProfileRecord.guestID,
            trackIds: ChatTrackResolver.trackIds(in: message.toolActivity)
        )
    }
}

// MARK: - The listener's side

private extension LibraryChatMessageRow {
    /// Golden words on metal, like something typed into the machine.
    var question: some View {
        Text(verbatim: message.text)
            .font(.system(size: 14.5, weight: .semibold))
            .foregroundStyle(tokens.hifi.gold.resolve(scheme))
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 15)
            .padding(.vertical, 11)
            .metalCase(cornerRadius: 10)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Self.spoken(LibraryChatStrings.listenerLabel, Text(verbatim: message.text)))
            .accessibilityIdentifier(Self.bubbleIdentifier(role: .listener, index: index))
            // Last on purpose: it overlays a Copy button, and anything added under
            // `.combine` above is folded into the bubble's label instead of staying
            // its own element.
            .chatMessageCopyAffordances(for: message, index: index)
            .padding(.leading, 60)
    }
}

// MARK: - The assistant's side

private extension LibraryChatMessageRow {
    var answer: some View {
        VStack(alignment: .leading, spacing: 13) {
            if !message.text.isEmpty { words }
            proposals
            if !Self.collapsesActivity(message) { trackLists }
            suggestionLists
            if message.isTruncated { truncationNotice }
            if let failure = message.failure { failureNotice(failure) }
            foot
        }
        .padding(.horizontal, 17)
        .padding(.top, 15)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .hiFiCard()
    }

    var words: some View {
        Text(Self.styled(message.text))
            .font(.system(size: Self.wordSize, weight: .medium))
            .lineSpacing(3)
            .foregroundStyle(tokens.hifi.text.resolve(scheme))
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Self.spoken(LibraryChatStrings.assistantLabel, Text(Self.styled(message.text))))
            .accessibilityIdentifier(Self.bubbleIdentifier(role: .assistant, index: index))
            // Last on purpose — see `question`.
            .chatMessageCopyAffordances(for: message, index: index)
    }

    /// Playlists `propose_playlist` filed during this turn. Each opens in the right panel,
    /// where every other suggestion is decided too. Nothing here can write.
    var proposals: some View {
        ForEach(message.proposalIds, id: \.self) { proposalId in
            if let filed = proposal(proposalId) {
                ChatProposalRow(proposal: filed) { openProposal(filed) }
            }
        }
    }

    /// What the lookups found, in call order.
    var trackLists: some View {
        ForEach(Array(message.toolActivity.enumerated()), id: \.offset) { offset, activity in
            trackList(activity, offset: offset)
        }
    }

    func trackList(_ activity: AssistantChatActivity, offset: Int) -> some View {
        LibraryChatTrackList(
            rows: activity.rows,
            resolved: tracks.resolved,
            identifierPrefix: "assistant.chat.tracks.\(index).\(offset)"
        )
    }

    /// The missing songs, in activity order, keeping each activity's own
    /// identifier position so a UI test addresses the same row either way.
    ///
    /// Never among the lookups: a song the library lacks is actionable content, not
    /// machinery behind the answer.
    var suggestionLists: some View {
        ForEach(Array(message.toolActivity.enumerated()), id: \.offset) { offset, activity in
            suggestionList(activity, offset: offset)
        }
    }
}

// MARK: - What is behind the answer

private extension LibraryChatMessageRow {
    @ViewBuilder
    var foot: some View {
        if !message.toolActivity.isEmpty || Self.canCopy(message) {
            HStack(spacing: 10) {
                if !message.toolActivity.isEmpty { lookupsKey }
                Spacer(minLength: 0)
                if Self.canCopy(message) { copyKey }
            }
            .frame(height: 26)
            if showsLookups { lookups }
        }
    }

    var lookupsKey: some View {
        Button {
            withAnimation(.easeOut(duration: 0.15)) { showsLookups.toggle() }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .bold))
                    .rotationEffect(.degrees(showsLookups ? 90 : 0))
                    .accessibilityHidden(true)
                Text(LibraryChatStrings.lookupSummary(count: message.toolActivity.count))
                    .font(.system(size: 13, weight: .medium))
            }
            .foregroundStyle(tokens.hifi.label.resolve(scheme))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
        .accessibilityIdentifier("assistant.chat.lookups.\(index)")
    }

    var copyKey: some View {
        GlyphButton(Self.copyButtonSymbol, LibraryChatStrings.copyMessage) {
            Self.copy(message)
            Self.announceCopied(on: environment.toast)
        }
        .accessibilityIdentifier(Self.copyButtonIdentifier(role: .assistant, index: index))
    }

    /// One line per tool CALL, in call order. After a suggested playlist also what each
    /// found: there the playlist is the answer, and these are only where it came from.
    var lookups: some View {
        VStack(alignment: .leading, spacing: 9) {
            ForEach(Array(message.toolActivity.enumerated()), id: \.offset) { offset, activity in
                lookup(activity)
                if Self.collapsesActivity(message) { trackList(activity, offset: offset) }
            }
        }
    }

    func lookup(_ activity: AssistantChatActivity) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 9) {
            Image(systemName: LibraryChatStrings.toolSymbol(for: activity.name))
                .foregroundStyle(tokens.hifi.gold.resolve(scheme))
                .frame(width: 18)
                .accessibilityHidden(true)
            Self.activityText(activity)
                .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.system(size: 13, weight: .medium))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Self.spoken(LibraryChatStrings.activityLabel, Self.activityText(activity)))
        .accessibilityIdentifier("assistant.chat.tool.\(activity.name)")
    }
}

// MARK: - The lookup row's copy

extension LibraryChatMessageRow {
    /// "Searched your library", or "Searched your library — 12 results".
    ///
    /// The count is only ever appended when the tool ANSWERED with one: a digest,
    /// a filed proposal and a refusal carry `nil`, and today's copy is what they
    /// still render. Composed as one `Text` so the row stays a single
    /// accessibility element whose label reads the whole sentence.
    ///
    /// Not `private`: this is the template selection `LibraryChatCompositionTests`
    /// drives, and a row rendered by SwiftUI cannot be inspected after the fact.
    static func activityText(_ activity: AssistantChatActivity) -> Text {
        let caption = Text(LibraryChatStrings.toolCaption(for: activity.name))
        guard let resultCount = activity.resultCount else { return caption }
        return caption + Text(verbatim: " ") + Text(LibraryChatStrings.toolResultCount(resultCount))
    }

    /// Whether what this turn's lookups found folds away together with them.
    ///
    /// A turn that FILED A PROPOSAL is answered by its card — the searches that
    /// gathered the membership are provenance, not content, and a 43-track ask
    /// renders a dozen of them. A turn with no proposal shows it:
    /// there the track lists ARE the answer the prose deliberately does not repeat.
    /// Keyed on `proposalIds`, never on the resolver — an applied proposal must
    /// not spring the machinery back open.
    static func collapsesActivity(_ message: LibraryChatMessage) -> Bool {
        !message.proposalIds.isEmpty && !message.toolActivity.isEmpty
    }
}

// MARK: - Notices

private extension LibraryChatMessageRow {
    var truncationNotice: some View {
        HiFiNotice(text: Text(LibraryChatStrings.truncatedNotice))
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Self.spoken(
                AssistantPaneStrings.noticeLabel,
                Text(LibraryChatStrings.truncatedNotice)
            ))
            .accessibilityIdentifier("assistant.chat.truncated.\(index)")
    }

    func failureNotice(_ failure: LibraryChatFailure) -> some View {
        let message = Text(LibraryChatFailureCopy.message(for: failure))
        return HiFiNotice(text: message, kind: .problem)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Self.spoken(AssistantPaneStrings.errorBannerLabel, message))
            .accessibilityIdentifier("assistant.chat.failure.\(index)")
    }

    /// "<role>: <message>", composed. See the file header.
    static func spoken(_ role: LocalizedStringResource, _ message: Text) -> Text {
        Text(role) + Text(verbatim: ": ") + message
    }
}

/// A playlist the answer suggests, as a small cassette.
private struct ChatProposalRow: View {
    let proposal: AIProposal
    let onOpen: () -> Void

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
        HStack(spacing: 14) {
            TapeIcon(label: proposal.tapeLabel, width: 66)
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: name)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(tokens.hifi.text.resolve(scheme))
                Text(verbatim: SongListStrings.count(proposal.affectedCount))
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                HStack(spacing: 7) {
                    HiFiLamp(isOn: true, size: 6)
                    Text(AssistantScreenStrings.notSaved)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(tokens.hifi.gold.resolve(scheme))
                }
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            MetalButton(AssistantScreenStrings.lookAtIt, action: onOpen)
                .help(Text(LibraryChatStrings.proposalCardHint))
                .accessibilityIdentifier("assistant.chat.openProposal")
        }
        .padding(12)
        .background(tokens.hifi.veil.resolve(scheme).opacity(0.06), in: shape)
        .overlay { shape.strokeBorder(tokens.hifi.veil.resolve(scheme).opacity(0.14), lineWidth: 1) }
        .contentShape(shape)
        .onTapGesture(perform: onOpen)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("assistant.chat.proposal.\(proposal.id.uuidString)")
    }

    /// `.createPlaylist` is the only kind a conversation can file, but the switch stays
    /// exhaustive so a future kind is a compile error here.
    private var name: String {
        switch proposal.kind {
        case let .createPlaylist(request): request.name
        case let .rename(_, name): name
        case .organize, .tagChangeSet: String(localized: AssistantPaneStrings.pendingUnnamed)
        }
    }
}

// MARK: - The misses a lookup reported

private extension LibraryChatMessageRow {
    /// One lookup's misses, carrying THIS turn's append target so a song downloaded from
    /// them lands where the conversation said it should.
    ///
    /// One function rather than the same six arguments at each place the list is drawn:
    /// a turn draws its misses from more than one position depending on whether it filed
    /// a proposal, and a target threaded at only one of them is the bug this prevents.
    func suggestionList(_ activity: AssistantChatActivity, offset: Int) -> some View {
        LibraryChatSuggestionList(
            suggestions: activity.suggestions,
            identifierPrefix: "assistant.chat.suggestions.\(index).\(offset)",
            appendTarget: message.appendTarget,
            appendProfileId: message.appendProfileId,
            onDownloadSelected: onDownloadSelected,
            isImportConfigured: isImportConfigured,
            hooks: hooks
        )
    }
}
