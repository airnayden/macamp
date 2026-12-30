// NowPlayingTopBar — the switch between the four faces of the full player, and beside it
// what belongs to the face that is up.
import DesignSystem
import SwiftUI
import ViewModels

struct NowPlayingTopBar: View {
    let onClose: () -> Void

    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings
    @Environment(NavigationModel.self) private var nav

    var body: some View {
        @Bindable var state = nav.nowPlaying
        HStack(spacing: 12) {
            // As wide as the other side, so the switch stands in the middle of the window.
            Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
            HiFiSegments(NowPlayingStrings.modes, selection: $state.mode, choices: choices)
            ViewThatFits(in: .horizontal) {
                buttons
                buttons.environment(\.showsControlWords, false)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.horizontal, NowPlayingLayout.edge)
        .padding(.top, 16)
        .padding(.bottom, 14)
        .background { WindowHandle() }
    }

    /// The tube look has an amplifier on this face, and the cassette deck behind it.
    private var showsAmplifier: Bool {
        settings.themePreset == .tube && !nav.nowPlaying.showsDeck
    }

    private var choices: [HiFiSegments<NowPlayingMode>.Choice] {
        var choices: [HiFiSegments<NowPlayingMode>.Choice] = [
            .init(
                .cassette,
                showsAmplifier ? NowPlayingStrings.amplifier : NowPlayingStrings.cassette,
                identifier: "nowPlaying.mode.cassette"
            ),
            .init(.drive, NowPlayingStrings.drive, identifier: "nowPlaying.mode.drive"),
        ]
        if environment.player.offersKaraoke {
            choices.append(.init(.karaoke, MacAMPStrings.sidebarKaraoke, identifier: "nowPlaying.mode.karaoke"))
        }
        choices.append(.init(.visualizer, VisualizerStrings.title, identifier: "nowPlaying.mode.visualizer"))
        return choices
    }

    private var buttons: some View {
        HStack(spacing: 10) {
            switch nav.nowPlaying.mode {
            case .cassette:
                if settings.themePreset == .tube {
                    HeaderButton(
                        icon: showsAmplifier ? "recordingtape" : "hifireceiver",
                        title: showsAmplifier ? NowPlayingStrings.showCassette : NowPlayingStrings.showAmplifier
                    ) { nav.nowPlaying.showsDeck.toggle() }
                        .accessibilityIdentifier("nowPlaying.flipDeck")
                }
                if !showsAmplifier { HeaderButton(
                    icon: nav.nowPlaying.showsCover ? "recordingtape" : "photo",
                    title: nav.nowPlaying.showsCover ? NowPlayingStrings.showCassette : NowPlayingStrings.showCover
                ) { nav.nowPlaying.showsCover.toggle() }
                    .accessibilityIdentifier("nowPlaying.flipCover")
                }
            case .drive:
                TimeOfNightMenu()
            case .karaoke:
                SingersVoiceButton()
            case .visualizer:
                FullScreenButton()
            }
            HeaderButton(icon: "xmark", title: MacAMPStrings.playerClose, action: onClose)
                // Esc, wherever the focus is. Something lying over the player goes first.
                .keyboardShortcut(isOnTop ? .cancelAction : nil)
                .accessibilityIdentifier("nowPlaying.close")
        }
        .fixedSize()
    }

    private var isOnTop: Bool {
        !nav.showProfileOverlay && !nav.isSearchOpen
    }
}

private struct TimeOfNightMenu: View {
    @Environment(NavigationModel.self) private var nav
    @Environment(\.designTokens) private var tokens
    @Environment(\.showsControlWords) private var showsWords

    var body: some View {
        @Bindable var state = nav.nowPlaying
        Menu {
            Picker(selection: $state.timeOfNight) {
                ForEach(TimeOfNight.allCases, id: \.self) { time in
                    Text(NowPlayingStrings.name(of: time)).tag(time)
                }
            } label: {
                EmptyView()
            }
            .pickerStyle(.inline)
        } label: {
            HStack(spacing: 7) {
                Image(systemName: "moon.stars")
                if showsWords { Text(NowPlayingStrings.name(of: state.timeOfNight)) }
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(tokens.hifi.textSoft.dark.color)
                    .accessibilityHidden(true)
            }
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(HiFiControlStyle())
        .fixedSize()
        .pointingHandCursor()
        .help(Text(NowPlayingStrings.timeOfNight))
        .accessibilityLabel(Text(NowPlayingStrings.timeOfNight))
        .accessibilityValue(Text(NowPlayingStrings.name(of: state.timeOfNight)))
        .accessibilityIdentifier("nowPlaying.timeOfNight")
    }
}

/// The lamp is lit while the singer can be heard. It does what the Karaoke key of the
/// player bar does, said the other way round.
private struct SingersVoiceButton: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.showsControlWords) private var showsWords

    var body: some View {
        let player = environment.player
        let isHeard = player.karaokeButtonState != .active
        Button { player.toggleKaraoke() } label: {
            HStack(spacing: 9) {
                HiFiLamp(isOn: isHeard)
                if showsWords {
                    Text(NowPlayingStrings.singersVoice)
                } else {
                    Image(systemName: "microphone")
                }
            }
        }
        .buttonStyle(HiFiControlStyle())
        .disabled(!canSwitch(player.karaokeButtonState))
        .pointingHandCursor()
        .help(Text(NowPlayingStrings.singersVoiceHelp))
        .accessibilityLabel(Text(NowPlayingStrings.singersVoice))
        .accessibilityAddTraits(isHeard ? .isSelected : [])
        .accessibilityIdentifier("nowPlaying.voice")
    }

    /// Without a karaoke version there is nothing to switch to; the stage offers to make one.
    private func canSwitch(_ state: KaraokeButtonState) -> Bool {
        switch state {
        case .ready, .active: true
        case .hidden, .disabled, .preparing, .renderable: false
        }
    }
}
