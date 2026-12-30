// ProposalPanel — a suggestion in the right panel, before anything is saved.
//
// `AssistantViewModel.submit` files a proposal and writes nothing; this panel is the only
// place in the app that calls `apply`. Closing it, skipping, or quitting all leave the
// library exactly as it was.
//
// ── THE TAG GATE ───────────────────────────────────────────────────────────────
//
// `confirmedBatch: true` appears EXACTLY ONCE in this shell — inside the confirmation
// dialog's own confirming button. The key that saves routes a `requiresBatchConfirmation`
// proposal into ``asksToWrite`` instead of applying it, so there is no code path where
// pressing it once rewrites files on disk. Cancelling clears the latch and nothing is
// attempted; the proposal stays in the store, still listed, for the listener to reconsider.
//
// Every other kind applies at once with the default `confirmedBatch: false`, which
// `AssistantViewModel.apply` ignores for them.
//
// ── WHAT IS DATA AND WHAT IS CHROME ────────────────────────────────────────────
//
// Generated names, summaries and proposed tag values are `Text(verbatim:)` — they were
// written in the listener's language at generation time, or read off disk, and
// re-localizing them would be a lie.
import DesignSystem
import Persistence
import Services
import SwiftUI
import ViewModels

struct ProposalPanel: View {
    let proposal: AIProposal

    @Environment(AppEnvironment.self) private var environment
    @Environment(NavigationModel.self) private var nav
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    @State private var model = ProposalPreviewModel()
    @State private var asksToWrite = false

    var body: some View {
        VStack(spacing: 0) {
            ReviewTop()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    suggestion
                    if model.isTruncated {
                        note(ProposalPreviewStrings.truncated).padding(.top, 14)
                        note(ProposalPreviewStrings.truncatedAlwaysIncluded).padding(.top, 6)
                    }
                    if model.isLoading {
                        note(ProposalPreviewStrings.loading).padding(.top, 14)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, PanelMetrics.inset)
                .padding(.top, 6)
                .padding(.bottom, 22)
            }
            .accessibilityIdentifier("assistant.proposalList")
            foot
        }
        .task { await model.load(proposal, database: environment.database) }
        .confirmationDialog(
            Text(ProposalPreviewStrings.confirmTitle),
            isPresented: $asksToWrite,
            titleVisibility: .visible
        ) {
            Button(String(localized: ProposalPreviewStrings.confirmApply)) { apply(confirmedBatch: true) }
                .accessibilityIdentifier("assistant.confirmTagsButton")
            Button(String(localized: ProposalPreviewStrings.confirmCancel), role: .cancel) { asksToWrite = false }
                .accessibilityIdentifier("assistant.cancelTagsButton")
        } message: {
            Text(ProposalPreviewStrings.confirmMessage(count: model.includedCount(in: proposal)))
        }
    }

    /// Exhaustive with no `default:`, so a fifth kind cannot ship without a face.
    @ViewBuilder
    private var suggestion: some View {
        switch proposal.kind {
        case let .createPlaylist(request):
            SuggestedPlaylist(proposal: proposal, request: request, model: model) {
                keys(AssistantScreenStrings.savePlaylist, plays: true)
            }
        case let .organize(_, diff):
            ReviewHeading(
                title: Text(verbatim: model.currentPlaylistName ?? " "),
                detail: diff.isEmpty ? ProposalPreviewStrings.noChanges : AssistantScreenStrings.organizeDetail
            )
            SuggestedOrder(diff: diff, model: model)
        case let .rename(_, name):
            ReviewHeading(title: Text(AssistantScreenStrings.newNameTitle))
            SuggestedName(name: name, current: model.currentPlaylistName, label: proposal.tapeLabel)
        case let .tagChangeSet(patches):
            let genre = SuggestedTags.sharedGenre(of: patches)
            ReviewHeading(
                title: Text(genre.map(AssistantScreenStrings.genreTitle) ?? AssistantScreenStrings.tagsTitle),
                detail: genre == nil ? AssistantScreenStrings.tagsDetail : AssistantScreenStrings.genreDetail
            )
            SuggestedTags(patches: patches, namesFields: genre == nil, model: model)
        }
    }

    private func note(_ text: LocalizedStringResource) -> some View {
        Text(text)
            .font(.system(size: 13))
            .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - The foot

private extension ProposalPanel {
    @ViewBuilder
    var foot: some View {
        let standsAlone = proposal.isNewPlaylist
        let isBare = standsAlone && model.failure == nil && isActionable
        if !isBare {
            VStack(alignment: .leading, spacing: 12) {
                if let failure = model.failure {
                    HiFiNotice(text: Text(failure), kind: .problem)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel(Text(failure))
                        .accessibilityIdentifier("assistant.applyError")
                }
                if !isActionable {
                    HiFiNotice(text: Text(ProposalPreviewStrings.nothingSelected))
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel(Text(ProposalPreviewStrings.nothingSelected))
                        .accessibilityIdentifier("assistant.nothingSelected")
                }
                if !standsAlone {
                    if proposal.requiresBatchConfirmation {
                        Text(AssistantScreenStrings.onDisk)
                            .font(.system(size: 13.5, weight: .medium))
                            .foregroundStyle(tokens.hifi.text.resolve(scheme))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    keys(saveTitle, plays: false)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, PanelMetrics.inset)
            .padding(.vertical, 14)
            .overlay(alignment: .top) {
                Rectangle().fill(tokens.hifi.veil.resolve(scheme).opacity(0.12)).frame(height: 1)
            }
        }
    }

    var saveTitle: LocalizedStringResource {
        switch proposal.kind {
        case .createPlaylist: AssistantScreenStrings.savePlaylist
        case .organize: AssistantScreenStrings.saveChanges
        case .rename: AssistantScreenStrings.saveName
        case .tagChangeSet: AssistantScreenStrings.writeTags(count: model.includedCount(in: proposal))
        }
    }

    func keys(_ words: LocalizedStringResource, plays: Bool) -> some View {
        HStack(spacing: 10) {
            Button(action: save) { Text(words) }
                .buttonStyle(HiFiControlStyle(tone: .primary))
                .disabled(!canApply)
                .pointingHandCursor()
                .help(Text(ProposalPreviewStrings.applyHelp))
                .accessibilityIdentifier("assistant.applyButton")
            if plays {
                HeaderButton(icon: "play.fill", title: MacAMPStrings.menuPlay, action: play)
                    .disabled(!isActionable || model.songs.isEmpty)
                    .accessibilityIdentifier("assistant.playButton")
                Spacer(minLength: 0)
                GlyphButton("trash", ProposalPreviewStrings.discard, action: skip)
                    .accessibilityIdentifier("assistant.discardButton")
            } else {
                Button(action: skip) { Text(AssistantScreenStrings.skip) }
                    .buttonStyle(HiFiControlStyle())
                    .pointingHandCursor()
                    .help(Text(ProposalPreviewStrings.discardHelp))
                    .accessibilityIdentifier("assistant.discardButton")
            }
        }
    }
}

// MARK: - Actions

private extension ProposalPanel {
    var canApply: Bool {
        environment.intelligence != nil && !model.isApplying && isActionable
    }

    /// Whether the proposal, narrowed to the ticked songs, would still do anything.
    ///
    /// Unticking the last row leaves a proposal that writes nothing; saving is disabled
    /// rather than turned into a no-op write, so the panel never reports success for a
    /// change it did not make.
    var isActionable: Bool {
        ProposalPreviewModel.isActionable(model.filtered(proposal))
    }

    /// The ONLY thing this does for a tag batch is raise the confirmation. It never
    /// passes `confirmedBatch: true` — see the file header.
    func save() {
        guard canApply else { return }
        if proposal.requiresBatchConfirmation {
            asksToWrite = true
        } else {
            apply(confirmedBatch: false)
        }
    }

    func apply(confirmedBatch: Bool) {
        guard let assistant = environment.intelligence?.assistant else { return }
        Task { @MainActor in
            guard await model.apply(proposal, using: assistant, confirmedBatch: confirmedBatch) else { return }
            environment.playlists.noteChange()
            nav.finishReview()
        }
    }

    func skip() {
        // Recorded BEFORE the drop so the answer it came from can offer it again — see
        // ``DiscardedProposalStore``. Saving records nothing.
        environment.discardedProposals.record(proposal)
        environment.intelligence?.assistant.discard(proposal)
        nav.finishReview()
    }

    /// The ticked songs, without saving anything.
    func play() {
        guard case let .createPlaylist(request) = model.filtered(proposal).kind else { return }
        let songs = request.orderedTrackIds.compactMap { model.songs[$0] }
        TrackRowActions(environment: environment)
            .play(songs.map { TrackRef(record: $0) }, startingAt: nil, source: .search)
    }
}

extension AIProposal {
    var isNewPlaylist: Bool {
        if case .createPlaylist = kind { true } else { false }
    }
}

/// Stays in place above the suggestion: that nothing is saved yet, and the button that puts
/// it away undecided. It also keeps the songs from scrolling under the window's title bar,
/// where macOS 26 would blur them.
private struct ReviewTop: View {
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 10) {
            HiFiLamp(isOn: true)
            Text(AssistantScreenStrings.notSaved)
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(tokens.hifi.gold.resolve(scheme))
                .lineLimit(1)
            Spacer(minLength: 0)
            ReviewCloseButton()
        }
        .frame(height: 34)
        .padding(.horizontal, PanelMetrics.inset)
        .padding(.top, 18)
        .padding(.bottom, 8)
        .background { WindowHandle() }
    }
}

/// What is being looked at.
private struct ReviewHeading: View {
    let title: Text
    var detail: LocalizedStringResource?

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            title
                .font(.system(size: 20, weight: .semibold))
                .tracking(-0.3)
                .foregroundStyle(tokens.hifi.text.resolve(scheme))
                .accessibilityAddTraits(.isHeader)
            if let detail {
                Text(detail)
                    .font(.system(size: 13.5))
                    .lineSpacing(2)
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.bottom, 16)
    }
}

private struct ReviewCloseButton: View {
    @Environment(NavigationModel.self) private var nav

    var body: some View {
        GlyphButton("xmark", AssistantScreenStrings.close, action: nav.closeReview)
            // Something lying over the window goes first.
            .keyboardShortcut(nav.isSearchOpen || nav.showProfileOverlay ? nil : .cancelAction)
            .accessibilityIdentifier("assistant.review.close")
    }
}
