// ChatGPTSignInView — the "Sign in with ChatGPT" surface.
//
// Renders ``ChatGPTSignInModel/Phase`` and nothing else, so every branch the flow
// can be in has exactly one appearance. Shaped as a plain `VStack` rather than a
// `Section`, mirroring ``ClaudeSignInView``, so it composes both inside a
// Preferences `Form` and as a sheet body.
//
// It has NO code field: this flow's redirect comes back to a loopback socket
// rather than to a page the listener copies from. That is the one structural
// difference from the Claude surface — see ``ChatGPTSignInModel``'s header.
//
// This file lives in `macOS/ExternalOAuth/`, a buildable folder attached to
// `macampMac` — the one macOS app target — which defines MACAMP_EXTERNAL_OAUTH.
import AIConnectorKitOAuth
import DesignSystem
import SwiftUI

/// The ChatGPT subscription sign-in flow: approve in a browser, come straight back.
struct ChatGPTSignInView: View {
    @Bindable var model: ChatGPTSignInModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ChatGPTSignInStatusRow(phase: model.phase)
            HStack(spacing: 8) { actions }
        }
        .task { await model.refreshStatus() }
    }

    @ViewBuilder
    private var actions: some View {
        if model.isAwaitingBrowser {
            MetalButton(ChatGPTOAuthStrings.reopen, action: model.reopenApprovalPage)
                .help(ChatGPTOAuthStrings.reopenHelp)
                .accessibilityIdentifier("externalOAuth.chatGPT.reopenButton")
            MetalButton(ChatGPTOAuthStrings.cancel, action: model.cancel)
                .help(ChatGPTOAuthStrings.cancelHelp)
                .accessibilityIdentifier("externalOAuth.chatGPT.cancelButton")
        } else if model.isSignedIn {
            MetalButton(ChatGPTOAuthStrings.signOut) { Task { await model.signOut() } }
                .help(ChatGPTOAuthStrings.signOutHelp)
                .accessibilityIdentifier("externalOAuth.chatGPT.signOutButton")
        } else {
            MetalButton(ChatGPTOAuthStrings.signIn, isMain: true) { Task { await model.beginSignIn() } }
                .help(ChatGPTOAuthStrings.signInHelp)
                .accessibilityIdentifier("externalOAuth.chatGPT.signInButton")
        }
    }
}

// MARK: - Status row

/// One line per ``ChatGPTSignInModel/Phase``, tinted by whether it is good news.
///
/// `internal` rather than `private` so ``signedInMessage(tier:)`` is reachable from
/// `macampMacTests` — a `private` type is invisible even to `@testable`.
struct ChatGPTSignInStatusRow: View {
    let phase: ChatGPTSignInModel.Phase

    var body: some View {
        ConnectorStatusLine(text: message, state: state, identifier: "externalOAuth.chatGPT.status")
    }

    private var message: LocalizedStringResource {
        switch phase {
        case .signedOut: ChatGPTOAuthStrings.statusSignedOut
        case .awaitingBrowser: ChatGPTOAuthStrings.statusAwaitingBrowser
        case .exchanging: ChatGPTOAuthStrings.statusExchanging
        case let .signedIn(tier): Self.signedInMessage(tier: tier)
        case let .failed(failure): failure.message
        }
    }

    static func signedInMessage(tier: String?) -> LocalizedStringResource {
        guard let tier, tier.isEmpty == false else { return ChatGPTOAuthStrings.statusSignedIn }
        return ChatGPTOAuthStrings.statusSignedIn(tier: tier)
    }

    private var state: ConnectorStatusLine.State {
        switch phase {
        case .signedIn: .ready
        case .failed: .failed
        case .exchanging: .checking
        case .signedOut, .awaitingBrowser: .unknown
        }
    }
}

#Preview {
    ChatGPTSignInView(model: ExternalOAuthComposition.previewChatGPTSignInModel())
        .designTokens(.standard)
        .padding()
        .frame(width: 420)
}
