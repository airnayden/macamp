// PlayerScreen — the full player: the deck, the lyrics, or Night drive.
//
// All three stand on the city, which moves with the music. It is always night here: the glass,
// the lamps and the city are made for the dark, whatever the rest of the app looks like. Pulled
// down, or with the arrow, it goes away again.
import DesignSystem
import Persistence
import SwiftUI

enum PlayerFace: String, CaseIterable {
    case deck, lyrics, drive
}

struct PlayerScreen: View {
    /// Shows the album of the song in the library.
    let onOpenAlbum: (AlbumRecord) -> Void

    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @AppStorage("com.example.macamp.player.face") private var face = PlayerFace.deck
    @State private var sheet: PlayerSheet?
    @State private var pull: CGFloat = 0
    @State private var hour = Calendar.current.component(.hour, from: .now)

    var body: some View {
        ZStack {
            PlayerStage(scene: settings.timeOfNight.scene(hour: hour), isShaded: face != .drive)
            LyricsClock()
            switch face {
            case .deck, .lyrics:
                PlayerFaces(face: $face, sheet: $sheet, onClose: { dismiss() }, onOpenAlbum: onOpenAlbum)
                    .transition(.opacity)
            case .drive:
                NightDrive(
                    face: $face,
                    scene: settings.timeOfNight.scene(hour: hour),
                    onClose: { dismiss() }
                )
                .transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: face)
        .offset(y: pull)
        .gesture(pullDown)
        .designTokens(settings.designTokens)
        .environment(\.colorScheme, .dark)
        .sheet(item: $sheet, content: open)
        .presentationBackground(.clear)
        .task { await watchTheClock() }
        .onChange(of: environment.player.currentTrack == nil) { _, isEmpty in
            if isEmpty { dismiss() }
        }
        .accessibilityAction(.escape) { dismiss() }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("player.screen")
    }

    private var pullDown: some Gesture {
        DragGesture(minimumDistance: 16)
            .onChanged { gesture in
                let way = gesture.translation
                // Sideways it is meant for something else.
                guard pull > 0 || way.height > abs(way.width) else { return }
                pull = max(0, way.height)
            }
            .onEnded { gesture in
                if pull > 0, gesture.predictedEndTranslation.height > 260 {
                    dismiss()
                } else {
                    withAnimation(reduceMotion ? nil : .snappy) { pull = 0 }
                }
            }
    }

    private func open(_ sheet: PlayerSheet) -> some View {
        Group {
            switch sheet {
            case .sound: SoundSheet()
            case .upNext: UpNextSheet()
            case .visualizer: VisualizerSheet()
            case let .playlist(track): AddToPlaylistSheet(track: track)
            case let .tags(track): TagEditorSheet(records: [track])
            }
        }
        .designTokens(settings.designTokens)
        .followsCoverColours()
    }

    private func watchTheClock() async {
        while !Task.isCancelled {
            let now = Calendar.current.component(.hour, from: .now)
            if hour != now { hour = now }
            try? await Task.sleep(for: .seconds(30))
        }
    }
}

enum PlayerSheet: Identifiable {
    case sound, upNext, visualizer
    case playlist(TrackRecord), tags(TrackRecord)

    var id: String {
        switch self {
        case .sound: "sound"
        case .upNext: "upNext"
        case .visualizer: "visualizer"
        case let .playlist(track): "playlist.\(track.filePath)"
        case let .tags(track): "tags.\(track.filePath)"
        }
    }
}

/// The city, darker where words and a deck stand in front of it.
private struct PlayerStage: View {
    let scene: NightScene
    let isShaded: Bool

    @Environment(\.designTokens) private var tokens

    var body: some View {
        let ground = tokens.hifi.stage.dark.color
        ZStack {
            ground
            NightStageView(scene: scene, place: StageGeometry.phoneFrame)
            // On a phone the picture ends above the foot of the screen, and softly.
            GeometryReader { proxy in
                let picture = StageGeometry.phoneFrame(in: proxy.size)
                LinearGradient(colors: [ground.opacity(0), ground], startPoint: .top, endPoint: .bottom)
                    .frame(height: picture.height * 0.16)
                    .offset(y: picture.maxY - picture.height * 0.16 + 1)
            }
            MottoShade(scene: scene, place: StageGeometry.phoneFrame)
                .opacity(isShaded ? 1 : 0)
            ground.opacity(isShaded ? 0.68 : 0)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Deck and lyrics

/// The deck or the lyrics with the song's controls below, or beside them where the screen is
/// wider than high.
private struct PlayerFaces: View {
    @Binding var face: PlayerFace
    @Binding var sheet: PlayerSheet?
    let onClose: () -> Void
    let onOpenAlbum: (AlbumRecord) -> Void

    @Environment(\.designTokens) private var tokens

    /// Wider than this the wave and the keys would only be stretched.
    private static let widest: CGFloat = 640

    var body: some View {
        GeometryReader { proxy in
            let isWide = proxy.size.width > proxy.size.height
            Group {
                if isWide, proxy.size.height < 500 {
                    lying(proxy.size)
                } else {
                    VStack(spacing: 8) {
                        topBar
                        if isWide { sideBySide(proxy.size) } else { column(proxy.size) }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var topBar: some View {
        PlayerTopBar(face: $face, sheet: $sheet, onClose: onClose)
            .padding(.horizontal, 6)
    }

    private func column(_ size: CGSize) -> some View {
        let isOnPanel = face == .lyrics || tokens.look == .tube
        return VStack(spacing: 14) {
            shown
                .frame(maxWidth: Self.widest)
            controls(isLow: size.height < 640, isFull: face == .deck)
                .padding(.horizontal, ScreenLayout.edge)
                .padding(.top, isOnPanel ? 14 : 0)
                .padding(.bottom, 8)
                .frame(maxWidth: Self.widest)
                .frame(maxWidth: .infinity)
                .background { if isOnPanel { MetalSurface().ignoresSafeArea(edges: .bottom) } }
        }
    }

    private func sideBySide(_ size: CGSize) -> some View {
        HStack(spacing: 32) {
            shown
                .frame(maxWidth: .infinity)
            controls(isLow: false, isFull: true, hasKeys: true)
                .padding(22)
                .metalCase()
                .frame(width: min(480, size.width * 0.46))
        }
        .padding(.horizontal, 32)
        .padding(.bottom, 32)
        .frame(maxHeight: .infinity)
    }

    /// A phone on its side: the controls need its whole height.
    private func lying(_ size: CGSize) -> some View {
        HStack(spacing: 14) {
            VStack(spacing: 6) {
                topBar
                shown
            }
            .frame(maxWidth: .infinity)
            controls(isLow: true, isFull: false, hasKeys: true)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .metalCase()
                .frame(width: min(480, size.width * 0.46))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private var shown: some View {
        if face == .lyrics { PlayerLyrics() } else { PlayerDeck() }
    }

    /// - Parameter hasKeys: keeps shuffle, repeat, sound and the queue even without the volume.
    private func controls(isLow: Bool, isFull: Bool, hasKeys: Bool = false) -> some View {
        VStack(spacing: isLow ? 8 : 14) {
            PlayerWords(showsCover: face == .lyrics, onOpenAlbum: onOpenAlbum)
            SongDisplay()
            TransportTube(height: isLow ? 56 : (face == .lyrics ? 64 : 76))
            if isFull { VolumeRow() }
            if isFull || hasKeys { ExtraKeys(sheet: $sheet) }
        }
    }
}

// MARK: - Top bar

private struct PlayerTopBar: View {
    @Binding var face: PlayerFace
    @Binding var sheet: PlayerSheet?
    let onClose: () -> Void

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens

    var body: some View {
        HStack(spacing: 4) {
            Button(action: onClose) { Image(systemName: "chevron.down") }
                .accessibilityLabel(Text(NowPlayingStrings.close))
                .accessibilityIdentifier("player.close")
            PlayerFaceSwitch(face: $face)
                .frame(maxWidth: 420)
                .frame(maxWidth: .infinity)
            more
        }
        .buttonStyle(PlainIconStyle())
        .frame(height: 48)
    }

    private var more: some View {
        Menu {
            item(MacAMPStrings.playlistAddTo, "text.badge.plus") { sheet = .playlist($0) }
            item(MacAMPStrings.tagsMenuSingle, "pencil") { sheet = .tags($0) }
            Divider()
            Button { sheet = .visualizer } label: {
                Label { Text(MacAMPStrings.playerVisualizer) } icon: { Image(systemName: "waveform") }
            }
            TimeOfNightMenu()
        } label: {
            Image(systemName: "ellipsis")
        }
        .accessibilityLabel(Text(NowPlayingStrings.more))
        .accessibilityIdentifier("player.more")
    }

    private func item(
        _ title: LocalizedStringResource,
        _ icon: String,
        action: @escaping (TrackRecord) -> Void
    ) -> some View {
        Button {
            Task {
                guard let track = environment.player.currentTrack,
                      let record = await environment.record(of: track) else { return }
                action(record)
            }
        } label: {
            Label { Text(title) } icon: { Image(systemName: icon) }
        }
    }
}

struct PlayerFaceSwitch: View {
    @Binding var face: PlayerFace

    @Environment(\.designTokens) private var tokens

    var body: some View {
        HiFiSegments(
            NowPlayingStrings.modes,
            selection: $face,
            choices: [
                .init(
                    .deck,
                    tokens.look == .tube ? NowPlayingStrings.amplifier : NowPlayingStrings.cassette,
                    identifier: "player.face.deck"
                ),
                .init(.lyrics, MacAMPStrings.playerLyrics, identifier: "player.face.lyrics"),
                .init(.drive, NowPlayingStrings.drive, identifier: "player.face.drive"),
            ],
            inset: 6,
            height: 46,
            fillsWidth: true
        )
    }
}

struct TimeOfNightMenu: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var settings = settings
        Picker(selection: $settings.timeOfNight) {
            ForEach(TimeOfNight.allCases, id: \.self) { Text(NowPlayingStrings.name(of: $0)).tag($0) }
        } label: {
            Label { Text(NowPlayingStrings.timeOfNight) } icon: { Image(systemName: "moon.stars") }
        }
        .pickerStyle(.menu)
    }
}

/// A light symbol with room for a finger around it.
struct PlainIconStyle: ButtonStyle {
    @Environment(\.designTokens) private var tokens

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 19, weight: .semibold))
            .foregroundStyle(tokens.hifi.text.dark.color)
            .frame(width: 46, height: 46)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}
