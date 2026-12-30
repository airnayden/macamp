// HeadphoneSheet — filters that even out one model of headphones: a profile from AutoEq, or
// filters set by hand. They work beside the ten faders, never instead of them.
import AudioEngine
import DesignSystem
import SwiftUI
import ViewModels

struct HeadphoneSheet: View {
    let model: ParametricEQViewModel

    @Environment(\.dismiss) private var dismiss
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        MetalSheet(title: SoundStrings.headphonesTitle, message: SoundStrings.headphonesMessage, width: 600) {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text(SoundStrings.headphonesUse)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(tokens.hifi.text.resolve(scheme))
                        .accessibilityHidden(true)
                    Spacer()
                    Toggle(isOn: Binding(
                        get: { model.isParametricActive },
                        set: { model.setMode($0 ? .parametric : .graphic) }
                    )) { Text(SoundStrings.headphonesUse) }
                        .toggleStyle(HiFiSwitchStyle())
                        .accessibilityIdentifier("eq.modeToggle")
                }
                if model.isParametricActive {
                    SettingLine()
                    ScrollView { ParametricEQEditor(model: model) }
                        .scrollBounceBehavior(.basedOnSize)
                        .frame(maxHeight: 420)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        } keys: {
            MetalButton(MacAMPStrings.playerClose) { dismiss() }
                .keyboardShortcut(.cancelAction)
                .accessibilityIdentifier("sound.headphones.close")
        }
    }
}
