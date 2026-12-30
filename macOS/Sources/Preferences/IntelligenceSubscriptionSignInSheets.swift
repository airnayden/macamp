// IntelligenceSubscriptionSignInSheets — the two modals that host a subscription
// login, split out of `IntelligenceProviderSetting.swift`.
//
// Split for one mechanical reason: `.swiftlint.yml` does not override
// `file_length`, so the 400-line ceiling applies under `--strict`, and adding a
// second sheet pushed the provider section past it.
//
// The FILENAME still starts with `Intelligence`, and that is load-bearing:
// `scripts/check-ai-network-boundary.sh` globs
// `macOS/Sources/Preferences/Intelligence*`, so a pane or sheet named anything
// else silently escapes the guard that keeps `URLSession` out of the panes.
//
// ── ONE PROCESS-WIDE STACK PER PROVIDER ───────────────────────────────────────
//
// Both sheets build their model over ``ExternalOAuthStacks``, the SAME stacks the
// registry's connectors read. A stack constructed here instead would sign in to an
// engine nothing else consults: the login would report success and the assistant
// would still be unconfigured — and two `OAuthCredentialEngine`s over one Keychain
// slot each memoise their own in-flight refresh, defeating the single-flighting
// that stops a single-use refresh token being spent twice.
#if MACAMP_EXTERNAL_OAUTH
    import SwiftUI

    /// Signing in to a Claude subscription.
    struct ClaudeSignInSheet: View {
        @State private var model: ClaudeSignInModel

        @MainActor
        init() {
            _model = State(initialValue: ExternalOAuthComposition.makeSignInModel(ExternalOAuthStacks.claude))
        }

        var body: some View {
            SignInSheetFrame(title: ExternalOAuthStrings.claudeTitle, caption: ExternalOAuthStrings.claudeCaption) {
                ClaudeSignInView(model: model)
            }
        }
    }

    /// Signing in to a ChatGPT subscription.
    ///
    /// Dismissing this sheet does NOT cancel an attempt in progress — the model
    /// owns the loopback socket and tears it down on its own exit paths, so a
    /// listener who closes the window mid-approval loses nothing but the view.
    struct ChatGPTSignInSheet: View {
        @State private var model: ChatGPTSignInModel

        @MainActor
        init() {
            _model = State(initialValue: ExternalOAuthComposition.makeSignInModel(ExternalOAuthStacks.chatGPT))
        }

        var body: some View {
            SignInSheetFrame(title: ChatGPTOAuthStrings.title, caption: ChatGPTOAuthStrings.caption) {
                ChatGPTSignInView(model: model)
            }
        }
    }

    /// What both sheets share, and the ONE key that closes them — the flows themselves
    /// never do.
    private struct SignInSheetFrame<Content: View>: View {
        let title: LocalizedStringResource
        let caption: LocalizedStringResource
        @ViewBuilder let content: Content

        @Environment(\.dismiss) private var dismiss

        var body: some View {
            MetalSheet(title: title, message: caption, width: 460) {
                content
            } keys: {
                MetalButton(PreferencesStrings.intelligenceConnectorSignInDone) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("intelligence.connectorSignIn.doneButton")
            }
        }
    }
#endif
