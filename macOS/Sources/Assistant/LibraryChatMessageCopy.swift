// LibraryChatMessageCopy — taking a message out of the conversation.
//
// ── THE STRING IS THE MESSAGE, NOT WHAT THE ROW DREW ─────────────────────────
//
// An answer is drawn through `styled(_:)`, and a bubble speaks a DIFFERENT string
// again: `spoken(_:_:)` prefixes the role ("You: …"), which is chrome for VoiceOver
// and must never reach the pasteboard. `copyText(for:)` therefore reads the model, not
// the view — the same reason `LibraryChatSuggestionList.copyText(for:)` returns the
// row's URL rather than the display name beside it.
//
// Nothing here trims, collapses, normalizes or truncates. What a listener typed and
// what an assistant answered are copied character for character, so a multi-line
// answer pastes as the lines it had and a decomposed Hangul stays decomposed.
//
// ── SPLIT FROM THE WRITE SO THE CONTRACT IS ASSERTABLE ───────────────────────
//
// `copy(_:)` is the only line that touches `NSPasteboard`, and it holds no decision.
// Everything worth pinning is in the pure half above it, which
// `LibraryChatMessageCopyTests` drives without clobbering the developer's clipboard.
// This is the shape `LibraryChatSuggestionList` established for "Copy Link".
//
// ── WHICH ROWS GET THE ACTION, AND WHERE THAT IS ENFORCED ───────────────────
//
// Only the two message BUBBLES, and the gate is structural rather than a second
// runtime branch: `assistantBubble` is built only inside the row's own
// `if !message.text.isEmpty`, and a `.listener` row is minted from a trimmed, non-empty
// send. A failed turn draws a banner and a pure-tool-calling turn draws only its
// activity rows — neither builds a bubble, so neither can offer a menu item that would
// put an empty string on the pasteboard. `canCopy(_:)` NAMES that rule so it is
// assertable, which is what keeps a future row from being given the affordance blindly.
//
// The context-menu `Button` takes no `.help` and no `.pointingHandCursor()` — an
// `NSMenu` row never receives `.onHover`, and its visible label already names the
// action. That is the same exemption the "Copy Link" item takes.
//
// ── THE THIRD AFFORDANCE: A BUTTON ───────────────────────────────────────────
//
// Selection and the menu each cost something to discover — a drag, or a right-click
// on a surface that gives no sign it has a menu. The button is the one-click path. An
// answer has it at its foot all the time (`LibraryChatMessageRow.copyKey`); a question has
// no foot, so its button comes with the pointer. All of them read the SAME `canCopy(_:)`,
// so the affordances cannot disagree about which rows are copyable.
//
// Two shapes of the one that comes with the pointer are load-bearing:
//
// 1. It is attached ABOVE the bubble's `.accessibilityElement(children: .combine)`.
//    Combined children are gone, so a button added underneath that modifier would be
//    folded into the bubble's label instead of staying its own element.
// 2. It is revealed by a plain opacity toggle, never by insertion, so the bubble cannot
//    reflow under the pointer. Hit-testing follows the same flag, because an
//    invisible-but-live button would swallow the text selection at that corner.
import AppKit
import DesignSystem
import SwiftUI
import ViewModels

// MARK: - What lands on the pasteboard

extension LibraryChatMessageRow {
    /// Exactly what "Copy" writes: the message's own text, character for character.
    static func copyText(for message: LibraryChatMessage) -> String {
        message.text
    }

    /// Whether this row has words worth a Copy action. See this file's header.
    static func canCopy(_ message: LibraryChatMessage) -> Bool {
        !message.text.isEmpty
    }

    static func copy(_ message: LibraryChatMessage) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(copyText(for: message), forType: .string)
    }
}

// MARK: - What is drawn

extension LibraryChatMessageRow {
    static let wordSize: CGFloat = 14.5

    /// An answer's words, with `**this**` in bold rather than between asterisks.
    ///
    /// Only that one mark. Names have asterisks and underscores of their own (*NSYNC,
    /// M*A*S*H), and a link would hide the address behind words the model has chosen.
    static func styled(_ text: String) -> AttributedString {
        var words = AttributedString()
        var rest = text[...]
        while let match = rest.firstMatch(of: /\*\*([^\s*](?:[^\n]*?[^\s*])??)\*\*/) {
            words += AttributedString(rest[..<match.range.lowerBound])
            var bold = AttributedString(match.output.1)
            bold.inlinePresentationIntent = .stronglyEmphasized
            // The words around it are not regular either, so the mark alone would not show.
            bold.font = .system(size: wordSize, weight: .bold)
            words += bold
            rest = rest[match.range.upperBound...]
        }
        return words + AttributedString(rest)
    }
}

// MARK: - Identifiers

extension LibraryChatMessageRow {
    /// The bubble's own identifier, keyed off the role's wire name so the two sides of
    /// the transcript stay `assistant.chat.listener.<n>` and `assistant.chat.assistant.<n>`.
    static func bubbleIdentifier(role: LibraryChatMessage.Role, index: Int) -> String {
        "assistant.chat.\(role.rawValue).\(index)"
    }

    /// The Copy item's identifier, DERIVED from the bubble's rather than spelled again,
    /// so a renamed bubble can never leave the menu item pointing at nothing.
    static func copyIdentifier(role: LibraryChatMessage.Role, index: Int) -> String {
        "\(bubbleIdentifier(role: role, index: index)).copy"
    }

    /// The hover button's identifier, derived the same way and for the same reason.
    static func copyButtonIdentifier(role: LibraryChatMessage.Role, index: Int) -> String {
        "\(bubbleIdentifier(role: role, index: index)).copyButton"
    }
}

// MARK: - The hover button's own decisions

extension LibraryChatMessageRow {
    /// The glyph on the button and the icon on its toast, declared once so the
    /// confirmation cannot drift from the control that raised it.
    static let copyButtonSymbol = "doc.on.doc"

    /// Whether the button is on screen and clickable: the pointer is over the
    /// bubble, AND the bubble has words. The second half is `canCopy(_:)` itself,
    /// not a second rule, so no hover can reveal a button on a textless row.
    static func showsCopyButton(_ message: LibraryChatMessage, isHovering: Bool) -> Bool {
        isHovering && canCopy(message)
    }

    /// The confirmation the button raises once the text is on the pasteboard.
    ///
    /// Split from ``copy(_:)`` for the reason the whole file is split: what the
    /// listener is told is then assertable without writing to their clipboard.
    static func announceCopied(on toast: ToastManager) {
        toast.show(text: String(localized: LibraryChatStrings.copiedToast), icon: copyButtonSymbol)
    }
}

// MARK: - The affordances a bubble carries

extension View {
    /// Selection and a context-menu Copy for one transcript message, and for a question
    /// a Copy button that comes with the pointer.
    ///
    /// They answer different listeners: `.textSelection(.enabled)` is
    /// the platform-native path (drag, then ⌘C, and part of a message rather than all
    /// of it), the menu is the discoverable one, and the button is the one-click one.
    /// None fights the row — a bubble carries no tap gesture and no other menu, and
    /// scrolling the transcript is a wheel event, not a drag.
    func chatMessageCopyAffordances(for message: LibraryChatMessage, index: Int) -> some View {
        modifier(ChatMessageCopyAffordances(message: message, index: index))
    }
}

private struct ChatMessageCopyAffordances: ViewModifier {
    let message: LibraryChatMessage
    let index: Int

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @State private var isHovering = false

    func body(content: Content) -> some View {
        content
            .textSelection(.enabled)
            .overlay(alignment: .topTrailing) { if message.role == .listener { copyButton } }
            .contextMenu { copyMenuItem }
            .onHover { isHovering = $0 }
    }
}

// MARK: - The two Copy controls

private extension ChatMessageCopyAffordances {
    var isRevealed: Bool {
        LibraryChatMessageRow.showsCopyButton(message, isHovering: isHovering)
    }

    var copyMenuItem: some View {
        Button {
            LibraryChatMessageRow.copy(message)
        } label: {
            Text(LibraryChatStrings.copyMessage)
        }
        .accessibilityIdentifier(
            LibraryChatMessageRow.copyIdentifier(role: message.role, index: index)
        )
    }

    @ViewBuilder
    var copyButton: some View {
        if LibraryChatMessageRow.canCopy(message) {
            Button {
                LibraryChatMessageRow.copy(message)
                LibraryChatMessageRow.announceCopied(on: environment.toast)
            } label: {
                Image(systemName: LibraryChatMessageRow.copyButtonSymbol)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(tokens.hifi.text.resolve(scheme))
                    .frame(width: 24, height: 24)
                    .background(tokens.hifi.panel.resolve(scheme), in: Circle())
                    .overlay { Circle().strokeBorder(tokens.hifi.veil.resolve(scheme).opacity(0.3), lineWidth: 1) }
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
            .help(Text(LibraryChatStrings.copyMessageHelp))
            .accessibilityLabel(Text(LibraryChatStrings.copyMessage))
            .accessibilityIdentifier(
                LibraryChatMessageRow.copyButtonIdentifier(role: message.role, index: index)
            )
            .offset(x: 9, y: -9)
            .opacity(isRevealed ? 1 : 0)
            .allowsHitTesting(isRevealed)
        }
    }
}
