// PlayerBarExtras — shuffle, repeat, karaoke and sound, two by two.
//
// In a wide window Karaoke and Sound carry a lamp and their name; in a narrower one the
// name gives way to an icon with the lamp in its corner. No key is ever dropped. With
// karaoke off in Settings its key is absent and Sound takes the whole lower row.
import DesignSystem
import Services
import SwiftUI
import ViewModels

struct PlayerBarExtras: View {
    let layout: PlayerBarLayout

    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        VStack(spacing: PlayerBarLayout.keyGap) {
            if environment.player.offersKaraoke {
                HStack(spacing: PlayerBarLayout.keyGap) {
                    ShuffleKey(width: layout.iconKeyWidth)
                    KaraokeKey(layout: layout)
                }
                HStack(spacing: PlayerBarLayout.keyGap) {
                    RepeatKey(width: layout.iconKeyWidth)
                    SoundKey(width: layout.namedKeyWidth, showsName: layout.showsKeyNames)
                }
            } else {
                HStack(spacing: PlayerBarLayout.keyGap) {
                    ShuffleKey(width: nil)
                    RepeatKey(width: nil)
                }
                SoundKey(width: nil, showsName: true)
            }
        }
        .frame(width: layout.extraKeysWidth)
    }
}

// MARK: - Shuffle and repeat

private struct ShuffleKey: View {
    let width: CGFloat?

    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        let isOn = environment.player.shuffle
        Button { environment.player.setShuffle(!isOn) } label: {
            Image(systemName: "shuffle").font(.system(size: 14, weight: .semibold))
        }
        .buttonStyle(HiFiKeyStyle(isLit: isOn, width: width, height: PlayerBarLayout.extraKeyHeight))
        .pointingHandCursor()
        .help(Text(MacAMPStrings.helpShuffle))
        .accessibilityLabel(Text(DesignSystemStrings.transportShuffle))
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

private struct RepeatKey: View {
    let width: CGFloat?

    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        let mode = environment.player.repeatMode
        Button { environment.player.setRepeatMode(mode.next) } label: {
            Image(systemName: mode == .one ? "repeat.1" : "repeat").font(.system(size: 14, weight: .semibold))
        }
        .buttonStyle(HiFiKeyStyle(isLit: mode != .off, width: width, height: PlayerBarLayout.extraKeyHeight))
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
    let layout: PlayerBarLayout

    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        let player = environment.player
        if let spec = KaraokeButtonSpec(
            state: player.karaokeButtonState,
            onToggle: { player.toggleKaraoke() },
            onRender: { player.requestKaraokeRender() }
        ) {
            Button(action: spec.action) {
                LampKeyLabel(
                    name: MacAMPStrings.sidebarKaraoke,
                    icon: spec.icon,
                    showsName: layout.showsKeyNames,
                    lamp: spec.lamp.keyLamp
                )
            }
            .buttonStyle(HiFiKeyStyle(
                isLit: spec.lamp == .active,
                width: layout.namedKeyWidth,
                height: PlayerBarLayout.extraKeyHeight
            ))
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
        .padding(.horizontal, 7)
        .padding(.bottom, 4)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Opens the equalizer. Its lamp says that something there is changing the sound, which
/// is the one thing worth knowing before opening it.
private struct SoundKey: View {
    let width: CGFloat?
    let showsName: Bool

    @Environment(AppEnvironment.self) private var environment
    @Environment(NavigationModel.self) private var nav

    var body: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.3)) { nav.showEQOverlay.toggle() }
        } label: {
            LampKeyLabel(
                name: MacAMPStrings.playerSound,
                icon: "slider.vertical.3",
                showsName: showsName,
                lamp: isShapingSound ? .cover : .off
            )
        }
        .buttonStyle(HiFiKeyStyle(width: width, height: PlayerBarLayout.extraKeyHeight))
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

private enum KeyLamp { case off, ready, cover }

private extension KaraokeButtonSpec.Lamp {
    var keyLamp: KeyLamp {
        switch self {
        case .off, .preparing: .off
        case .ready: .ready
        case .active: .cover
        }
    }
}

private struct LampKeyLabel: View {
    let name: LocalizedStringResource
    let icon: String
    let showsName: Bool
    let lamp: KeyLamp

    @Environment(\.designTokens) private var tokens

    var body: some View {
        if showsName {
            HStack(spacing: 9) {
                light(size: 7)
                Text(name)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .padding(.horizontal, 11)
        } else {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay(alignment: .topTrailing) { light(size: 5).padding(5) }
        }
    }

    private func light(size: CGFloat) -> some View {
        HiFiLamp(isOn: lamp != .off, tint: lamp == .ready ? tokens.hifi.lampReady.color : nil, size: size)
    }
}
