// SettingsRows — what the Settings screen is built from: a card with a heading, and the three
// kinds of rows in it.
import DesignSystem
import SwiftUI

struct SettingsPart<Rows: View>: View {
    let title: LocalizedStringResource
    @ViewBuilder let rows: Rows

    init(_ title: LocalizedStringResource, @ViewBuilder rows: () -> Rows) {
        self.title = title
        self.rows = rows()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeading(title).padding(.leading, 4)
            VStack(alignment: .leading, spacing: 12) { rows }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .hiFiCard()
        }
    }
}

struct SettingsLine: View {
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        tokens.hifi.veil.resolve(scheme).opacity(0.12).frame(height: 1)
    }
}

/// What is set, and what that does.
private struct SettingWords: View {
    let title: LocalizedStringResource
    let detail: LocalizedStringResource

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .words(16, .semibold)
                .foregroundStyle(tokens.hifi.text.resolve(scheme))
            Text(detail)
                .words(14)
                .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The words with something as wide as the card below them.
struct StackedSetting<Control: View>: View {
    let title: LocalizedStringResource
    let detail: LocalizedStringResource
    @ViewBuilder let control: Control

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SettingWords(title: title, detail: detail)
            control
        }
    }
}

struct SwitchSetting: View {
    let title: LocalizedStringResource
    let detail: LocalizedStringResource
    @Binding var isOn: Bool

    var body: some View {
        // The style draws the switch alone.
        HStack(spacing: 14) {
            SettingWords(title: title, detail: detail).accessibilityHidden(true)
            Toggle(isOn: $isOn) { Text(title) }
                .toggleStyle(HiFiSwitchStyle())
                .accessibilityHint(Text(detail))
                .fixedSize()
        }
        .frame(minHeight: 44)
    }
}

/// The words with the choice made beside them; a tap opens the others.
struct ChoiceSetting<Value: Hashable, Choices: View>: View {
    let title: LocalizedStringResource
    let detail: LocalizedStringResource
    @Binding var selection: Value
    let chosen: Text
    @ViewBuilder let choices: Choices

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Menu {
            Picker(selection: $selection) { choices } label: { Text(title) }
        } label: {
            HStack(spacing: 12) {
                SettingWords(title: title, detail: detail)
                HStack(spacing: 6) {
                    chosen.words(15.5, .semibold).lineLimit(1)
                    Image(systemName: "chevron.up.chevron.down").font(.system(size: 11, weight: .bold))
                }
                .foregroundStyle(tokens.hifi.gold.resolve(scheme))
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}
