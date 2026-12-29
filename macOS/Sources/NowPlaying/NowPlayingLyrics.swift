// NowPlayingLyrics — the words of the song, large, with the line being sung lit up.
//
// A click on a line plays from there. The time comes from the player itself several times a
// second rather than from its half-second progress tick, so a line lights up when it is
// sung and not a moment later.
import DesignSystem
import Lyrics
import SwiftUI
import ViewModels

struct NowPlayingLyrics: View {
    let size: CGFloat

    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        let lyrics = environment.lyrics
        Group {
            if lyrics.isLoading {
                LyricsLookupProgress()
            } else if !lyrics.lines.isEmpty {
                TimedLyrics(size: size)
            } else if !lyrics.untimedText.isEmpty {
                ScrollView {
                    Text(verbatim: lyrics.untimedText)
                        .font(.system(size: size * 0.78, weight: .medium))
                        .lineSpacing(5)
                        .foregroundStyle(HiFiColors.standard.text.dark.color)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 26)
                        .padding(.vertical, 10)
                }
                .fadesAtEnds()
            } else {
                NoLyrics()
                    .padding(.horizontal, 26)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("nowPlaying.lyrics")
    }
}

private struct TimedLyrics: View {
    let size: CGFloat

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 3) {
                    // One value for the whole pass: the live array may be swapped for a
                    // shorter one between two reads.
                    let lines = environment.lyrics.lines
                    let active = environment.lyrics.activeLineIndex
                    ForEach(lines.indices, id: \.self) { index in
                        TimedLine(line: lines[index], isActive: index == active, size: size) {
                            environment.player.seek(to: lines[index].time ?? 0)
                        }
                        .id(index)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }
            .fadesAtEnds()
            .onAppear { scroll(proxy, animated: false) }
            .onChange(of: environment.lyrics.activeLineIndex) { _, _ in scroll(proxy, animated: true) }
        }
    }

    private func scroll(_ proxy: ScrollViewProxy, animated: Bool) {
        guard let index = environment.lyrics.activeLineIndex else { return }
        withAnimation(animated && !reduceMotion ? .easeInOut(duration: 0.35) : nil) {
            proxy.scrollTo(index, anchor: .center)
        }
    }
}

private struct TimedLine: View {
    let line: LyricLine
    let isActive: Bool
    let size: CGFloat
    let action: () -> Void

    @Environment(\.designTokens) private var tokens
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovered = false

    var body: some View {
        if line.text.trimmingCharacters(in: .whitespaces).isEmpty {
            Color.clear.frame(height: size * 0.7)
        } else {
            Button(action: action) {
                Text(verbatim: line.text)
                    .font(.system(size: size, weight: .semibold))
                    .tracking(-0.2)
                    .lineSpacing(2)
                    .multilineTextAlignment(.leading)
                    .foregroundStyle(ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12)
                    .padding(.vertical, size * 0.36)
                    .background {
                        if isHovered {
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(tokens.hifi.veil.dark.color.opacity(0.07))
                        }
                    }
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { isHovered = $0 }
            .pointingHandCursor()
            .help(Text(NowPlayingStrings.playFromHere))
            .accessibilityAddTraits(isActive ? .isSelected : [])
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: isActive)
        }
    }

    private var ink: Color {
        (isActive || isHovered ? tokens.hifi.text : tokens.hifi.quietWords).dark.color
    }
}

/// Says that there are no words, and offers to look for them.
struct NoLyrics: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings
    @Environment(\.designTokens) private var tokens

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(MacAMPStrings.lyricsEmptyTitle)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(tokens.hifi.text.dark.color)
            Text(MacAMPStrings.lyricsEmptyMessage)
                .padding(.top, 5)
            if environment.player.currentTrack != nil {
                if settings.onlineLyricsEnabled {
                    Button { environment.lookUpLyrics(online: true, explicit: true) } label: {
                        Text(MacAMPStrings.lyricsFetch)
                    }
                    .buttonStyle(HiFiControlStyle())
                    .pointingHandCursor()
                    .padding(.top, 14)
                    .accessibilityIdentifier("nowPlaying.lyrics.fetch")
                    if let message = environment.lyrics.lookupMessage {
                        Text(message).padding(.top, 10)
                    }
                } else {
                    Text(PreferencesStrings.onlineLyricsDisabledHint).padding(.top, 10)
                }
            }
        }
        .font(.system(size: 14))
        .lineSpacing(2)
        .foregroundStyle(tokens.hifi.textSoft.dark.color)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: 460, alignment: .leading)
        .padding(.top, 8)
    }
}

struct LyricsLookupProgress: View {
    var body: some View {
        ProgressView { Text(MacAMPStrings.lyricsFetching).font(.system(size: 13)) }
            .controlSize(.small)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Keeps the lyrics in time with the music while the full player is open. Draws nothing, so
/// its ticks redraw nothing either.
struct LyricsClock: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings

    var body: some View {
        Color.clear
            .task(id: environment.player.currentTrack?.id) {
                environment.lookUpLyrics(online: settings.onlineLyricsEnabled)
                follow()
            }
            .onActiveTick(isActive: environment.player.isPlaying && !environment.lyrics.lines.isEmpty, every: 0.1) {
                follow()
            }
            // While paused only a jump in the song moves the words.
            .onChange(of: environment.player.elapsed) { _, _ in follow() }
            .onChange(of: environment.lyrics.lines.count) { _, _ in follow() }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func follow() {
        environment.lyrics.updateHighlight(at: environment.coordinator.currentTime)
    }
}

extension View {
    /// Lets a long scrolling text end softly instead of being cut off.
    func fadesAtEnds(_ length: CGFloat = 26) -> some View {
        mask {
            VStack(spacing: 0) {
                LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: length)
                Color.black
                LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: length)
            }
        }
    }
}
