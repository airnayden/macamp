// StatsParts — what the lists of "Your listening" share: the card, the song row, the
// replay curve, and the one way a duration or a share is written.
import DesignSystem
import Persistence
import Services
import SwiftUI
import ViewModels

enum StatsColumns {
    static let edge: CGFloat = 8
    static let gap: CGFloat = 16
    static let plays: CGFloat = 60
    static let time: CGFloat = 86
}

struct StatsCard<Content: View>: View {
    let title: LocalizedStringResource
    @ViewBuilder let content: Content

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.system(size: 15.5, weight: .semibold))
                .foregroundStyle(tokens.hifi.text.resolve(scheme))
                .lineLimit(1)
                .padding(.horizontal, StatsColumns.edge)
                .padding(.bottom, 10)
                .accessibilityAddTraits(.isHeader)
            content
        }
        .padding(.horizontal, 10)
        .padding(.top, 16)
        .padding(.bottom, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .hiFiCard()
    }
}

/// A line that stands where a list would.
struct StatsNote: View {
    let text: LocalizedStringResource

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    init(_ text: LocalizedStringResource) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(.system(size: 13))
            .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, StatsColumns.edge)
            .padding(.bottom, 8)
    }
}

struct StatsFigure: View {
    let text: String
    let isStrong: Bool

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    init(_ text: String, isStrong: Bool = false) {
        self.text = text
        self.isStrong = isStrong
    }

    var body: some View {
        Text(verbatim: text)
            .font(.system(size: 13.5, weight: isStrong ? .semibold : .medium).monospacedDigit())
            .foregroundStyle((isStrong ? tokens.hifi.text : tokens.hifi.label).resolve(scheme))
            .lineLimit(1)
    }
}

/// A song out of the history. The history keeps its own words, so there is always something
/// to show; only while the file is still in the library is there something to play.
struct StatsSongRow<Figures: View>: View {
    let title: String?
    let artist: String?
    let song: ProfileScopedTrack?
    let sheets: SongSheets
    /// What a double-click plays; the song alone unless the screen says otherwise. A ranking
    /// is no running order, so the rest of the list is not queued behind it.
    var onPlay: (() -> Void)?
    @ViewBuilder let figures: Figures

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @State private var isHovered = false

    var body: some View {
        if let track = song?.track {
            row
                .background { highlight }
                .contentShape(Rectangle())
                .onHover { isHovered = $0 }
                .onTapGesture(count: 2) { play(track) }
                .contextMenu { SongMenu(songs: [track], sheets: sheets, onPlay: { play(track) }, extra: {}) }
        } else {
            row
                .opacity(0.6)
                .help(Text(StatsStrings.leftLibrary))
        }
    }

    private var row: some View {
        HStack(spacing: StatsColumns.gap) {
            HStack(spacing: 12) {
                cover
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: Self.name(title))
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(
                            isCurrent ? CoverGlow.macAMP.glyph(for: scheme).color : tokens.hifi.text.resolve(scheme)
                        )
                    if let artistId = song?.track.artistId, let artist, !artist.isEmpty {
                        ArtistLink(name: artist, artistId: artistId)
                            .font(.system(size: 12.5, weight: .medium))
                            .hiFiInk()
                    } else {
                        Text(verbatim: Self.name(artist))
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                    }
                }
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                if let song { KaraokeMark(filePath: song.track.filePath, isRowHovered: isHovered) }
            }
            figures
        }
        .padding(.horizontal, StatsColumns.edge)
        .frame(height: 50)
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private var cover: some View {
        if let track = song?.track {
            SongCover(
                track: track,
                isCurrent: isCurrent,
                isPlaying: isCurrent && environment.player.isPlaying,
                isRowHovered: isHovered,
                onPlay: { isCurrent ? environment.player.togglePlayPause() : play(track) }
            )
        } else {
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .strokeBorder(
                    tokens.hifi.veil.resolve(scheme).opacity(0.2),
                    style: StrokeStyle(lineWidth: 1, dash: [3])
                )
                .frame(width: SongColumns.coverSize, height: SongColumns.coverSize)
        }
    }

    @ViewBuilder
    private var highlight: some View {
        if isCurrent || isHovered {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(tokens.hifi.veil.resolve(scheme).opacity(isCurrent ? 0.13 : 0.07))
        }
    }

    private var isCurrent: Bool {
        song?.track.id != nil && song?.track.id == environment.player.currentTrack?.trackID
    }

    private func play(_ track: TrackRecord) {
        if let onPlay { return onPlay() }
        environment.coordinator.setQueue([TrackRef(record: track)], startingAt: 0, source: .stats)
        environment.queue.refresh()
    }

    /// The history keeps an empty text, or none, for what it never knew.
    private static func name(_ text: String?) -> String {
        guard let text, !text.isEmpty else { return String(localized: StatsStrings.unknown) }
        return text
    }
}

/// Where in a song the listener keeps going back to: the shape that also stands behind the
/// player's time line. Empty for a song that was not heard often enough to have one.
struct ReplayCurve: View {
    let intensities: [Float]?

    @Environment(\.designTokens) private var tokens
    @Environment(\.coverGlow) private var glow
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack(alignment: .bottom) {
            tokens.hifi.veil.resolve(scheme).opacity(0.16).frame(height: 1)
            if let intensities {
                let shape = ReplayHeatShape(intensities: intensities)
                shape.fill(glow.high.color.opacity(scheme == .dark ? 0.42 : 0.3))
                shape.stroke(line, lineWidth: 1.2)
            }
        }
        .frame(height: 28)
        .accessibilityHidden(true)
    }

    private var line: Color {
        scheme == .dark ? glow.low.color : glow.glyph(for: scheme).color
    }
}

/// The one place the page turns numbers into words, so that every list writes a duration or
/// a share alike. What it returns is already in the listener's language.
enum StatsValueFormat {
    /// Seconds for anything under a minute, which hours and minutes would leave empty.
    static func shortDuration(_ seconds: Double) -> String {
        let clamped = max(0, seconds)
        guard clamped >= 60 else {
            return Duration.seconds(clamped)
                .formatted(.units(allowed: [.seconds], width: .narrow, zeroValueUnits: .show(length: 1)))
        }
        return Duration.seconds(clamped)
            .formatted(.units(allowed: [.hours, .minutes], width: .narrow, maximumUnitCount: 2))
    }

    /// `December 2024` for the digest's `2024-12`.
    static func month(_ key: String, locale: Locale = .autoupdatingCurrent) -> String {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 2,
              let date = Calendar.current.date(from: DateComponents(year: parts[0], month: parts[1]))
        else { return key }
        return date.formatted(Date.FormatStyle(locale: locale).month(.wide).year())
    }

    static func percent(_ ratio: Double) -> String {
        ratio.formatted(.percent.precision(.fractionLength(0)))
    }
}
