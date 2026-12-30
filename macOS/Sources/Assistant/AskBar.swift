// AskBar — the metal bar at the bottom of the assistant: a black field, the golden key, and
// who answers.
//
// Whatever there is to say about the last request stands ABOVE the field, so the bar grows
// upwards and the field that is about to be typed into again never moves.
import DesignSystem
import Persistence
import Services
import SwiftUI
import ViewModels

struct AskBar<Notices: View>: View {
    @Binding var text: String
    let prompt: LocalizedStringResource
    let isBusy: Bool
    /// `nil` while nobody but MacAMP itself answers.
    let answeredBy: LocalizedStringResource?
    /// Called with every letter: somebody who has started typing will ask in a moment.
    let onType: () -> Void
    let onAsk: () -> Void
    @ViewBuilder var notices: Notices

    @Environment(NavigationModel.self) private var nav
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @Environment(\.coverGlow) private var glow
    @FocusState private var isFocused: Bool

    private static var height: CGFloat {
        42
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            notices.padding(.horizontal, 4)
            HStack(spacing: 8) {
                field
                key
            }
            HStack(spacing: 5) {
                if let answeredBy {
                    Text(answeredBy)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(tokens.hifi.label.resolve(scheme))
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .accessibilityIdentifier("assistant.answeredBy")
                }
                LinkButton(title: answeredBy == nil ? AssistantScreenStrings.changeHelp : AssistantScreenStrings
                    .change)
                {
                    nav.openSettings(.intelligence)
                }
                .fixedSize()
                .help(Text(AssistantScreenStrings.changeHelp))
                .accessibilityIdentifier("assistant.change")
            }
            .padding(.horizontal, 4)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .metalCase()
        .padding(.horizontal, ScreenMetrics.inset + 8)
        .padding(.top, 10)
        .padding(.bottom, 14)
    }

    private var field: some View {
        HStack(spacing: 11) {
            Image(systemName: LibrarySection.assistant.systemImage)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(glow.low.color)
                .accessibilityHidden(true)
            TextField(text: $text) { EmptyView() }
                .labelsHidden()
                .textFieldStyle(.plain)
                .font(HiFiFont.display(17))
                .foregroundStyle(tokens.hifi.text.dark.color)
                .focused($isFocused)
                .overlay(alignment: .leading) {
                    if text.isEmpty {
                        Text(prompt)
                            .font(HiFiFont.display(17))
                            .foregroundStyle(tokens.hifi.label.dark.color)
                            .lineLimit(1)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
                .onSubmit(onAsk)
                .onChange(of: text) { _, _ in onType() }
                .accessibilityLabel(Text(AssistantPaneStrings.promptLabel))
                .accessibilityIdentifier("assistant.promptField")
        }
        .padding(.horizontal, 13)
        .frame(height: Self.height)
        .onGlass()
        .overlay {
            if isFocused {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(tokens.hifi.gold.dark.color.opacity(0.8), lineWidth: 1)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { isFocused = true }
    }

    private var key: some View {
        let canAsk = !isBusy && Self.isWorthAsking(text)
        return Button(action: onAsk) {
            Text(AssistantPaneStrings.submit).padding(.horizontal, 6)
        }
        .buttonStyle(HiFiControlStyle(tone: .primary, height: Self.height))
        .disabled(!canAsk)
        .pointingHandCursor()
        .help(Text(AssistantPaneStrings.submitHelp))
        .accessibilityIdentifier("assistant.submitButton")
    }

    static func isWorthAsking(_ text: String) -> Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

/// Examples of what to ask. One click sends the words as they stand.
struct AssistantChips: View {
    let profileId: Int64
    let isEnabled: Bool
    let onAsk: (String) -> Void

    @Environment(AppEnvironment.self) private var environment
    @State private var favouriteArtist: String?

    var body: some View {
        // Fewer where the window is narrow, rather than a second row over the artwork.
        ViewThatFits(in: .horizontal) {
            ForEach((1 ... examples.count).reversed(), id: \.self) { count in
                HStack(spacing: 8) {
                    ForEach(examples.prefix(count), id: \.self) { words in
                        Button { onAsk(words) } label: { Text(verbatim: words) }
                            .buttonStyle(HiFiControlStyle())
                            .pointingHandCursor()
                    }
                }
            }
        }
        .disabled(!isEnabled)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, ScreenMetrics.inset + 8)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("assistant.examples")
        .task(id: profileId) { await findArtist() }
    }

    private var examples: [String] {
        [
            AssistantScreenStrings.chipLoud,
            AssistantScreenStrings.chipMost,
            favouriteArtist.map(AssistantScreenStrings.chipMore),
            AssistantScreenStrings.chipTwice,
        ]
        .compactMap { $0.map { String(localized: $0) } }
    }

    private func findArtist() async {
        let songs = await (try? TrackRepository(environment.database).topPlayedTracks(profileId: profileId, limit: 50))
        favouriteArtist = Self.mostFrequentArtist(in: (songs ?? []).map(\.track))
    }

    /// Whose name stands on most of these songs; of several, the one that comes first.
    static func mostFrequentArtist(in songs: [TrackRecord]) -> String? {
        var counts: [String: (count: Int, place: Int)] = [:]
        for (place, song) in songs.enumerated() {
            guard let name = song.artistName, !name.isEmpty else { continue }
            counts[name] = ((counts[name]?.count ?? 0) + 1, counts[name]?.place ?? place)
        }
        return counts.max { ($0.value.count, -$0.value.place) < ($1.value.count, -$1.value.place) }?.key
    }
}
