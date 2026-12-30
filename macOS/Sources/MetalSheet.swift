// MetalSheet — the frame of every sheet: brushed metal, a title, what it is about, and the
// keys at the lower right.
import DesignSystem
import SwiftUI

struct MetalSheet<Content: View, Keys: View>: View {
    let title: Text
    var message: Text?
    var width: CGFloat = 440
    /// What the UI tests find the title by.
    var identifier: String?
    @ViewBuilder var content: Content
    @ViewBuilder var keys: Keys

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            title
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(tokens.hifi.text.resolve(scheme))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier(identifier ?? "sheet.title")
            if let message {
                SettingDetail(message).padding(.top, 6)
            }
            content.padding(.top, 16)
            // A `Spacer` among the keys sends the ones before it to the left.
            HStack(spacing: 10) { keys }
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.top, 20)
        }
        .padding(20)
        .frame(width: width, alignment: .leading)
        .background { MetalSurface().ignoresSafeArea() }
    }
}

extension MetalSheet {
    init(
        title: LocalizedStringResource,
        message: LocalizedStringResource? = nil,
        width: CGFloat = 440,
        identifier: String? = nil,
        @ViewBuilder content: () -> Content,
        @ViewBuilder keys: () -> Keys
    ) {
        self.init(
            title: Text(title),
            message: message.map { Text($0) },
            width: width,
            identifier: identifier,
            content: content,
            keys: keys
        )
    }
}

/// A field with its name above it.
struct NamedField<Field: View>: View {
    let name: LocalizedStringResource
    /// What is in it differs from what was there when it was opened.
    var isMarked = false
    @ViewBuilder var field: Field

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 7) {
                Text(name)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                    .lineLimit(1)
                if isMarked { ChangedDot() }
            }
            .accessibilityHidden(true)
            field
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Marks what was changed and not saved yet.
struct ChangedDot: View {
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Circle().fill(tokens.hifi.gold.resolve(scheme)).frame(width: 6, height: 6)
    }
}

/// A line to type in, on black glass.
struct GlassField: View {
    /// What VoiceOver calls it; not shown.
    let name: Text
    @Binding var text: String
    var prompt: Text?
    /// Hides what is typed.
    var isSecret = false
    /// More than one makes room for several lines.
    var lines = 1
    /// Takes the keyboard when the sheet opens.
    var isFirst = false
    let identifier: String
    var onSubmit: () -> Void = {}

    @Environment(\.designTokens) private var tokens
    @FocusState private var isFocused: Bool

    var body: some View {
        field
            .focused($isFocused)
            .onSubmit(onSubmit)
            .accessibilityLabel(name)
            .accessibilityIdentifier(identifier)
            .padding(.vertical, lines > 1 ? 9 : 0)
            .hiFiField(isFocused: isFocused, height: lines > 1 ? nil : 36)
            .contentShape(Rectangle())
            .onTapGesture { isFocused = true }
            .onAppear {
                // A field that has only just been made cannot take the focus yet.
                if isFirst { DispatchQueue.main.async { isFocused = true } }
            }
    }

    /// A field without a prompt would show its label in the place of one.
    private let nothing = Text(verbatim: "")

    private var field: some View {
        Group {
            if isSecret {
                SecureField(text: $text) { nothing }
            } else if lines > 1 {
                TextField(text: $text, axis: .vertical) { nothing }
                    .lineLimit(lines ... lines + 2)
            } else {
                TextField(text: $text) { nothing }
            }
        }
        // The field's own prompt would be as bright as what is typed.
        .overlay(alignment: .topLeading) {
            if text.isEmpty, let prompt {
                prompt
                    .foregroundStyle(tokens.hifi.textSoft.dark.color.opacity(0.72))
                    .lineLimit(1)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }
}
