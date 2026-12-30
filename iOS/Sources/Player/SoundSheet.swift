// SoundSheet — the equalizer as a board of ten faders, and how loud one song is beside another.
import AudioEngine
import DesignSystem
import Services
import SwiftUI
import ViewModels

struct SoundSheet: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(spacing: 0) {
            SheetHead(title: NowPlayingStrings.sound) {
                if environment.equalizer.preamp != 0 {
                    HStack(spacing: 5) {
                        Text(MacAMPStrings.eqPreamp)
                        Text(verbatim: preamp).monospacedDigit()
                    }
                    .words(14)
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                    .accessibilityElement(children: .combine)
                }
                Button { environment.equalizer.reset() } label: { Image(systemName: "arrow.counterclockwise") }
                    .buttonStyle(GoldIconStyle())
                    .accessibilityLabel(Text(MacAMPStrings.eqReset))
                    .accessibilityIdentifier("sound.reset")
            }
            ScrollView {
                VStack(spacing: 14) {
                    VStack(spacing: 12) {
                        PresetKeys()
                        FaderBoard()
                    }
                    .padding(12)
                    .metalCase()
                    loudness
                }
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 12)
                .padding(.bottom, 24)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .onStage()
        .task { environment.equalizer.loadPresets() }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("sound")
    }

    private var preamp: String {
        let value = Double(environment.equalizer.preamp)
        return value.formatted(.number.precision(.fractionLength(0 ... 1)).sign(strategy: .always())) + " dB"
    }

    private var loudness: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(NowPlayingStrings.evenLoudness)
                    .words(16, .semibold)
                    .foregroundStyle(tokens.hifi.text.resolve(scheme))
                Text(MacAMPStrings.settingsPlaybackFooter)
                    .words(14)
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                    .fixedSize(horizontal: false, vertical: true)
            }
            LoudnessSwitch()
        }
        .padding(14)
        .hiFiCard()
    }
}

/// ReplayGain: off, song by song, or album by album.
struct LoudnessSwitch: View {
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        HiFiSegments(
            MacAMPStrings.replayGain,
            selection: Binding(
                get: { environment.equalizer.replayGainMode },
                set: { environment.equalizer.setReplayGainMode($0) }
            ),
            choices: ReplayGainMode.allCases.map {
                .init($0, MacAMPStrings.replayGainName($0), identifier: "sound.loudness.\($0)")
            },
            inset: 6,
            height: 46,
            fillsWidth: true
        )
    }
}

/// The presets asked for most as keys, the others and the saved ones in a menu.
private struct PresetKeys: View {
    @Environment(AppEnvironment.self) private var environment

    private static let first = ["Flat", "Rock", "Vocal"]

    var body: some View {
        let model = environment.equalizer
        let names = model.presets.map(\.name)
        let keys = Self.first.filter(names.contains)
        let others = names.filter { !keys.contains($0) }
        HStack(spacing: 7) {
            ForEach(keys, id: \.self) { name in
                Button { model.applyPreset(named: name) } label: {
                    words(Text(verbatim: name), isLit: model.selectedPresetName == name)
                }
                .buttonStyle(HiFiKeyStyle(height: 44))
                .accessibilityAddTraits(model.selectedPresetName == name ? .isSelected : [])
                .accessibilityIdentifier("sound.preset.\(name)")
            }
            Menu {
                ForEach(others, id: \.self) { name in
                    Toggle(isOn: Binding(
                        get: { model.selectedPresetName == name },
                        set: { _ in model.applyPreset(named: name) }
                    )) { Text(verbatim: name) }
                }
            } label: {
                let chosen = model.selectedPresetName.flatMap { others.contains($0) ? $0 : nil }
                words(chosen.map { Text(verbatim: $0) } ?? Text(NowPlayingStrings.more), isLit: chosen != nil)
            }
            .menuStyle(.button)
            .buttonStyle(HiFiKeyStyle(height: 44))
            .accessibilityLabel(Text(MacAMPStrings.eqPreset))
            .accessibilityIdentifier("sound.presets")
        }
    }

    private func words(_ text: Text, isLit: Bool) -> some View {
        HStack(spacing: 7) {
            HiFiLamp(isOn: isLit, size: 6)
            text
                .font(.system(size: 14.5, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity)
    }
}

/// The ten faders with their gains above and their bands below: behind glass, or on the lit
/// dial of the tube look.
private struct FaderBoard: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.verticalSizeClass) private var height

    private static let range = -12.0 ... 12.0

    var body: some View {
        if tokens.look == .tube {
            FaderRows(range: Self.range, height: faderHeight)
                .padding(.vertical, 12)
                .litDial(true, cornerRadius: 9)
        } else {
            FaderRows(range: Self.range, height: faderHeight)
                .environment(\.colorScheme, .dark)
                .padding(.vertical, 12)
                .onGlass(cornerRadius: 9)
        }
    }

    private var faderHeight: CGFloat {
        height == .compact ? 170 : 250
    }
}

private struct FaderRows: View {
    let range: ClosedRange<Double>
    let height: CGFloat

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(spacing: 8) {
            row { index, _ in
                Text(verbatim: HiFiGainFader.written(gain(index)))
                    .font(tokens.display(13.5, bold: true))
                    .foregroundStyle(tokens.hifi.text.resolve(scheme))
                    .accessibilityHidden(true)
            }
            row { index, band in
                HiFiGainFader(
                    gain: Binding(
                        get: { gain(index) },
                        set: { environment.equalizer.setBandGain(index, dB: Float($0)) }
                    ),
                    in: range,
                    label: Text(verbatim: "\(String(localized: MacAMPStrings.eqBandGain)) \(band.name)")
                )
                .accessibilityIdentifier("sound.fader.\(band.name)")
            }
            .frame(height: height)
            .background {
                GainCurve(gains: environment.equalizer.bandGains.map(Double.init), range: range)
                    .accessibilityHidden(true)
            }
            row { _, band in
                Text(verbatim: band.name)
                    .font(tokens.display(12.5))
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                    .accessibilityHidden(true)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }

    private func row(@ViewBuilder cell: @escaping (Int, EQBand) -> some View) -> some View {
        HStack(spacing: 0) {
            ForEach(EQBand.allCases, id: \.rawValue) { band in
                cell(band.rawValue, band).frame(maxWidth: .infinity)
            }
        }
    }

    private func gain(_ index: Int) -> Double {
        let gains = environment.equalizer.bandGains
        return gains.indices.contains(index) ? Double(gains[index]) : 0
    }
}

private extension EQBand {
    /// Its frequency, short: `32`, `1k`, `16k`.
    var name: String {
        centerFrequency >= 1000 ? "\(Int(centerFrequency / 1000))k" : "\(Int(centerFrequency))"
    }
}
