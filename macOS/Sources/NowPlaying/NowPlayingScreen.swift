// NowPlayingScreen — the full player: the cassette deck (or the tube look's amplifier), Night drive, the karaoke stage
// and
// the visualizer.
//
// All four stand on the same city, which fills the window and moves with the music. The
// player bar stays where it is, in front of this, so everything it can do still works. It
// is always night here: the glass, the lamps and the city are made for the dark, whatever
// the rest of the app looks like.
import AppKit
import DesignSystem
import SwiftUI
import ViewModels

struct NowPlayingScreen: View {
    let onClose: () -> Void

    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings
    @Environment(NavigationModel.self) private var nav
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var deck = DeckModel()
    @State private var hour = NowPlayingScreen.hourNow
    @FocusState private var hasFocus: Bool

    var body: some View {
        let state = nav.nowPlaying
        let mode = shownMode
        ZStack(alignment: .top) {
            NightStage(mode: mode, scene: state.timeOfNight.scene(hour: hour)) { pointer in
                pointer == .moved ? state.stir() : state.doze()
            }
            LyricsClock()
            face(mode)
                .padding(.bottom, mode == .drive || !nav.nowPlayingShowsControls ? 0 : PlayerBarLayout.height)
            NowPlayingTopBar(onClose: onClose)
                .opacity(nav.nowPlayingShowsControls ? 1 : 0)
                .allowsHitTesting(nav.nowPlayingShowsControls)
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.45), value: nav.nowPlayingShowsControls)
        .designTokens(settings.designTokens)
        .environment(\.colorScheme, .dark)
        .followsCoverColours()
        // Takes the keys away from the list behind it. The ring around a focused view as
        // large as the window would be drawn anew in every frame, so there is none.
        .focusable()
        .focusEffectDisabled()
        .focused($hasFocus)
        .onKeyPress(.tab) {
            state.stir()
            return .ignored
        }
        .task(id: DeckModel.key(environment)) { await deck.refresh(environment) }
        .task { await watchTheClock() }
        .onAppear {
            hasFocus = true
            state.isBusy = { [weak nav] in
                NowPlayingScreen.somethingIsOpen || nav?.showProfileOverlay == true
            }
            state.turned()
        }
        .onChange(of: mode) { _, _ in state.turned() }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didEnterFullScreenNotification)) { _ in
            state.fillsDisplay = true
            state.stir()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.willExitFullScreenNotification)) { _ in
            state.fillsDisplay = false
        }
        .onChange(of: nav.nowPlayingShowsControls) { _, isShown in
            if !isShown { NSCursor.setHiddenUntilMouseMoves(true) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("nowPlaying.screen")
        .accessibilityAddTraits(.isModal)
    }

    /// With karaoke switched off in Settings its stage is gone, and the deck takes over.
    private var shownMode: NowPlayingMode {
        nav.nowPlaying.mode == .karaoke && !environment.player.offersKaraoke ? .cassette : nav.nowPlaying.mode
    }

    @ViewBuilder
    private func face(_ mode: NowPlayingMode) -> some View {
        switch mode {
        case .cassette where settings.themePreset == .tube && !nav.nowPlaying.showsDeck:
            GeometryReader { proxy in
                let plan = NowPlayingLayout.AmplifierPlan(size: proxy.size)
                HStack(alignment: .center, spacing: plan.gap) {
                    AmplifierDeck(width: plan.width)
                    NowPlayingPanel(size: plan.panelSize, lyricSize: proxy.size.width < 1180 ? 18 : 23)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.top, NowPlayingLayout.topBar)
                .padding(.bottom, NowPlayingLayout.bottomGap)
            }
            .transition(.opacity)
        case .cassette:
            GeometryReader { proxy in
                let layout = NowPlayingLayout(size: proxy.size, wantsMeters: settings.showVisualizer)
                HStack(alignment: .center, spacing: layout.gap) {
                    NowPlayingDeck(
                        measures: layout.deck,
                        content: deck.content,
                        showsCover: nav.nowPlaying.showsCover,
                        onChooseTape: { nav.nowPlaying.tab = .tapes }
                    )
                    NowPlayingPanel(size: layout.panelSize, lyricSize: layout.lyricSize)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.top, NowPlayingLayout.topBar)
                .padding(.bottom, NowPlayingLayout.bottomGap)
            }
            .transition(.opacity)
        case .drive:
            DriveLine(controlsAreUp: nav.nowPlayingShowsControls, scene: nav.nowPlaying.timeOfNight.scene(hour: hour))
                .transition(.opacity)
        case .karaoke:
            GeometryReader { proxy in KaraokeStage(size: proxy.size) }
                .transition(.opacity)
        case .visualizer:
            VisualizerFace()
                .transition(.opacity)
        }
    }

    // MARK: Clock and menus

    private static var hourNow: Int {
        Calendar.current.component(.hour, from: .now)
    }

    private func watchTheClock() async {
        while !Task.isCancelled {
            if hour != Self.hourNow { hour = Self.hourNow }
            try? await Task.sleep(for: .seconds(30))
        }
    }

    /// A menu or a popover: the bar it hangs on must not slide away under it. With
    /// VoiceOver the controls never go at all, since there is no pointer to bring them back.
    static var somethingIsOpen: Bool {
        RunLoop.main.currentMode == .eventTracking
            || NSWorkspace.shared.isVoiceOverEnabled
            || NSApp.windows.contains { $0.isVisible && ($0.parent != nil || $0.isSheet) }
    }
}

extension NavigationModel {
    /// Whether the full player's controls and the player bar are there. Only Night drive
    /// ever puts them away, and the visualizer where it fills the display.
    var nowPlayingShowsControls: Bool {
        guard showNowPlayingOverlay, !nowPlaying.isAwake else { return true }
        return switch nowPlaying.mode {
        case .drive: false
        case .visualizer: !nowPlaying.fillsDisplay
        case .cassette, .karaoke: true
        }
    }
}

/// The city, shaded where words stand on it.
private struct NightStage: View {
    let mode: NowPlayingMode
    let scene: NightScene
    let onPointer: (NightStagePointer) -> Void

    @Environment(\.designTokens) private var tokens
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let ground = tokens.hifi.stage.dark.color
        NightStageView(scene: scene, inset: mode == .karaoke ? 0.12 : 0, onPointer: onPointer)
            .overlay {
                ZStack {
                    LinearGradient(
                        stops: [
                            Gradient.Stop(color: ground, location: 0.12),
                            Gradient.Stop(color: ground.opacity(0), location: 0.32),
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    LinearGradient(
                        stops: [
                            Gradient.Stop(color: ground.opacity(0.9), location: 0),
                            Gradient.Stop(color: ground.opacity(0.78), location: 0.38),
                            Gradient.Stop(color: ground.opacity(0.12), location: 0.72),
                            Gradient.Stop(color: ground.opacity(0), location: 1),
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                }
                .opacity(mode == .karaoke ? 1 : 0)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.6), value: mode)
            }
            // The picture steps back behind the lights of the visualizer.
            .overlay {
                ground
                    .opacity(mode == .visualizer ? 0.42 : 0)
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.6), value: mode)
            }
            .overlay {
                LinearGradient(
                    stops: [
                        Gradient.Stop(color: ground.opacity(0), location: 0.74),
                        Gradient.Stop(color: ground.opacity(0.6), location: 1),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// The one line of Night drive: what is being sung, at the foot of the window.
///
/// The player bar comes up where the line stands, and above the bar is the MacAMP name. So the
/// line makes room until the controls are gone again. With VoiceOver they never go, and it stays.
private struct DriveLine: View {
    let controlsAreUp: Bool
    let scene: NightScene

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var hasVoiceOver

    var body: some View {
        let ground = tokens.hifi.stage.dark.color
        VStack {
            Spacer()
            if let line = environment.lyrics.activeLine?.text, !line.trimmingCharacters(in: .whitespaces).isEmpty {
                Text(verbatim: line)
                    .font(.system(size: 28, weight: .semibold))
                    .tracking(-0.3)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(tokens.hifi.text.dark.color)
                    .shadow(color: ground, radius: 7, y: 2)
                    .shadow(color: ground, radius: 2)
                    .padding(.horizontal, 60)
                    .padding(.vertical, 10)
                    .background {
                        EllipticalGradient(
                            stops: [
                                Gradient.Stop(color: ground.opacity(0.8), location: 0),
                                Gradient.Stop(color: ground.opacity(0.62), location: 0.62),
                                Gradient.Stop(color: ground.opacity(0), location: 1),
                            ],
                            center: .center
                        )
                    }
                    .id(line)
                    .transition(.opacity)
                    .accessibilityIdentifier("nowPlaying.drive.line")
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: environment.lyrics.activeLineIndex)
        .padding(.horizontal, NowPlayingLayout.edge)
        .padding(.bottom, controlsAreUp && hasVoiceOver ? PlayerBarLayout.height + 12 : 26)
        .opacity(controlsAreUp && !hasVoiceOver ? 0 : 1)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: controlsAreUp)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            MottoShade(scene: scene)
                .opacity(isSung ? 1 : 0)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.6), value: isSung)
        }
        .allowsHitTesting(false)
    }

    /// Whether the song has timed words at all. Between two of them the motto stays away.
    private var isSung: Bool {
        environment.lyrics.lyrics?.isSynced == true
    }
}

/// The picture has a motto of its own where the words of the song stand. It gives way to them.
private struct MottoShade: View {
    let scene: NightScene

    @Environment(\.designTokens) private var tokens

    /// Fades out to the sides and downwards. At the top it ends quickly: the name stands there.
    private static let sides: [Gradient.Stop] = [
        .init(color: .clear, location: 0), .init(color: .black, location: 0.17),
        .init(color: .black, location: 0.83), .init(color: .clear, location: 1),
    ]
    private static let height: [Gradient.Stop] = [
        .init(color: .clear, location: 0), .init(color: .black, location: 0.1),
        .init(color: .black, location: 0.6), .init(color: .clear, location: 1),
    ]

    var body: some View {
        GeometryReader { proxy in
            let picture = StageGeometry.frame(in: proxy.size)
            let scale = picture.width / NightPicture.size.width
            let motto = NightPicture.motto
            LinearGradient(colors: scene.water(tokens.look).map(\.color), startPoint: .top, endPoint: .bottom)
                .mask(LinearGradient(stops: Self.sides, startPoint: .leading, endPoint: .trailing))
                .mask(LinearGradient(stops: Self.height, startPoint: .top, endPoint: .bottom))
                .frame(width: motto.width * scale, height: motto.height * scale)
                .position(x: picture.minX + motto.midX * scale, y: picture.minY + motto.midY * scale)
        }
    }
}
