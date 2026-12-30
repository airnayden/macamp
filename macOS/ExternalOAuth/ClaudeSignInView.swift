// ClaudeSignInView — the "Sign in with Claude" surface.
//
// Renders ``ClaudeSignInModel/Phase`` and nothing else, so every branch the flow
// can be in has exactly one appearance. Shaped as a plain `VStack` rather than a
// `Section` so it composes both inside a Preferences `Form` and as a sheet body —
// todo 15's per-connector configuration sheet is the intended host.
//
// This file lives in `macOS/ExternalOAuth/`, a buildable folder attached to
// `macampMac` — the one macOS app target — which defines MACAMP_EXTERNAL_OAUTH.
// See `ExternalOAuthComposition.swift` for the guard that keeps the folder and
// the flag together.
import AIConnectorKitOAuth
import DesignSystem
import SwiftUI

/// The Claude Pro/Max sign-in flow: approve in a browser, paste the code back.
struct ClaudeSignInView: View {
    @Bindable var model: ClaudeSignInModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ClaudeSignInStatusRow(phase: model.phase)
            if model.isUsingCLISession {
                SettingDetail(ExternalOAuthStrings.claudeCLICaption)
                    .accessibilityIdentifier("externalOAuth.claude.cliCaption")
            }
            if model.isAwaitingCode { codeEntry }
            HStack(spacing: 8) { actions }
        }
        .task { await model.refreshStatus() }
    }

    private var codeEntry: some View {
        VStack(alignment: .leading, spacing: 8) {
            SettingDetail(ExternalOAuthStrings.claudeCodeInstructions)
            GlassField(
                name: Text(ExternalOAuthStrings.claudeCodeLabel),
                text: $model.pastedValue,
                prompt: Text(ExternalOAuthStrings.claudeCodePrompt),
                isFirst: true,
                identifier: "externalOAuth.claude.codeField",
                onSubmit: complete
            )
        }
    }

    @ViewBuilder
    private var actions: some View {
        if model.isAwaitingCode {
            MetalButton(ExternalOAuthStrings.claudeComplete, isMain: true, action: complete)
                .disabled(!model.canComplete)
                .help(ExternalOAuthStrings.claudeCompleteHelp)
                .accessibilityIdentifier("externalOAuth.claude.completeButton")
            MetalButton(ExternalOAuthStrings.claudeReopen, action: model.reopenApprovalPage)
                .help(ExternalOAuthStrings.claudeReopenHelp)
                .accessibilityIdentifier("externalOAuth.claude.reopenButton")
            MetalButton(ExternalOAuthStrings.claudeCancel, action: model.cancel)
                .help(ExternalOAuthStrings.claudeCancelHelp)
                .accessibilityIdentifier("externalOAuth.claude.cancelButton")
        } else if model.isSignedIn {
            // A borrowed session gets its own wording: "Sign Out" beside a
            // credential this app can never delete would promise a removal
            // that does not happen, and the listener would be right to file
            // the next launch's re-appearance as a bug.
            MetalButton(
                model.isUsingCLISession ? ExternalOAuthStrings.claudeStopUsingCLI : ExternalOAuthStrings.claudeSignOut
            ) {
                Task { await model.signOut() }
            }
            .help(
                model.isUsingCLISession
                    ? ExternalOAuthStrings.claudeStopUsingCLIHelp
                    : ExternalOAuthStrings.claudeSignOutHelp
            )
            .accessibilityIdentifier("externalOAuth.claude.signOutButton")
        } else {
            MetalButton(ExternalOAuthStrings.claudeSignIn, isMain: true, action: model.beginSignIn)
                .help(ExternalOAuthStrings.claudeSignInHelp)
                .accessibilityIdentifier("externalOAuth.claude.signInButton")
        }
    }

    private func complete() {
        guard model.canComplete else { return }
        Task { await model.completeSignIn() }
    }
}

// MARK: - Status row

/// One line per ``ClaudeSignInModel/Phase``, tinted by whether it is good news.
///
/// `internal` rather than `private` so ``signedInMessage(tier:viaCLI:)`` — the
/// mapping that decides whether the listener is told their session came from the
/// CLI — is reachable from `macampMacTests`. A `private` type is invisible even
/// to `@testable`.
struct ClaudeSignInStatusRow: View {
    let phase: ClaudeSignInModel.Phase

    var body: some View {
        ConnectorStatusLine(text: message, state: state, identifier: "externalOAuth.claude.status")
    }

    private var message: LocalizedStringResource {
        switch phase {
        case .signedOut: ExternalOAuthStrings.claudeStatusSignedOut
        case .awaitingCode: ExternalOAuthStrings.claudeStatusAwaitingCode
        case .exchanging: ExternalOAuthStrings.claudeStatusExchanging
        case let .signedIn(tier, viaCLI): Self.signedInMessage(tier: tier, viaCLI: viaCLI)
        case let .failed(failure): failure.message
        }
    }

    static func signedInMessage(tier: String?, viaCLI: Bool) -> LocalizedStringResource {
        guard let tier, tier.isEmpty == false else {
            return viaCLI
                ? ExternalOAuthStrings.claudeStatusSignedInViaCLI
                : ExternalOAuthStrings.claudeStatusSignedIn
        }
        return viaCLI
            ? ExternalOAuthStrings.claudeStatusSignedInViaCLI(tier: tier)
            : ExternalOAuthStrings.claudeStatusSignedIn(tier: tier)
    }

    private var state: ConnectorStatusLine.State {
        switch phase {
        case .signedIn: .ready
        case .failed: .failed
        case .exchanging: .checking
        case .signedOut, .awaitingCode: .unknown
        }
    }
}

#Preview {
    ClaudeSignInView(model: ExternalOAuthComposition.previewSignInModel())
        .designTokens(.standard)
        .padding()
        .frame(width: 420)
}
