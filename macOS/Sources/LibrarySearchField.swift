import DesignSystem
import SwiftUI

/// The global library search field at the top of the sidebar. Typing drives the
/// shared `SearchViewModel` (FTS5); the detail pane swaps to search results while
/// the text is non-empty. Clearing it restores the selected destination.
struct LibrarySearchField: View {
    @Binding var text: String
    /// Every new value puts the cursor in the field.
    var focusRequest = 0

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @FocusState private var isFocused: Bool
    @State private var isHovered = false

    var body: some View {
        let soft = tokens.hifi.textSoft.resolve(scheme)
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(soft)
            TextField(text: $text, prompt: Text(MacAMPStrings.searchPrompt).foregroundStyle(soft)) {
                Text(MacAMPStrings.searchPrompt)
            }
            .textFieldStyle(.plain)
            .focused($isFocused)
            .foregroundStyle(tokens.hifi.text.resolve(scheme))
            .accessibilityIdentifier("library.searchField")
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(soft)
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
                .help(Text(MacAMPStrings.searchClear))
                .accessibilityLabel(Text(MacAMPStrings.searchClear))
            }
        }
        .font(.system(size: 13, weight: .medium))
        .padding(.horizontal, 10)
        .hiFiControl(isActive: isFocused, isHovered: isHovered)
        .onHover { isHovered = $0 }
        .onTapGesture { isFocused = true }
        .onChange(of: focusRequest) { _, _ in isFocused = true }
        .onChange(of: text) { _, newValue in
            let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                environment.search.clear()
            } else {
                environment.search.search(trimmed)
            }
        }
    }
}
