// SongLyrics — the words of the playing song, with the line being sung lit up.
//
// In the right panel and, larger, in the full player. A click on a line plays from there.
// The time comes from the player itself several times a second rather than from its
// half-second progress tick, so a line lights up when it is sung and not a moment later.
import DesignSystem
import Lyrics
import SwiftUI
import ViewModels

struct SongLyrics: View {
    let size: CGFloat
    /// Between the edge and the words.
    let inset: CGFloat
    /// The start of the names the UI tests know the parts by.
    let identifier: String

    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        let lyrics = environment.lyrics
        Group {
            if lyrics.isLoading {
                LyricsLookupProgress(identifier: identifier)
            } else if !lyrics.lines.isEmpty {
                TimedLyrics(size: size, inset: inset)
            } else if !lyrics.untimedText.isEmpty {
                StillLyrics(text: lyrics.untimedText, size: size, inset: inset)
            } else {
                NoLyrics(
                    model: lyrics,
                    identifier: identifier,
                    onLookUp: environment.player.currentTrack == nil ? nil : { lookUp() }
                )
                .padding(.horizontal, inset)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(identifier)
    }

    private func lookUp() {
        environment.lookUpLyrics(online: true, explicit: true)
    }
}

/// Words that do not follow the music: they came without times, or belong to a song that is
/// not playing.
struct StillLyrics: View {
    let text: String
    let size: CGFloat
    let inset: CGFloat

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ScrollView {
            Text(verbatim: text)
                .font(.system(size: max(size * 0.78, 14), weight: .medium))
                .lineSpacing(5)
                .foregroundStyle(tokens.hifi.text.resolve(scheme))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, inset)
                .padding(.vertical, 10)
        }
        .fadesAtEnds()
    }
}

private struct TimedLyrics: View {
    let size: CGFloat
    let inset: CGFloat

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
                // A line is wider than its words by the ground it shows under the pointer.
                .padding(.horizontal, inset - TimedLine.overhang)
                .padding(.vertical, 10)
            }
            .fadesAtEnds()
            .onAppear { scroll(proxy, animated: false) }
            .onChange(of: environment.lyrics.activeLineIndex) { _, _ in scroll(proxy, animated: true) }
        }
    }

    private func scroll(_ proxy: ScrollViewProxy, animated: Bool) {
        withAnimation(animated && !reduceMotion ? .easeInOut(duration: 0.35) : nil) {
            // Before the first line of a song that starts over: back to the top.
            proxy.scrollTo(environment.lyrics.activeLineIndex ?? 0, anchor: .center)
        }
    }
}

private struct TimedLine: View {
    let line: LyricLine
    let isActive: Bool
    let size: CGFloat
    let action: () -> Void

    static let overhang: CGFloat = 12

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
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
                    .padding(.horizontal, Self.overhang)
                    .padding(.vertical, size * 0.36)
                    .background {
                        if isHovered {
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(tokens.hifi.veil.resolve(scheme).opacity(0.07))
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
        (isActive || isHovered ? tokens.hifi.text : tokens.hifi.quietWords).resolve(scheme)
    }
}

/// Says that there are no words, and offers to look for them.
struct NoLyrics: View {
    let model: LyricsViewModel
    /// The start of the names the UI tests know the button and its answer by.
    let identifier: String
    /// `nil` when there is no song to look for.
    let onLookUp: (() -> Void)?

    @Environment(AppSettings.self) private var settings
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(MacAMPStrings.lyricsEmptyTitle)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(tokens.hifi.text.resolve(scheme))
            Text(MacAMPStrings.lyricsEmptyMessage)
                .padding(.top, 5)
            if let onLookUp {
                if settings.onlineLyricsEnabled {
                    Button(action: onLookUp) { Text(MacAMPStrings.lyricsFetch) }
                        .buttonStyle(HiFiControlStyle())
                        .pointingHandCursor()
                        .padding(.top, 14)
                        .accessibilityIdentifier("\(identifier).fetch")
                    if let message = model.lookupMessage {
                        Text(message)
                            .padding(.top, 10)
                            .accessibilityIdentifier(model.fetchOutcome == .failed ? "\(identifier).fetch.failure" : "")
                    }
                } else {
                    Text(PreferencesStrings.onlineLyricsDisabledHint).padding(.top, 10)
                }
            }
        }
        .font(.system(size: 14))
        .lineSpacing(2)
        .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: 460, alignment: .leading)
        .padding(.top, 8)
    }
}

struct LyricsLookupProgress: View {
    let identifier: String

    var body: some View {
        ProgressView { Text(MacAMPStrings.lyricsFetching).font(.system(size: 13)) }
            .controlSize(.small)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityIdentifier("\(identifier).fetch.progress")
    }
}

/// Keeps the lyrics in time with the music. Draws nothing, so its ticks redraw nothing
/// either.
struct LyricsClock: View {
    /// Whether anyone can see the words. They are looked up either way, so that they are
    /// there when someone does.
    var isRunning = true
    var interval: TimeInterval = 0.1

    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings

    var body: some View {
        Color.clear
            .task(id: environment.player.currentTrack?.id) {
                environment.lookUpLyrics(online: settings.onlineLyricsEnabled)
                follow()
            }
            .onActiveTick(isActive: isRunning && ticks, every: interval) { follow() }
            // While paused only a jump in the song moves the words.
            .onChange(of: environment.player.elapsed) { _, _ in follow() }
            .onChange(of: environment.lyrics.lines.count) { _, _ in follow() }
            .onChange(of: isRunning) { _, _ in follow() }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private var ticks: Bool {
        environment.player.isPlaying && !environment.lyrics.lines.isEmpty
    }

    private func follow() {
        guard isRunning else { return }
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
