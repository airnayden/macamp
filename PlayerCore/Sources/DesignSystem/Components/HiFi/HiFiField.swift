import SwiftUI

public extension View {
    /// A field to type in: black glass with light words, in both appearances, and a gold
    /// outline while it has the focus.
    func hiFiField(isFocused: Bool = false, height: CGFloat? = 36) -> some View {
        modifier(FieldGlass(isFocused: isFocused, height: height))
    }
}

private struct FieldGlass: ViewModifier {
    let isFocused: Bool
    let height: CGFloat?

    @Environment(\.designTokens) private var tokens
    @Environment(\.isEnabled) private var isEnabled

    func body(content: Content) -> some View {
        content
            .textFieldStyle(.plain)
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(tokens.hifi.text.dark.color)
            .padding(.horizontal, 11)
            .frame(height: height)
            .onGlass(cornerRadius: 7)
            .overlay {
                if isFocused {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(tokens.hifi.gold.dark.color, lineWidth: 1.5)
                }
            }
            .opacity(isEnabled ? 1 : 0.5)
    }
}
