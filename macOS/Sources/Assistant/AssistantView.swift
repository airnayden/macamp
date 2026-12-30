// AssistantView — the `.assistant` sidebar destination.
//
// The ask bar at the bottom turns a sentence into a suggestion or a conversation. Above it
// lie, as long as nothing has been said, the playlists the assistant suggests, what the
// library check found, and a few examples of what to ask. A conversation takes their place;
// "New conversation" brings them back.
//
// GATING, in the order it is enforced:
//   1. `SidebarView` only renders the Assistant SECTION while the Intelligence
//      master toggle is on, so with it off there is normally no way to get here.
//   2. `NavigationModel.reconcileAssistant` drops a restored or live `.assistant`
//      selection to All Tracks when the toggle is off, closing the persisted-
//      selection route in.
//   3. This view still checks the toggle itself. Belt and braces on purpose: (1) and
//      (2) both act on the NEXT runloop pass, so a pane that trusted them would flash
//      its request field for a frame after the toggle flips.
//
// TIER-DEPENDENT AFFORDANCES ARE HIDDEN, NEVER ERROR-BADGED. The examples and the line that
// names who answers depend on a tier (see `AssistantView+ProviderLabel.swift`); with none
// ready they simply are not there. The request field STAYS live, because
// `AssistantViewModel` falls back to the heuristic parser tier on exactly those
// machines — badging it as broken would be a lie about a feature that still works.
import DesignSystem
import Persistence
import Services
import SwiftUI
import ViewModels

struct AssistantView: View {
    @Environment(AppEnvironment.self) var environment
    @Environment(AppSettings.self) var settings
    @Environment(NavigationModel.self) var nav

    @State var requestText = ""
    @State private var feed = AssistantFeedModel()
    /// The library check is on screen instead of the suggestions.
    @State private var isChecking = false

    // Internal, not private, because `AssistantView+Chat.swift` drives them.

    /// The library-browsing disclosure, offered before a cloud provider's FIRST turn.
    @State var asksToBrowse: LibraryBrowsingDisclosure?
    /// The provider whose library-browsing disclosure was declined while this pane
    /// has been open, so the sheet is offered once rather than on every send.
    @State var chatDeclinedProviderID: String?
    /// Whether a conversation has actually been asked for. The "no conversation
    /// here" notice stays hidden until then — see ``LibraryChatNoticeView``.
    @State var hasAttemptedChat = false
    /// The on-device model's readiness, read on appear and on every toggle flip and
    /// NEVER in `body`: the reading crosses into the system's language-model
    /// service, which is the same rule `IntelligenceEnableSection` follows.
    @State var appleIntelligence: AssistantAvailability = .unavailable(reason: .modelNotReady)
    /// Whether the on-device web-suggestions pointer has been dismissed this launch.
    @State var webPointer = LibraryChatWebPointer()

    var body: some View {
        VStack(spacing: 0) {
            if !settings.intelligenceEnabled {
                header
                switchedOff
            } else if isChecking {
                LibraryCheckView(hygiene: hygieneService, profileId: activeProfileId) { isChecking = false }
            } else {
                header
                content
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                if isChatEmpty, chatAvailability.isReady {
                    AssistantChips(profileId: activeProfileId, isEnabled: !isBusy, onAsk: ask)
                }
                askBar
            }
        }
        .sheet(item: $asksToBrowse, content: browsingConsentSheet)
        .task(id: feedSources) { await loadFeed() }
        .task(id: settings.intelligenceEnabled) {
            appleIntelligence = AssistantAvailabilityProbe.current(
                intelligenceEnabled: settings.isEnabled(.nlCreation)
            )
        }
        // Whatever was just saved stops being counted.
        .onChange(of: nav.pendingProposal?.id) { _, shown in
            if shown == nil { Task { await loadFeed() } }
        }
        .onChange(of: isChecking) { _, isOpen in
            if !isOpen { Task { await loadFeed() } }
        }
    }
}

// MARK: - What it is made of

private extension AssistantView {
    var header: some View {
        ScreenHeader(title: String(localized: AssistantPaneStrings.title)) {
            EmptyView()
        } buttons: {
            if !isChatEmpty {
                HeaderButton(icon: "plus", title: LibraryChatStrings.resetTitle, action: resetChat)
                    .accessibilityIdentifier("assistant.chat.reset")
            }
            RightPanelButton()
        }
    }

    var switchedOff: some View {
        EmptyScreen(
            icon: LibrarySection.assistant.systemImage,
            title: AssistantPaneStrings.disabledTitle,
            message: AssistantPaneStrings.disabledMessage
        ) {
            HeaderButton(icon: "gearshape", title: SidebarStrings.settings, tone: .primary) {
                nav.openSettings(.intelligence)
            }
        }
    }

    @ViewBuilder
    var content: some View {
        if !isChatEmpty {
            LibraryChatTranscriptView(
                messages: chatMessages,
                isResponding: isChatResponding,
                proposal: chatProposal,
                openProposal: openChatProposal,
                onDownloadSelected: { environment.handleChatDownloadRequest($0) },
                isImportConfigured: { environment.isChatDownloadImportConfigured(downloads: settings.downloads) },
                hooks: environment.chatSuggestionHooks
            )
        } else if !feed.isEmpty || !pendingProposals.isEmpty {
            AssistantFeed(
                feed: feed,
                waiting: pendingProposals,
                onReview: { nav.review($0) },
                onCheck: { isChecking = true }
            )
        } else if feed.isLoading {
            LoadingScreen()
        } else {
            EmptyScreen(
                icon: LibrarySection.assistant.systemImage,
                title: AssistantPaneStrings.emptyTitle,
                message: AssistantPaneStrings.emptyMessage
            )
        }
    }

    var askBar: some View {
        AskBar(
            text: $requestText,
            prompt: isChatEmpty ? AssistantPaneStrings.promptPlaceholder : AssistantScreenStrings.askMore,
            isBusy: isBusy,
            answeredBy: answeredBy,
            onType: prewarmChat,
            onAsk: submit
        ) {
            AssistantStatusView(error: assistantError, diagnostic: assistantDiagnostic)
            webPointerRow
            if hasAttemptedChat { LibraryChatNoticeView(availability: chatAvailability) }
        }
    }
}

// MARK: - Wiring

extension AssistantView {
    var activeProfileId: Int64 {
        environment.profileService.activeProfile.id ?? ProfileRecord.guestID
    }

    /// Everything awaiting a decision, whoever asked for it: this screen, a song's menu, or
    /// a program outside the app.
    var pendingProposals: [AIProposal] {
        environment.intelligence?.proposals.proposals ?? []
    }

    /// Built here rather than injected: the hygiene pass is a stateless read over the
    /// application database, so there is nothing to keep alive between visits, and
    /// `AppEnvironment.AIStack` deliberately holds only the services that DO carry
    /// state. Gated on the hygiene bundle so a switched-off analyzer never scans.
    var hygieneService: (any LibraryHygieneProviding)? {
        guard settings.isEnabled(.hygiene) else { return nil }
        return LibraryHygieneService(environment.database)
    }

    var isBusy: Bool {
        guard let intelligence = environment.intelligence else { return true }
        return intelligence.assistant.isBusy || intelligence.chat.isResponding
    }

    /// What the feed is read from. The assistant is put together and its mixes are made a moment
    /// after the app starts, so a window that opens on this screen reads the feed again then.
    var feedSources: AssistantFeedSources {
        AssistantFeedSources(
            profileId: activeProfileId,
            hasAssistant: environment.intelligence != nil,
            playlistsRevision: environment.playlists.revision,
            checksLibrary: settings.isEnabled(.hygiene)
        )
    }

    func loadFeed() async {
        let madeMixes = await feed.load(
            profileId: activeProfileId,
            generated: environment.intelligence?.generatedPlaylists,
            hygiene: hygieneService
        )
        if madeMixes { environment.playlists.noteChange() }
    }

    /// Why the last request produced nothing, or `nil` when it produced a playlist.
    ///
    /// Read straight off the view model rather than mirrored into `@State`: `submit`
    /// clears it at the start of every request, so a local copy would need its own
    /// reset and could disagree with the model it is describing.
    var assistantError: AssistantProposalError? {
        environment.intelligence?.assistant.lastError
    }

    /// Which tier went quiet on the last request. Set independently of
    /// ``assistantError`` — see ``AssistantStatusView``.
    var assistantDiagnostic: AssistantTierDiagnostic? {
        environment.intelligence?.assistant.lastTierDiagnostic
    }

    func ask(_ words: String) {
        requestText = words
        submit()
    }

    /// The same field sends both kinds of request; there is no mode switch.
    ///
    /// A conversation when one is possible, and otherwise the UNCHANGED single-shot
    /// ladder — which is what keeps a Mac with no chat-capable tier working exactly as
    /// it did. See `AssistantView+Chat.swift` for the routing.
    func submit() {
        guard !isBusy, AskBar<EmptyView>.isWorthAsking(requestText) else { return }
        submitRouted()
    }

    /// The original single-shot path. A suggestion opens in the right panel, which is the
    /// ONLY surface that can save it.
    func submitOneShot() {
        guard let assistant = environment.intelligence?.assistant else { return }
        let request = requestText
        let profileId = activeProfileId
        #if DEBUG
            if let staged = AssistantUITestSeam.stagedProposal(profileId: profileId) {
                assistant.proposals.add(staged)
                requestText = ""
                nav.review(staged)
                return
            }
        #endif
        Task { @MainActor in
            guard let proposal = await assistant.submit(text: request, profileId: profileId) else { return }
            requestText = ""
            nav.review(proposal)
        }
    }
}

#Preview {
    AssistantView()
        .environment(AppEnvironment.preview())
        .environment(AppSettings.preview)
        .environment(NavigationModel())
        .designTokens(.standard)
        .frame(width: 720, height: 480)
}
