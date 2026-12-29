import DesignSystem
import SwiftUI

/// The field of the search panel and the button that puts the panel away.
struct SearchField: View {
    /// Moves the picked row by so many places.
    let onMove: (Int) -> Void
    let onSubmit: () -> Void

    @Environment(NavigationModel.self) private var nav
    @Environment(\.designTokens) private var tokens
    @FocusState private var isFocused: Bool

    private static let height: CGFloat = 50

    var body: some View {
        @Bindable var nav = nav
        HStack(spacing: 10) {
            HStack(spacing: 14) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(tokens.hifi.textSoft.dark.color)
                    .accessibilityHidden(true)
                TextField(
                    text: $nav.searchText,
                    prompt: Text(SearchStrings.prompt).foregroundStyle(tokens.hifi.textSoft.dark.color)
                ) {
                    Text(SearchStrings.prompt)
                }
                .textFieldStyle(.plain)
                .font(HiFiFont.display(18))
                .foregroundStyle(tokens.hifi.text.dark.color)
                .focused($isFocused)
                .onSubmit(onSubmit)
                .onKeyPress(.downArrow) {
                    onMove(1)
                    return .handled
                }
                .onKeyPress(.upArrow) {
                    onMove(-1)
                    return .handled
                }
                .accessibilityIdentifier("library.searchField")
            }
            .padding(.horizontal, 18)
            .frame(maxWidth: .infinity, minHeight: Self.height, maxHeight: Self.height)
            .contentShape(Rectangle())
            .onTapGesture { isFocused = true }
            .onGlass(cornerRadius: 9)
            Button(action: nav.closeSearch) {
                HStack(spacing: 8) {
                    Image(systemName: "xmark").font(.system(size: 12, weight: .semibold))
                    Text(MacAMPStrings.playerClose)
                }
                .frame(maxHeight: .infinity)
            }
            .buttonStyle(HiFiControlStyle(tone: .outlined))
            // Esc, wherever the focus is.
            .keyboardShortcut(.cancelAction)
            .pointingHandCursor()
            .accessibilityIdentifier("search.close")
        }
        .frame(height: Self.height)
        // At once would do nothing: the field is not in the window yet.
        .onAppear { DispatchQueue.main.async { isFocused = true } }
    }
}
