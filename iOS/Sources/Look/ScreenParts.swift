// ScreenParts — what the screens have in common: their name at the top with its buttons, and
// what to say when there is nothing to show.
import DesignSystem
import SwiftUI

/// The space between the edge of the screen and what stands on it.
enum ScreenLayout {
    static let edge: CGFloat = 16
    /// A list wider than this is hard to follow from the name to the time.
    static let readable: CGFloat = 900
}

/// The name of a screen, large, with its golden buttons on the right.
struct ScreenTitle<Buttons: View>: View {
    let title: Text
    @ViewBuilder let buttons: Buttons

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    init(_ title: LocalizedStringResource, @ViewBuilder buttons: () -> Buttons) {
        self.title = Text(title)
        self.buttons = buttons()
    }

    var body: some View {
        HStack(spacing: 0) {
            title
                .headingWords(32)
                .foregroundStyle(tokens.hifi.text.resolve(scheme))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 12)
            buttons
                .buttonStyle(GoldIconStyle())
        }
        .padding(.leading, ScreenLayout.edge)
        .padding(.trailing, 6)
        .frame(minHeight: 56)
        .padding(.top, 4)
    }
}

/// A golden symbol, with room for a finger around it.
struct GoldIconStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Face(isPressed: configuration.isPressed) { configuration.label }
    }

    private struct Face<Label: View>: View {
        let isPressed: Bool
        @ViewBuilder let label: Label

        @Environment(\.designTokens) private var tokens
        @Environment(\.colorScheme) private var scheme
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            label
                .labelStyle(.iconOnly)
                .font(.system(size: 19, weight: .medium))
                .foregroundStyle(tokens.hifi.gold.resolve(scheme))
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
                .opacity(isEnabled ? (isPressed ? 0.6 : 1) : 0.4)
        }
    }
}

/// "Shuffle" and "Play", the two ways to start a whole list.
struct PlayKeys: View {
    var isStretched = false
    /// Leaves out the word "Shuffle", for where there is little room.
    var isShort = false
    let onPlay: () -> Void
    let onShuffle: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Button(action: onShuffle) {
                let label = Label { Text(MacAMPStrings.albumShuffle) } icon: { Image(systemName: "shuffle") }
                if isShort { label.labelStyle(.iconOnly) } else { label }
            }
            .buttonStyle(HiFiControlStyle(fillsWidth: isStretched, height: HiFiControlMetrics.touchHeight))
            .accessibilityIdentifier("list.shuffle")
            Button(action: onPlay) {
                Label { Text(MacAMPStrings.albumPlay) } icon: { Image(systemName: "play.fill") }
            }
            .buttonStyle(HiFiControlStyle(
                tone: .primary, fillsWidth: isStretched, height: HiFiControlMetrics.touchHeight
            ))
            .accessibilityIdentifier("list.play")
        }
        // A list would leave out the words.
        .labelStyle(.titleAndIcon)
    }
}

/// How much a list holds, and the keys that play all of it.
struct ListSummary: View {
    let text: String
    let onPlay: () -> Void
    let onShuffle: () -> Void

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ViewThatFits(in: .horizontal) {
            row(isShort: false)
            row(isShort: true)
        }
        .padding(.horizontal, ScreenLayout.edge)
        .padding(.vertical, 6)
    }

    private func row(isShort: Bool) -> some View {
        HStack(spacing: 10) {
            Text(verbatim: text)
                .words(14)
                .foregroundStyle(tokens.hifi.label.resolve(scheme))
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .frame(minWidth: 100, idealWidth: 128, maxWidth: .infinity, alignment: .leading)
            PlayKeys(isShort: isShort, onPlay: onPlay, onShuffle: onShuffle)
                .fixedSize()
        }
    }
}

/// Says that there is nothing here, and what to do about it.
struct NothingHere: View {
    struct Way {
        let title: LocalizedStringResource
        let action: () -> Void
    }

    let icon: String
    let title: LocalizedStringResource
    let message: LocalizedStringResource
    var way: Way?

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 34, weight: .medium))
                .foregroundStyle(tokens.hifi.gold.resolve(scheme))
                .padding(.bottom, 6)
                .accessibilityHidden(true)
            Text(title)
                .headingWords(20)
                .foregroundStyle(tokens.hifi.text.resolve(scheme))
            Text(message)
                .words(15)
                .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                .fixedSize(horizontal: false, vertical: true)
            if let way {
                Button(action: way.action) { Text(way.title) }
                    .buttonStyle(HiFiControlStyle(tone: .primary, height: HiFiControlMetrics.touchHeight))
                    .padding(.top, 10)
            }
        }
        .multilineTextAlignment(.center)
        .padding(24)
        .frame(maxWidth: 380)
        .hiFiCard()
        .padding(ScreenLayout.edge)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Turns while something is being read.
struct Waiting: View {
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ProgressView()
            .controlSize(.large)
            .tint(tokens.hifi.gold.resolve(scheme))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

extension View {
    /// A row of a system list that is nothing but its contents.
    func bareRow() -> some View {
        listRowInsets(EdgeInsets())
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
    }

    /// A plain list on the artwork.
    func bareList() -> some View {
        listStyle(.plain)
            .scrollContentBackground(.hidden)
            .environment(\.defaultMinListRowHeight, 1)
            .contentMargins(.bottom, 16, for: .scrollContent)
    }
}
