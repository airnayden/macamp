// MostPlayedCards — what the chosen period was spent on: songs, artists and genres.
//
// A song names a file that may still exist, so its row plays it while it does. A row whose
// file has left the library keeps its place and its figures, and does nothing.
//
// The songs count only plays kept in detail, artists and genres also the monthly sums of
// older ones. Over all time a list of artists can therefore stand beside no songs at all;
// the note on the panel above says so once.
import DesignSystem
import Persistence
import Services
import SwiftUI
import ViewModels

struct MostPlayedSongs: View {
    let model: ListeningStatsViewModel
    let width: CGFloat
    let sheets: SongSheets

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    private static let curveFrom: CGFloat = 560

    var body: some View {
        StatsCard(title: StatsStrings.mostPlayedSongs) {
            if stats.isEmpty {
                StatsNote(StatsStrings.noSongDetail)
            } else {
                titles
                ForEach(stats, id: \.track.identityKey) { stat in
                    let song = model.resolvedTopTrack(stat, in: model.selectedWindow)
                    StatsSongRow(
                        title: stat.track.title,
                        artist: stat.track.artistName,
                        song: song,
                        sheets: sheets
                    ) {
                        if let curveWidth {
                            ReplayCurve(intensities: song?.track.id.flatMap { model.replayCurves[$0] })
                                .frame(width: curveWidth)
                        }
                        figure(stat.plays.formatted(), width: StatsColumns.plays, isStrong: true)
                        figure(StatsValueFormat.shortDuration(stat.listenedSeconds), width: StatsColumns.time)
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("stats.topSongs")
    }

    private var stats: [ListeningTrackStat] {
        Array((model.selectedWindowDigest?.topTracks ?? []).prefix(ListeningStatsViewModel.topListDisplayLimit))
    }

    /// No column for curves where no song has one yet, or where it would squeeze the titles.
    private var curveWidth: CGFloat? {
        guard width >= Self.curveFrom, !model.replayCurves.isEmpty else { return nil }
        return min(300, width * 0.3)
    }

    private var titles: some View {
        VStack(spacing: 7) {
            HStack(spacing: StatsColumns.gap) {
                Text(StatsStrings.columnSong)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let curveWidth {
                    Text(StatsStrings.columnReplayed).frame(width: curveWidth, alignment: .leading)
                }
                Text(StatsStrings.cardPlays).frame(width: StatsColumns.plays, alignment: .trailing)
                Text(StatsStrings.columnTime).frame(width: StatsColumns.time, alignment: .trailing)
            }
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundStyle(tokens.hifi.label.resolve(scheme))
            .lineLimit(1)
            .padding(.horizontal, StatsColumns.edge)
            tokens.hifi.veil.resolve(scheme).opacity(0.14).frame(height: 1)
        }
        .padding(.bottom, 5)
        .accessibilityHidden(true)
    }

    private func figure(_ text: String, width: CGFloat, isStrong: Bool = false) -> some View {
        StatsFigure(text, isStrong: isStrong).frame(width: width, alignment: .trailing)
    }
}

/// Artists or genres: names over many files, each with a bar as long as its share of the
/// first one's plays. An artist who is still in the library opens their page.
struct MostPlayedNames: View {
    let title: LocalizedStringResource
    let stats: [ListeningNameStat]
    var areArtists = false

    @Environment(AppEnvironment.self) private var environment
    @Environment(NavigationModel.self) private var nav
    @State private var artists: [String: ArtistRecord] = [:]

    private static let shown = 5

    var body: some View {
        StatsCard(title: title) {
            if rows.isEmpty {
                StatsNote(StatsStrings.nothingPlayed)
            }
            ForEach(rows, id: \.name) { stat in
                let artist = artists[stat.name]
                NameRow(
                    name: stat.name.isEmpty ? String(localized: StatsStrings.unknown) : stat.name,
                    plays: stat.plays,
                    share: Double(stat.plays) / Double(max(1, rows.first?.plays ?? 1)),
                    showsFace: areArtists,
                    artist: artist,
                    onOpen: artist?.id.map { id in { nav.openArtist(id) } }
                )
            }
        }
        .task(id: rows.map(\.name)) {
            guard areArtists else { return }
            let found = try? await ArtistRepository(environment.database).artists(named: rows.map(\.name))
            guard !Task.isCancelled else { return }
            artists = found ?? [:]
        }
    }

    private var rows: [ListeningNameStat] {
        Array(stats.prefix(Self.shown))
    }
}

private struct NameRow: View {
    let name: String
    let plays: Int
    let share: Double
    let showsFace: Bool
    let artist: ArtistRecord?
    let onOpen: (() -> Void)?

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @State private var isHovered = false

    var body: some View {
        if let onOpen {
            Button(action: onOpen) { row }
                .buttonStyle(.plain)
                .onHover { isHovered = $0 }
                .pointingHandCursor()
        } else {
            row
        }
    }

    private var row: some View {
        HStack(spacing: 12) {
            if showsFace { ArtistFace(artist: artist) }
            VStack(spacing: 5) {
                HStack(spacing: 10) {
                    Text(verbatim: name)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle((isHovered ? tokens.hifi.gold : tokens.hifi.text).resolve(scheme))
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    StatsFigure(plays.formatted())
                }
                GeometryReader { proxy in
                    Capsule()
                        .fill(tokens.hifi.veil.resolve(scheme).opacity(0.13))
                        .overlay(alignment: .leading) {
                            Capsule()
                                .fill(tokens.hifi.gold.resolve(scheme))
                                .frame(width: max(4, proxy.size.width * share))
                        }
                }
                .frame(height: 4)
            }
        }
        .padding(.horizontal, StatsColumns.edge)
        .frame(height: showsFace ? 48 : 42)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: name))
        .accessibilityValue(Text(StatsPanelStrings.playCount(plays)))
    }
}
