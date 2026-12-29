// ScreenHeader — the top of every screen: its name, a line about it, and its controls.
//
// One row at every window width. Whatever does not fit gives way in a fixed order: the
// line about the screen goes first, then the buttons drop their words and keep their
// icons, and only then is the name itself cut short.
import DesignSystem
import SwiftUI

struct ScreenHeader<Field: View, Buttons: View>: View {
    let title: String
    var detail: String?
    /// What to say when the whole line does not fit.
    var shortDetail: String?
    /// Kept outside the part that is laid out twice, so typing survives a resize.
    @ViewBuilder var field: Field
    @ViewBuilder var buttons: Buttons

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 10) {
            Text(verbatim: title)
                .font(.system(size: 30, weight: .semibold))
                .tracking(-0.5)
                .foregroundStyle(tokens.hifi.text.resolve(scheme))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .shadow(color: wordShadow, radius: 2, y: 1)
                .layoutPriority(2)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("screen.title")
                .allowsHitTesting(false)
            ViewThatFits(in: .horizontal) {
                if let detail { line(detail) }
                if let shortDetail { line(shortDetail) }
                Color.clear.frame(width: 0, height: 1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .allowsHitTesting(false)
            field
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { buttons }
                HStack(spacing: 8) { buttons }
                    .environment(\.showsControlWords, false)
            }
            .layoutPriority(1)
        }
        .padding(.leading, ScreenMetrics.inset + 10)
        .padding(.trailing, ScreenMetrics.inset + 6)
        .padding(.top, 18)
        .padding(.bottom, 12)
        .background { WindowHandle() }
    }

    private func line(_ text: String) -> some View {
        Text(verbatim: text)
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
            .lineLimit(1)
            .fixedSize()
            .shadow(color: wordShadow, radius: 2, y: 1)
            .padding(.leading, 2)
            .padding(.top, 9)
    }

    /// The name stands on the open artwork, so at night it brings its own edge.
    private var wordShadow: Color {
        scheme == .dark ? tokens.hifi.stage.dark.color.opacity(0.85) : .clear
    }
}

/// The header moves the window, as a title bar would: its words let the pointer through to
/// this, its buttons do not. The system does that by itself only for the narrow strip its
/// three buttons sit in.
struct WindowHandle: View {
    var body: some View {
        if #available(macOS 15.0, *) {
            Color.clear
                .contentShape(Rectangle())
                .gesture(WindowDragGesture())
                .allowsWindowActivationEvents(true)
                .accessibilityHidden(true)
        }
    }
}

enum ScreenMetrics {
    /// Between the panes and a list.
    static let inset: CGFloat = 16
}

extension EnvironmentValues {
    /// Whether a header has room for the words on its buttons.
    @Entry var showsControlWords = true
}

/// A header button: an icon, and its name while there is room for it.
struct HeaderButton: View {
    let icon: String
    let title: LocalizedStringResource
    var tone: HiFiControlStyle.Tone = .outlined
    /// Never shows the name, only says it in the tooltip.
    var isIconOnly = false
    let action: () -> Void

    @Environment(\.showsControlWords) private var showsWords

    var body: some View {
        let hidesWords = isIconOnly || !showsWords
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: icon)
                    .font(.system(size: tone == .primary ? 11 : 13, weight: .semibold))
                if !hidesWords { Text(title) }
            }
        }
        .buttonStyle(HiFiControlStyle(tone: tone, isIconOnly: hidesWords))
        .help(Text(title))
        .accessibilityLabel(Text(title))
        .pointingHandCursor()
    }
}

/// The field that narrows the list on screen, and nothing else.
struct HeaderFilterField: View {
    let prompt: LocalizedStringResource
    /// What the UI tests find the field by.
    var identifier = "library.filterTracks"
    @Binding var text: String

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @FocusState private var isFocused: Bool
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
            TextField(text: $text, prompt: Text(prompt).foregroundStyle(tokens.hifi.textSoft.resolve(scheme))) {
                Text(prompt)
            }
            .textFieldStyle(.plain)
            .focused($isFocused)
            .foregroundStyle(tokens.hifi.text.resolve(scheme))
            .accessibilityLabel(Text(prompt))
            .accessibilityIdentifier(identifier)
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                }
                .buttonStyle(.plain)
                .help(Text(MacAMPStrings.helpClearSearch))
                .accessibilityLabel(Text(MacAMPStrings.helpClearSearch))
                .pointingHandCursor()
            }
        }
        .font(.system(size: 13, weight: .medium))
        .padding(.horizontal, 11)
        .frame(width: 154)
        .hiFiControl(isActive: isFocused, isHovered: isHovered)
        .onHover { isHovered = $0 }
        .onTapGesture { isFocused = true }
    }
}
