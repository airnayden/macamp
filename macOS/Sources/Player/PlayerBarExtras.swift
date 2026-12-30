// PlayerBarExtras — shuffle, repeat, karaoke and sound, side by side in one slim tube.
//
// A symbol lights up while what it stands for is switched on. Karaoke has a second, small
// lamp under it that says the current song is ready to be sung. No key is ever dropped,
// except karaoke's own while karaoke is off in Settings.
import DesignSystem
import Services
import SwiftUI
import ViewModels

struct PlayerBarExtras: View {
    @Environment(\.designTokens) private var tokens

    var body: some View {
        HStack(spacing: 0) {
            ShuffleKey()
            RepeatKey()
            KaraokeKey()
            SoundKey()
        }
        .padding(.horizontal, HiFiTube.endWidth(in: tokens.look))
        .frame(height: PlayerBarLayout.extrasHeight)
        .background { HiFiTube(isLit: false) }
    }
}

// MARK: - Shuffle and repeat

private struct ShuffleKey: View {
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        let isOn = environment.player.shuffle
        Button { environment.player.setShuffle(!isOn) } label: {
            ExtraSymbol(icon: "shuffle")
        }
        .buttonStyle(HiFiTubeKeyStyle(isLit: isOn))
        .pointingHandCursor()
        .help(Text(MacAMPStrings.helpShuffle))
        .accessibilityLabel(Text(DesignSystemStrings.transportShuffle))
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

private struct RepeatKey: View {
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        let mode = environment.player.repeatMode
        Button { environment.player.setRepeatMode(mode.next) } label: {
            ExtraSymbol(icon: mode == .one ? "repeat.1" : "repeat")
        }
        .buttonStyle(HiFiTubeKeyStyle(isLit: mode != .off))
        .pointingHandCursor()
        .help(Text(MacAMPStrings.helpRepeat))
        .accessibilityLabel(Text(DesignSystemStrings.transportRepeat))
        .accessibilityAddTraits(mode != .off ? .isSelected : [])
    }
}

private extension RepeatMode {
    /// Off, the whole queue, this song, off again.
    var next: RepeatMode {
        switch self {
        case .off: .all
        case .all: .one
        case .one: .off
        }
    }
}

// MARK: - Karaoke and sound

/// Reads the karaoke state itself, so a render's progress re-renders this key alone.
private struct KaraokeKey: View {
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        let player = environment.player
        if let spec = KaraokeButtonSpec(
            state: player.karaokeButtonState,
            onToggle: { player.toggleKaraoke() },
            onRender: { player.requestKaraokeRender() }
        ) {
            Button(action: spec.action) {
                ExtraSymbol(icon: spec.icon, isReady: spec.lamp == .ready)
            }
            .buttonStyle(HiFiTubeKeyStyle(isLit: spec.lamp == .active))
            .disabled(!spec.isEnabled)
            .overlay(alignment: .bottom) {
                if spec.lamp == .preparing { KaraokeKeyProgress() }
            }
            .pointingHandCursor()
            .help(Text(spec.help))
            .accessibilityLabel(Text(MacAMPStrings.karaokeAccessibilityLabel))
            .accessibilityValue(spec.readyValue)
            .accessibilityHint(Text(spec.hint))
            .accessibilityIdentifier(spec.identifier)
        }
    }
}

/// How far the singer has been taken out of the current song, along the key's lower edge.
/// A leaf that reads only the progress, so an update redraws this line and nothing else.
private struct KaraokeKeyProgress: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.coverGlow) private var glow

    var body: some View {
        GeometryReader { proxy in
            Capsule()
                .fill(glow.high.color)
                .frame(width: proxy.size.width * min(1, max(0, environment.player.karaokePreparationProgress ?? 0)))
        }
        .frame(height: 2)
        .padding(.horizontal, 8)
        .padding(.bottom, 6)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Opens the Sound screen, and closes it again. It is lit while something there
/// changes the sound, which is the one thing worth knowing before opening it.
private struct SoundKey: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(NavigationModel.self) private var nav

    var body: some View {
        Button {
            nav.toggleSound()
        } label: {
            ExtraSymbol(icon: "slider.vertical.3")
        }
        .buttonStyle(HiFiTubeKeyStyle(isLit: isShapingSound))
        .pointingHandCursor()
        .help(Text(MacAMPStrings.playerSoundHelp))
        .accessibilityLabel(Text(MacAMPStrings.playerSound))
        .accessibilityHint(Text(MacAMPStrings.playerSoundHelp))
        .accessibilityIdentifier("player.eqToggle")
    }

    private var isShapingSound: Bool {
        environment.equalizer.bandGains.contains { abs($0) >= 0.05 }
            || environment.parametricEqualizer.isParametricActive
            || abs(environment.player.balance) >= 0.01
    }
}

private struct ExtraSymbol: View {
    let icon: String
    var isReady = false

    @Environment(\.designTokens) private var tokens

    var body: some View {
        Image(systemName: icon)
            .font(.system(size: 15, weight: .medium))
            .overlay(alignment: .bottom) {
                if isReady {
                    HiFiLamp(isOn: true, tint: tokens.hifi.lampReady.color, size: 4).offset(y: 7)
                }
            }
    }
}
