// KaraokeStage — the words to sing, big enough to read from across the room.
//
// The line being sung stands between the one before and the one after, and fills with
// colour word by word where the lyrics know when each word comes, and all at once where
// they do not.
import DesignSystem
import Lyrics
import Services
import SwiftUI
import ViewModels

struct KaraokeStage: View {
    let size: CGSize

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.locale) private var locale
    @State private var next: TrackRef?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 20) {
                if let track = environment.player.currentTrack {
                    Text(verbatim: name(of: track))
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(tokens.hifi.gold.dark.color)
                        .lineLimit(2)
                        .accessibilityIdentifier("nowPlaying.karaoke.song")
                }
                words
                KaraokeVersion().padding(.top, 6)
            }
            .frame(maxWidth: min(780, size.width * 0.62), alignment: .leading)
            Spacer(minLength: 0)
            nextSong
        }
        .padding(.top, NowPlayingLayout.topBar)
        .padding(.bottom, 26)
        .padding(.leading, NowPlayingLayout.edge + min(60, size.width * 0.04))
        .padding(.trailing, NowPlayingLayout.edge)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .task(id: environment.player.currentTrack?.id) {
            next = environment.queue.manualEntries.first ?? environment.queue.upcoming(limit: 1).first
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("nowPlaying.karaoke")
    }

    @ViewBuilder
    private var words: some View {
        let lyrics = environment.lyrics
        if !lyrics.lines.isEmpty {
            SungLines(lineSize: min(66, max(34, size.width * 0.046)), sideSize: min(30, max(20, size.width * 0.021)))
        } else if !lyrics.untimedText.isEmpty {
            ScrollView {
                Text(verbatim: lyrics.untimedText)
                    .font(.system(size: 22, weight: .semibold))
                    .lineSpacing(8)
                    .foregroundStyle(tokens.hifi.text.dark.color)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 20)
            }
            .fadesAtEnds()
        } else if lyrics.isLoading {
            LyricsLookupProgress(identifier: "nowPlaying.lyrics").frame(height: 80)
        } else {
            NoLyrics(
                model: lyrics,
                identifier: "nowPlaying.lyrics",
                onLookUp: environment.player.currentTrack == nil
                    ? nil : { environment.lookUpLyrics(online: true, explicit: true) }
            )
        }
    }

    @ViewBuilder
    private var nextSong: some View {
        if let next {
            let song = name(of: next)
            Text(AttributedString(
                NowPlayingStrings.nextToSing(song), locale: locale, pointingOut: song, in: tokens.hifi.gold.dark.color
            ))
            .font(.system(size: 13.5, weight: .medium))
            .foregroundStyle(tokens.hifi.textSoft.dark.color)
            .lineLimit(1)
        }
    }

    private func name(of track: TrackRef) -> String {
        let title = track.title ?? track.url.deletingPathExtension().lastPathComponent
        guard let artist = track.artist, !artist.isEmpty else { return title }
        var words = NowPlayingStrings.song(title, by: artist)
        words.locale = locale
        return String(localized: words)
    }
}

private struct SungLines: View {
    let lineSize: CGFloat
    let sideSize: CGFloat

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.coverGlow) private var glow
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let lines = environment.lyrics.lines
        let active = environment.lyrics.activeLineIndex
        let shown = KaraokeLines(lines: lines, active: active)
        VStack(alignment: .leading, spacing: 20) {
            side(shown.before, tokens.hifi.quietWords.dark.color)
            BalancedLines(twoLines: lineSize * 2.6) {
                current(shown.current, isSung: active != nil)
                    .font(.system(size: lineSize, weight: .bold))
                    .tracking(-lineSize * 0.022)
                    .lineSpacing(lineSize * 0.02)
                    .minimumScaleFactor(0.6)
                    .lineLimit(3)
            }
            // Room for two lines, so the words around it do not jump with every line.
            .frame(minHeight: lineSize * 2.45, alignment: .leading)
            .accessibilityIdentifier("nowPlaying.karaoke.line")
            side(shown.after, tokens.hifi.textSoft.dark.color)
        }
        .shadow(color: tokens.hifi.stage.dark.color.opacity(0.8), radius: 5)
        .id(shown.current?.index)
        .transition(.opacity)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: active)
    }

    private func side(_ line: KaraokeLines.Line?, _ color: Color) -> some View {
        Text(verbatim: line?.text ?? " ")
            .font(.system(size: sideSize, weight: .semibold))
            .foregroundStyle(color)
            .lineLimit(2)
            .accessibilityHidden(line == nil)
    }

    private func current(_ line: KaraokeLines.Line?, isSung: Bool) -> Text {
        guard let line else { return Text(verbatim: " ") }
        let open = tokens.hifi.text.dark.color
        guard isSung else { return Text(verbatim: line.text).foregroundStyle(open) }
        let sung = glow.glyph(for: .dark).color
        guard let split = line.split(at: environment.lyrics.activeWordIndex) else {
            return Text(verbatim: line.text).foregroundStyle(sung)
        }
        var words = AttributedString(split.sung)
        words.foregroundColor = sung
        var rest = AttributedString(split.open)
        rest.foregroundColor = open
        return Text(words + rest)
    }
}

/// The three lines on the stage. Before the first one comes, it already stands in the
/// middle, waiting.
struct KaraokeLines: Equatable {
    struct Line: Equatable {
        let index: Int
        let text: String
        var words: [String]?

        /// The line up to and including the word being sung, and the rest of it. `nil`
        /// when the lyrics do not say when each word comes.
        func split(at word: Int?) -> (sung: String, open: String)? {
            guard let words, words.count > 1 else { return nil }
            let count = min(words.count, (word ?? -1) + 1)
            let sung = words[..<count].joined(separator: " ")
            let open = words[count...].joined(separator: " ")
            return (count > 0 && count < words.count ? sung + " " : sung, open)
        }
    }

    let before: Line?
    let current: Line?
    let after: Line?

    init(lines: [LyricLine], active: Int?) {
        // Pauses are empty lines. They keep their turn in the middle, but nobody needs one
        // announced beside the words.
        let current = active.flatMap { lines.indices.contains($0) ? $0 : nil }
            ?? lines.firstIndex { !Self.isBlank($0) }
        self.current = current.map { Self.line($0, lines) }
        let start = current ?? 0
        before = active == nil
            ? nil
            : lines[..<min(start, lines.count)].lastIndex { !Self.isBlank($0) }.map { Self.line($0, lines) }
        after = lines.indices.first { $0 > start && !Self.isBlank(lines[$0]) }.map { Self.line($0, lines) }
    }

    private static func isBlank(_ line: LyricLine) -> Bool {
        line.text.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private static func line(_ index: Int, _ lines: [LyricLine]) -> Line {
        let words = lines[index].words?.map { $0.text.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        return Line(index: index, text: isBlank(lines[index]) ? "♪" : lines[index].text, words: words)
    }
}

/// While the singer cannot be taken out yet: what is needed for it, and the button.
private struct KaraokeVersion: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens

    var body: some View {
        switch environment.player.karaokeButtonState {
        case .renderable where environment.player.currentTrack != nil:
            VStack(alignment: .leading, spacing: 12) {
                words(NowPlayingStrings.noKaraokeYet)
                Button { environment.player.requestKaraokeRender() } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "microphone").font(.system(size: 12, weight: .bold))
                        Text(MacAMPStrings.karaokeRenderableHelp)
                    }
                }
                .buttonStyle(HiFiControlStyle(tone: .primary))
                .pointingHandCursor()
                .accessibilityIdentifier("nowPlaying.karaoke.make")
            }
        case .preparing:
            HStack(spacing: 12) {
                words(NowPlayingStrings.makingKaraoke)
                KaraokeVersionProgress()
            }
        case let .disabled(reason):
            words(reason.message)
        default:
            EmptyView()
        }
    }

    private func words(_ text: LocalizedStringResource) -> some View {
        Text(text)
            .font(.system(size: 14, weight: .medium))
            .lineSpacing(2)
            .foregroundStyle(tokens.hifi.textSoft.dark.color)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: 420, alignment: .leading)
    }
}

/// Reads the progress on its own, so its steps redraw nothing around it.
private struct KaraokeVersionProgress: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens

    var body: some View {
        let share = min(1, max(0, environment.player.karaokePreparationProgress ?? 0))
        Text(share, format: .percent.precision(.fractionLength(0)))
            .font(HiFiFont.display(18, bold: true))
            .foregroundStyle(tokens.hifi.gold.dark.color)
    }
}

extension AttributedString {
    /// A sentence with something in it that stands out from the words around it, wherever
    /// the language puts it.
    init(_ sentence: LocalizedStringResource, locale: Locale, pointingOut part: String, in color: Color) {
        var words = sentence
        words.locale = locale
        self.init(localized: words)
        if let range = range(of: part) { self[range].foregroundColor = color }
    }
}
