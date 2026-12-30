// SettingsKit — what the pages of the Settings screen are made of: rows with the words on
// the left and one control on the right (the controls are in `SettingsControls`).
import DesignSystem
import SwiftUI

extension EnvironmentValues {
    /// The settings that "Find a setting" found, or `nil` while nothing is looked for. Rows
    /// that are not among them leave.
    @Entry var foundSettings: Set<Setting>?
}

/// One setting. The control moves under the words when there is no room beside them.
struct SettingRow<Control: View, Below: View>: View {
    let setting: Setting
    /// Says how things stand, in place of what the setting does.
    var state: Text?
    @ViewBuilder var control: Control
    /// What belongs to the setting but needs the whole width.
    @ViewBuilder var below: Below

    @Environment(\.foundSettings) private var found

    var body: some View {
        if found?.contains(setting) ?? true {
            VStack(alignment: .leading, spacing: 10) {
                BesideOrBelow {
                    SettingWords(title: setting.title, detail: state ?? setting.detail.map { Text($0) })
                    control
                }
                below
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 13)
            .overlay(alignment: .top) { SettingLine() }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("setting.\(setting.id)")
            .id(setting.id)
        }
    }
}

extension SettingRow where Below == EmptyView {
    init(_ setting: Setting, state: Text? = nil, @ViewBuilder control: () -> Control) {
        self.init(setting: setting, state: state, control: control) { EmptyView() }
    }
}

extension SettingRow {
    init(
        _ setting: Setting,
        state: Text? = nil,
        @ViewBuilder control: () -> Control,
        @ViewBuilder below: () -> Below
    ) {
        self.init(setting: setting, state: state, control: control, below: below)
    }
}

/// A setting that is either on or off.
struct SettingSwitch<Below: View>: View {
    let setting: Setting
    var state: Text?
    @Binding var isOn: Bool
    /// What the UI tests find the switch by.
    var identifier: String?
    @ViewBuilder var below: Below

    var body: some View {
        SettingRow(setting, state: state) {
            Toggle(isOn: $isOn) { Text(setting.title) }
                .toggleStyle(HiFiSwitchStyle())
                .pointingHandCursor()
                .accessibilityIdentifier(identifier ?? "setting.\(setting.id).switch")
        } below: {
            below
        }
    }
}

extension SettingSwitch where Below == EmptyView {
    init(_ setting: Setting, isOn: Binding<Bool>, identifier: String? = nil) {
        self.init(setting: setting, isOn: isOn, identifier: identifier) { EmptyView() }
    }
}

struct SettingWords: View {
    let title: LocalizedStringResource
    var detail: Text?

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(tokens.hifi.text.resolve(scheme))
            if let detail { SettingDetail(detail) }
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }
}

struct SettingDetail: View {
    let text: Text

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    init(_ text: Text) {
        self.text = text
    }

    init(_ text: LocalizedStringResource) {
        self.text = Text(text)
    }

    var body: some View {
        text
            .font(.system(size: 12.5, weight: .medium))
            .lineSpacing(1.5)
            .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Between two settings.
struct SettingLine: View {
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        tokens.hifi.veil.resolve(scheme).opacity(0.17).frame(height: 1)
    }
}

/// Something the listener should know about the setting above it.
struct SettingNotice: View {
    enum Kind { case info, warning }

    let kind: Kind
    let text: Text

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            Image(systemName: kind == .info ? "info.circle" : "exclamationmark.triangle.fill")
                .foregroundStyle((kind == .info ? tokens.hifi.textSoft : tokens.hifi.gold).resolve(scheme))
            text
                .foregroundStyle((kind == .info ? tokens.hifi.textSoft : tokens.hifi.text).resolve(scheme))
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.system(size: 12.5, weight: .medium))
        .accessibilityElement(children: .combine)
    }
}

/// A name and a value that can only be read.
struct SettingFact<Value: View>: View {
    let title: LocalizedStringResource
    @ViewBuilder var value: Value

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(title)
                .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
            Spacer(minLength: 0)
            value
                .foregroundStyle(tokens.hifi.text.resolve(scheme))
        }
        .font(.system(size: 12.5, weight: .medium))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Layout

/// Two views in a row, the second at the far end; the second goes below the first when the
/// first would be left with too little room to read.
struct BesideOrBelow: Layout {
    /// The least the words may have.
    static let words: CGFloat = 210
    private static let gap: CGFloat = 16
    private static let lineGap: CGFloat = 10

    private struct Places {
        var words = CGRect.zero
        var control = CGRect.zero
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
        let width = proposal.width ?? 480
        let places = places(width: width, subviews)
        return CGSize(width: width, height: places.words.union(places.control).maxY)
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        let places = places(width: bounds.width, subviews)
        for (subview, place) in zip(subviews, [places.words, places.control]) {
            subview.place(
                at: CGPoint(x: bounds.minX + place.minX, y: bounds.minY + place.minY),
                proposal: ProposedViewSize(place.size)
            )
        }
    }

    private func places(width: CGFloat, _ subviews: Subviews) -> Places {
        guard let words = subviews.first else { return Places() }
        guard subviews.count > 1 else {
            return Places(words: CGRect(origin: .zero, size: words.sizeThatFits(ProposedViewSize(
                width: width, height: nil
            ))))
        }
        let control = subviews[1].sizeThatFits(.unspecified)
        let isBeside = Self.fitsBeside(width: width, control: control.width)
        let room = isBeside && control.width > 0 ? width - control.width - Self.gap : width
        let text = words.sizeThatFits(ProposedViewSize(width: room, height: nil))
        guard isBeside else {
            let below = subviews[1].sizeThatFits(ProposedViewSize(width: width, height: nil))
            return Places(
                words: CGRect(origin: .zero, size: text),
                control: CGRect(origin: CGPoint(x: 0, y: text.height + Self.lineGap), size: below)
            )
        }
        let height = max(text.height, control.height)
        return Places(
            words: CGRect(origin: CGPoint(x: 0, y: (height - text.height) / 2), size: text),
            control: CGRect(
                origin: CGPoint(x: width - control.width, y: (height - control.height) / 2), size: control
            )
        )
    }

    static func fitsBeside(width: CGFloat, control: CGFloat) -> Bool {
        width - control - gap >= words
    }
}
