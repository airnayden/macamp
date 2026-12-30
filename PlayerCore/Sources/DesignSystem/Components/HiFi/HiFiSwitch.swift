import SwiftUI

/// A rocker switch: a black well with a square lamp in it that slides over and lights up
/// in the cover's colour.
///
/// Only the switch is drawn; the toggle's label stands beside it on the screen and is what
/// VoiceOver reads.
public struct HiFiSwitchStyle: ToggleStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        Rocker(isOn: configuration.$isOn)
            .accessibilityRepresentation { SpokenToggle(configuration: configuration) }
    }
}

private struct Rocker: View {
    @Binding var isOn: Bool

    @Environment(\.designTokens) private var tokens
    @Environment(\.coverGlow) private var glow
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button { isOn.toggle() } label: {
            knob
                .shadow(color: isOn ? glow.high.color.opacity(0.55) : .clear, radius: 5)
                .frame(width: 20, height: 20)
                .padding(3)
                .frame(width: 46, height: 26, alignment: isOn ? .trailing : .leading)
                .background { if tokens.look == .tube { tubeWell } else { well } }
                .contentShape(Rectangle())
                .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: isOn)
        }
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1 : 0.45)
    }

    @ViewBuilder
    private var knob: some View {
        if tokens.look == .tube {
            Circle().fill(RadialGradient(
                colors: [ColorValue(hex: 0xFFF9EA).color, ColorValue(hex: 0xD9BC88).color, Brass.dark.color],
                center: UnitPoint(x: 0.36, y: 0.3),
                startRadius: 0,
                endRadius: 15
            ))
        } else {
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(isOn ? glow.high.color : ColorValue(hex: 0x7C7082).color)
        }
    }

    private var tubeWell: some View {
        let shape = RoundedRectangle(cornerRadius: 13, style: .continuous)
        return shape
            .fill(tokens.hifi.glass.color.shadow(.inner(color: .black, radius: 3, y: 1)))
            .overlay { if isOn { shape.fill(glow.high.color.opacity(0.22)) } }
            .overlay { shape.strokeBorder(Brass.middle.color, lineWidth: 1.5) }
    }

    private var well: some View {
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        return shape
            .fill(tokens.hifi.glass.color.shadow(.inner(color: .black, radius: 3, y: 1)))
            .overlay {
                shape.strokeBorder(
                    LinearGradient(
                        stops: [
                            Gradient.Stop(color: tokens.hifi.glassBorder.color, location: 0.75),
                            Gradient.Stop(color: tokens.hifi.glassLip.color, location: 1),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1
                )
            }
    }
}

/// A small square that is filled with gold once it is ticked, its words beside it.
public struct HiFiCheckboxStyle: ToggleStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        Checkbox(isOn: configuration.$isOn) { configuration.label }
            .accessibilityRepresentation { SpokenToggle(configuration: configuration) }
    }
}

private struct Checkbox<Label: View>: View {
    @Binding var isOn: Bool
    @ViewBuilder let label: Label

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button { isOn.toggle() } label: {
            HStack(alignment: .top, spacing: 11) {
                box
                label
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1 : 0.45)
    }

    private var box: some View {
        let shape = RoundedRectangle(cornerRadius: 4, style: .continuous)
        let gold = tokens.hifi.gold.resolve(scheme)
        return shape
            .fill(isOn ? gold : tokens.hifi.panel.resolve(scheme).opacity(0.6))
            .overlay {
                shape.strokeBorder(isOn ? gold : tokens.hifi.veil.resolve(scheme).opacity(0.62), lineWidth: 1.5)
            }
            .overlay {
                if isOn {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .black))
                        .foregroundStyle(tokens.hifi.panel.resolve(scheme))
                }
            }
            .frame(width: 17, height: 17)
    }
}

/// What assistive technology finds in place of the two above.
///
/// A tick box on the Mac: the system's switch would stand there without a name, and in the
/// wrong place. The style has to be named, or the toggle would take the one it stands for and
/// never end.
private struct SpokenToggle: View {
    let configuration: ToggleStyleConfiguration

    var body: some View {
        let toggle = Toggle(isOn: configuration.$isOn) { configuration.label }
        #if os(macOS)
            toggle.toggleStyle(.checkbox)
        #else
            toggle.toggleStyle(.switch)
        #endif
    }
}

#Preview("Switches") {
    @Previewable @State var isOn = true
    VStack(alignment: .leading, spacing: 20) {
        Toggle(isOn: $isOn) { Text(DesignSystemStrings.volumeLabel) }.toggleStyle(HiFiSwitchStyle())
        Toggle(isOn: $isOn) { Text(DesignSystemStrings.volumeLabel) }.toggleStyle(HiFiCheckboxStyle())
    }
    .padding(40)
    .background { MetalSurface() }
    .preferredColorScheme(.dark)
}
