// SearchScreen — finds songs by title, album or artist while the listener types.
import DesignSystem
import Services
import SwiftUI

struct SearchScreen: View {
    /// Goes up when the tab is tapped while it is open: empties the field and opens the keyboard.
    var popSignal = 0

    @Environment(AppEnvironment.self) private var environment
    @State private var text = ""
    @FocusState private var isTyping: Bool

    var body: some View {
        VStack(spacing: 0) {
            ScreenTitle(MacAMPStrings.searchTitle) { EmptyView() }
            SearchField(text: $text, isFocused: $isTyping)
                .padding(.horizontal, ScreenLayout.edge)
                .padding(.bottom, 8)
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onStage()
        .onChange(of: text) { _, words in environment.search.search(words) }
        .onChange(of: popSignal) {
            text = ""
            isTyping = true
        }
    }

    @ViewBuilder
    private var content: some View {
        let results = environment.search.results
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            NothingHere(
                icon: "magnifyingglass",
                title: MacAMPStrings.searchIdleTitle,
                message: MacAMPStrings.searchIdleMessage
            )
        } else if !results.isEmpty {
            SongList(tracks: results, source: .search, onReachEnd: environment.search.loadMore)
                .scrollDismissesKeyboard(.immediately)
        } else if environment.search.isSearching {
            Waiting()
        } else {
            NothingHere(
                icon: "questionmark",
                title: MacAMPStrings.searchEmptyTitle,
                message: MacAMPStrings.searchEmptyMessage
            )
        }
    }
}

private struct SearchField: View {
    @Binding var text: String
    var isFocused: FocusState<Bool>.Binding

    @Environment(\.designTokens) private var tokens

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(tokens.hifi.textSoft.dark.color)
                .accessibilityHidden(true)
            TextField(text: $text, prompt: prompt) { Text(MacAMPStrings.searchPrompt) }
                .focused(isFocused)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .accessibilityIdentifier("search.field")
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(tokens.hifi.textSoft.dark.color)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.trailing, -11)
                .accessibilityLabel(Text(MacAMPStrings.searchClear))
            }
        }
        .hiFiField(isFocused: isFocused.wrappedValue, height: 46)
        .font(.system(size: 17))
    }

    private var prompt: Text {
        Text(MacAMPStrings.searchPrompt)
            .foregroundStyle(tokens.hifi.textSoft.dark.color.opacity(0.8))
    }
}
