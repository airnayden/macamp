// NightDrive — nothing but the MacAMP city moving with the music, and the line being sung.
//
// A tap brings the controls up for a few seconds. The screen stays on while music plays: this
// one is for looking at from the seat beside.
import DesignSystem
import SwiftUI

struct NightDrive: View {
    @Binding var face: PlayerFace
    let scene: NightScene
    let onClose: () -> Void

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var hasVoiceOver

    /// They are there at first, so that the way back can be seen.
    @State private var isAwake = true
    /// Goes up with every touch, which starts the wait again.
    @State private var touches = 0

    var body: some View {
        ZStack(alignment: .top) {
            MottoShade(scene: scene, place: StageGeometry.phoneFrame)
                .ignoresSafeArea()
                .opacity(isSung ? 1 : 0)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.6), value: isSung)
                .allowsHitTesting(false)
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture {
                    isAwake.toggle()
                    touches += 1
                }
                .accessibilityHidden(true)
            controls
            words
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: showsControls)
        .task(id: touches) {
            try? await Task.sleep(for: .seconds(3.5))
            if !Task.isCancelled { isAwake = false }
        }
        .onChange(of: environment.player.isPlaying, initial: true) { _, isPlaying in
            UIApplication.shared.isIdleTimerDisabled = isPlaying
        }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .statusBarHidden(!showsControls)
        .persistentSystemOverlays(showsControls ? .automatic : .hidden)
    }

    /// With VoiceOver they never go: it cannot tap on nothing.
    private var showsControls: Bool {
        isAwake || hasVoiceOver
    }

    private var isSung: Bool {
        environment.lyrics.lyrics?.isSynced == true
    }

    private var controls: some View {
        VStack {
            HStack(spacing: 4) {
                if showsControls { PlayerFaceSwitch(face: $face).frame(maxWidth: 420) }
                Spacer(minLength: 0)
                Button(action: onClose) { Image(systemName: "chevron.down") }
                    .buttonStyle(PlainIconStyle())
                    .accessibilityLabel(Text(NowPlayingStrings.close))
                    .accessibilityIdentifier("player.close")
            }
            .padding(.horizontal, 10)
            .frame(height: 48)
            Spacer()
            if showsControls {
                TransportTube(height: 70)
                    .frame(maxWidth: 480)
                    .padding(.horizontal, ScreenLayout.edge)
                    .padding(.bottom, 12)
                    .simultaneousGesture(TapGesture().onEnded { touches += 1 })
            }
        }
    }

    private var words: some View {
        let ground = tokens.hifi.stage.dark.color
        return VStack(spacing: 18) {
            Spacer()
            if let line = environment.lyrics.activeLine?.text, !line.trimmingCharacters(in: .whitespaces).isEmpty {
                Text(verbatim: line)
                    .words(27, .semibold)
                    .foregroundStyle(tokens.hifi.text.dark.color)
                    .shadow(color: ground, radius: 7, y: 2)
                    .shadow(color: ground, radius: 2)
                    .id(line)
                    .transition(.opacity)
                    .accessibilityIdentifier("player.drive.line")
            }
            Text(verbatim: song)
                .words(15)
                .foregroundStyle(tokens.hifi.textSoft.dark.color)
                .shadow(color: ground, radius: 4)
                .lineLimit(1)
        }
        .multilineTextAlignment(.center)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: environment.lyrics.activeLineIndex)
        .padding(.horizontal, 24)
        .padding(.bottom, showsControls ? 104 : 30)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(false)
    }

    private var song: String {
        guard let track = environment.player.currentTrack else { return "" }
        guard let artist = track.artist, !artist.isEmpty else { return track.shownTitle }
        return "\(track.shownTitle), \(artist)"
    }
}
