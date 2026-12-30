import SwiftUI

/// A row of choices in a groove, of which exactly one is raised.
///
/// The system's segmented control cannot wear the metal and the glass, so this stands in
/// for it on the hi-fi screens. VoiceOver reads it as a group of buttons with the current
/// one selected.
public struct HiFiSegments<Value: Hashable>: View {
    public struct Choice: Identifiable {
        public let value: Value
        public let title: LocalizedStringResource
        /// What the UI tests find the button by.
        public let identifier: String

        public init(_ value: Value, _ title: LocalizedStringResource, identifier: String) {
            self.value = value
            self.title = title
            self.identifier = identifier
        }

        public var id: Value {
            value
        }
    }

    private let label: LocalizedStringResource
    private let choices: [Choice]
    private let inset: CGFloat
    private let height: CGFloat
    private let fillsWidth: Bool
    @Binding private var selection: Value

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    /// - Parameters:
    ///   - label: names the group for VoiceOver; not shown.
    ///   - inset: the room beside each choice's words.
    ///   - fillsWidth: shares all the room there is between the choices, evenly where their words allow.
    public init(
        _ label: LocalizedStringResource,
        selection: Binding<Value>,
        choices: [Choice],
        inset: CGFloat = 13,
        height: CGFloat = HiFiControlMetrics.height,
        fillsWidth: Bool = false
    ) {
        self.label = label
        self.choices = choices
        self.inset = inset
        self.height = height
        self.fillsWidth = fillsWidth
        _selection = selection
    }

    public var body: some View {
        let groove = RoundedRectangle(cornerRadius: 9, style: .continuous)
        let row = fillsWidth ? AnyLayout(SharedRow(spacing: 2)) : AnyLayout(HStackLayout(spacing: 2))
        row {
            ForEach(choices) { choice in
                Segment(
                    choice: choice,
                    isOn: choice.value == selection,
                    inset: inset,
                    height: height - 6,
                    fillsWidth: fillsWidth
                ) { selection = choice.value }
            }
        }
        .padding(3)
        .background(tokens.hifi.groove.resolve(scheme), in: groove)
        .overlay { groove.strokeBorder(tokens.hifi.veil.resolve(scheme).opacity(0.13), lineWidth: 1) }
        .fixedSize(horizontal: !fillsWidth, vertical: true)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(label))
    }
}

private struct Segment<Value: Hashable>: View {
    let choice: HiFiSegments<Value>.Choice
    let isOn: Bool
    let inset: CGFloat
    let height: CGFloat
    let fillsWidth: Bool
    let action: () -> Void

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @State private var isHovered = false

    private let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)

    var body: some View {
        Button(action: action) {
            Text(choice.title)
                .font(.system(size: height > HiFiControlMetrics.height ? 14 : 13, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(fillsWidth ? 0.75 : 1)
                .foregroundStyle(ink)
                .padding(.horizontal, inset)
                .frame(maxWidth: fillsWidth ? .infinity : nil)
                .frame(height: height)
                .background { if isOn { raised } }
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityIdentifier(choice.identifier)
    }

    private var ink: Color {
        let colors = tokens.hifi
        if isOn { return colors.gold.resolve(scheme) }
        return (isHovered ? colors.text : colors.textSoft).resolve(scheme)
    }

    private var raised: some View {
        shape
            .fill(LinearGradient(
                colors: [tokens.hifi.choiceTop.resolve(scheme), tokens.hifi.choiceBottom.resolve(scheme)],
                startPoint: .top,
                endPoint: .bottom
            ))
            .overlay(alignment: .top) {
                shape
                    .stroke(Color.white.opacity(scheme == .dark ? 0.14 : 0.8), lineWidth: 1)
                    .mask(alignment: .top) { Rectangle().frame(height: 2) }
            }
            .shadow(color: .black.opacity(scheme == .dark ? 0.7 : 0.25), radius: 1.5, y: 1)
    }
}

#Preview {
    @Previewable @State var selection = 0
    HiFiSegments(DesignSystemStrings.volumeLabel, selection: $selection, choices: [
        .init(0, DesignSystemStrings.volumeLabel, identifier: "one"),
        .init(1, DesignSystemStrings.seekLabel, identifier: "two"),
    ])
    .padding(40)
    .background(HiFiColors.standard.stage.dark.color)
    .preferredColorScheme(.dark)
}
