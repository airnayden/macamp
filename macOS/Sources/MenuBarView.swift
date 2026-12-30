// MenuBarView — the little player that opens from the menu bar.
//
// A cut-out of the player: the MacAMP picture with the song on it, and below it the same
// brushed metal, glass display, keys and slider as at the foot of the window. It is made of the
// player bar's own parts, so whatever is done here is the same thing there.
//
// It never shows the live spectrum: opening it must not wake up the audio tap and the
// graphics chip (see `VisualizerViewModel`).
//
// `.menuBarExtraStyle(.window)` makes this content anew on each opening, so everything is
// read once per opening and nothing is kept up to date in between.
import AppKit
import CoreGraphics
import DesignSystem
import Persistence
import Services
import SwiftUI

struct MenuBarView: View {
    static let width: CGFloat = 360
    static let edge: CGFloat = 16

    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings
    @Environment(\.openWindow) private var openWindow

    @State private var hostingWindow: NSWindow?

    var body: some View {
        VStack(spacing: 0) {
            MiniPicture()
            VStack(spacing: 0) {
                MiniDisplay()
                MiniLyrics()
                PlayerBarTransport(width: Self.width - 2 * Self.edge, height: 58)
                    .padding(.top, 14)
                PlayerBarVolume()
                    .padding(.top, 12)
                MiniFoot(onOpen: showMainWindow)
                    .padding(.top, 14)
            }
            .padding(.horizontal, Self.edge)
            .padding(.top, 14)
            .padding(.bottom, 12)
            .background { MetalSurface() }
        }
        .frame(width: Self.width)
        .background(MenuBarWindowAccessor { window in
            hostingWindow = window
            followAppearance()
        })
        .followsCoverColours()
        .designTokens(settings.designTokens)
        .onChange(of: settings.colorScheme) { followAppearance() }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(MenuBarStrings.miniPlayer))
    }

    /// Night or day, as chosen in Settings. `preferredColorScheme` does nothing in the window
    /// of a menu bar extra.
    private func followAppearance() {
        hostingWindow?.appearance = switch settings.colorScheme {
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        default: nil
        }
    }

    private func showMainWindow() {
        hostingWindow?.close()
        NSApp.activate()
        openWindow(id: "main")
    }
}

// MARK: - The song on the picture

private struct MiniPicture: View {
    static let height: CGFloat = 220
    /// The whole width of the artwork, of which the bolt is to be seen.
    private static let artworkWidth: CGFloat = 754

    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    @State private var cover: CGImage?
    @State private var song: TrackRecord?

    var body: some View {
        HStack(spacing: 14) {
            coverFace
            words
            if let song, song.id == environment.player.currentTrack?.trackID {
                PlayerBarHeart(track: song)
            }
        }
        .padding(.horizontal, MenuBarView.edge + 2)
        .padding(.bottom, 15)
        .frame(width: MenuBarView.width, height: Self.height, alignment: .bottomLeading)
        .background { picture }
        .clipped()
        .task(id: environment.player.artwork?.contentHash) {
            cover = AlbumArtImage.decode(environment.player.artwork?.data, maxPixel: 116)
        }
        .task(id: environment.player.currentTrack?.trackID) { song = environment.playingRecord() }
    }

    private var picture: some View {
        let ground = tokens.hifi.stage.resolve(scheme)
        return ZStack(alignment: .top) {
            ground
            Image(settings.artworkName(for: scheme))
                .resizable()
                .frame(width: Self.artworkWidth, height: Self.artworkWidth * StageGeometry.aspect)
        }
        .frame(width: MenuBarView.width, height: Self.height, alignment: .top)
        // It is larger than what is to be seen of it.
        .allowsHitTesting(false)
        .overlay {
            LinearGradient(
                stops: [
                    Gradient.Stop(color: ground.opacity(0), location: 0.3),
                    Gradient.Stop(color: ground.opacity(0.78), location: 0.78),
                    Gradient.Stop(color: ground.opacity(0.9), location: 1),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var coverFace: some View {
        if let cover {
            Image(decorative: cover, scale: 1)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: 58, height: 58)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .shadow(color: .black.opacity(0.5), radius: 7, y: 4)
        } else {
            Image(systemName: environment.player.currentTrack == nil ? "recordingtape" : "music.note")
                .font(.system(size: 21))
                .foregroundStyle(tokens.hifi.textSoft.dark.color.opacity(0.6))
                .frame(width: 58, height: 58)
                .onGlass(cornerRadius: 6)
                .accessibilityHidden(true)
        }
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 3) {
            if let track = environment.player.currentTrack {
                title(Text(verbatim: track.title ?? track.url.deletingPathExtension().lastPathComponent))
                if let artist = track.artist, !artist.isEmpty {
                    Text(verbatim: artist)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                        .lineLimit(1)
                }
            } else {
                title(Text(MacAMPStrings.notPlaying))
            }
        }
        .onArtwork(scheme)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func title(_ text: Text) -> some View {
        text
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(tokens.hifi.text.resolve(scheme))
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - The display and the line being sung

private struct MiniDisplay: View {
    private static let padding: CGFloat = 12

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens

    var body: some View {
        // The tube look's dial and number tubes stand on the metal itself.
        let padding = tokens.look == .tube ? 0 : Self.padding
        let plan = PlayerDisplayLayout(
            width: MenuBarView.width - 2 * MenuBarView.edge - 2 * padding,
            isCompact: true,
            duration: environment.player.duration,
            wantsSpectrum: false,
            look: tokens.look
        )
        let row = PlayerBarSeek(plan: plan)
            .padding(.horizontal, padding)
            .frame(maxWidth: .infinity)
            .frame(height: 88)
        if tokens.look == .tube { row } else { row.onGlass() }
    }
}

/// The line being sung, for songs that have their words with times.
private struct MiniLyrics: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            // Its height stays between two lines, or everything below would jump.
            if !environment.lyrics.lines.isEmpty {
                Text(verbatim: line)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(tokens.hifi.text.resolve(scheme))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity)
                    .frame(height: 20)
                    .id(line)
                    .transition(.opacity)
                    .padding(.top, 13)
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: line)
        .background { LyricsClock(interval: 0.25) }
    }

    private var line: String {
        let lyrics = environment.lyrics
        guard let index = lyrics.activeLineIndex, lyrics.lines.indices.contains(index) else { return "" }
        return lyrics.lines[index].text
    }
}

// MARK: - The foot

private struct MiniFoot: View {
    let onOpen: () -> Void

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @Environment(\.locale) private var locale

    @State private var next: TrackRef?

    var body: some View {
        VStack(spacing: 10) {
            Rectangle()
                .fill(tokens.hifi.veil.resolve(scheme).opacity(0.14))
                .frame(height: 1)
            HStack(spacing: 14) {
                nextSong.frame(maxWidth: .infinity, alignment: .leading)
                Button(action: onOpen) {
                    Text(MenuBarStrings.open)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(tokens.hifi.gold.resolve(scheme))
                        .fixedSize()
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
                .accessibilityIdentifier("menubar.open")
                Button { NSApp.terminate(nil) } label: {
                    Image(systemName: "power")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                        .frame(width: 20, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
                .help(Text(MenuBarStrings.quit))
                .accessibilityLabel(Text(MenuBarStrings.quit))
                .accessibilityIdentifier("menubar.quit")
            }
        }
        .task(id: UpNextList.Key(environment)) {
            environment.queue.refresh()
            next = environment.queue.manualEntries.first ?? environment.queue.upcoming(limit: 1).first
        }
    }

    @ViewBuilder
    private var nextSong: some View {
        if let next {
            let title = next.title ?? next.url.deletingPathExtension().lastPathComponent
            Text(AttributedString(
                MenuBarStrings.next(title), locale: locale, pointingOut: title, in: tokens.hifi.text.resolve(scheme)
            ))
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
            .lineLimit(1)
            .help(Text(verbatim: title))
        }
    }
}

// MARK: - Popover dismissal

/// Captures the popover's hosting `NSWindow` so ``MenuBarView/showMainWindow()``
/// can dismiss the panel before activating the app.
///
/// `MenuBarExtra` publishes no presented-state binding on any shipping SDK. Its
/// one `Binding<Bool>` initializer controls whether the STATUS ITEM EXISTS, so
/// binding it would delete the menu-bar icon rather than close the popover.
/// Closing the hosting window is the supported dismissal — never that binding.
private struct MenuBarWindowAccessor: NSViewRepresentable {
    let onResolve: (NSWindow?) -> Void

    /// Resolves on the next run-loop turn — the same live-window seam
    /// ``SettingsWindowResizable`` uses. Reading `window` synchronously from
    /// `viewDidMoveToWindow` reports it back inside SwiftUI's own update pass.
    final class Helper: NSView {
        var onResolve: ((NSWindow?) -> Void)?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                onResolve?(window)
            }
        }
    }

    func makeNSView(context _: Context) -> Helper {
        let view = Helper()
        view.onResolve = onResolve
        return view
    }

    func updateNSView(_ nsView: Helper, context _: Context) {
        nsView.onResolve = onResolve
    }
}

#Preview {
    MenuBarView()
        .environment(AppEnvironment.preview())
        .environment(AppSettings.preview)
        .environment(PlayIntent())
}
