// PlayerLyrics — the words of the song, large, with the line being sung lit up. A tap on a line
// plays from there.
import DesignSystem
import Lyrics
import SwiftUI
import ViewModels

struct PlayerLyrics: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens

    static let inset: CGFloat = 22

    var body: some View {
        let lyrics = environment.lyrics
        Group {
            if lyrics.isLoading {
                Waiting()
            } else if !lyrics.lines.isEmpty {
                TimedLyrics()
            } else if !lyrics.untimedText.isEmpty {
                ScrollView {
                    Text(verbatim: lyrics.untimedText)
                        .words(18)
                        .lineSpacing(6)
                        .foregroundStyle(tokens.hifi.text.dark.color)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, Self.inset)
                        .padding(.vertical, 20)
                }
                .fadesAtEnds()
            } else {
                NothingHere(
                    icon: "quote.bubble",
                    title: MacAMPStrings.lyricsEmptyTitle,
                    message: MacAMPStrings.lyricsEmptyMessage
                )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("player.lyrics")
    }
}

private struct TimedLyrics: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    // One value for the whole pass: the live array may be swapped for a
                    // shorter one between two reads.
                    let lines = environment.lyrics.lines
                    let active = environment.lyrics.activeLineIndex
                    ForEach(lines.indices, id: \.self) { index in
                        TimedLine(line: lines[index], isActive: index == active) {
                            environment.player.seek(to: lines[index].time ?? 0)
                        }
                        .id(index)
                    }
                }
                .padding(.vertical, 24)
            }
            .scrollIndicators(.hidden)
            .fadesAtEnds()
            .onAppear { scroll(proxy, animated: false) }
            .onChange(of: environment.lyrics.activeLineIndex) { scroll(proxy, animated: true) }
        }
    }

    private func scroll(_ proxy: ScrollViewProxy, animated: Bool) {
        withAnimation(animated && !reduceMotion ? .easeInOut(duration: 0.35) : nil) {
            proxy.scrollTo(environment.lyrics.activeLineIndex ?? 0, anchor: .center)
        }
    }
}

private struct TimedLine: View {
    let line: LyricLine
    let isActive: Bool
    let action: () -> Void

    @Environment(\.designTokens) private var tokens
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if line.text.trimmingCharacters(in: .whitespaces).isEmpty {
            Color.clear.frame(height: 18)
        } else {
            Button(action: action) {
                Text(verbatim: line.text)
                    .words(24, .semibold)
                    .multilineTextAlignment(.leading)
                    .foregroundStyle((isActive ? tokens.hifi.text : tokens.hifi.quietWords).dark.color)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, PlayerLyrics.inset)
                    .padding(.vertical, 8)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(Text(NowPlayingStrings.playFromHere))
            .accessibilityAddTraits(isActive ? .isSelected : [])
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: isActive)
        }
    }
}

/// Reads the words of the song that plays and keeps them in time with it. Draws nothing, so
/// its ticks draw nothing anew either.
struct LyricsClock: View {
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        Color.clear
            .task(id: environment.player.currentTrack?.id) {
                lookUp()
                follow()
            }
            .onActiveTick(isActive: environment.player.isPlaying && !environment.lyrics.lines.isEmpty, every: 0.1) {
                follow()
            }
            // While paused only a jump in the song moves the words.
            .onChange(of: environment.player.elapsed) { follow() }
            .onChange(of: environment.lyrics.lines.count) { follow() }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func lookUp() {
        guard let track = environment.player.currentTrack else { return environment.lyrics.clear() }
        environment.lyrics.follow(request: LyricsRequest(
            trackURL: track.url,
            title: track.title,
            artist: track.artist,
            album: nil,
            duration: track.duration
        ))
    }

    private func follow() {
        environment.lyrics.updateHighlight(at: environment.coordinator.currentTime)
    }
}
