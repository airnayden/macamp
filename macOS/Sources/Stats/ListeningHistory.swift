// ListeningHistory — the three lists that do not follow the chosen period: the latest
// plays, the songs with a part that is replayed, and the most played ones by the library's
// own counters.
import DesignSystem
import Persistence
import Services
import SwiftUI
import ViewModels

struct ListeningHistory: View {
    let model: ListeningStatsViewModel
    let lifetime: [ProfileScopedTrack]
    let width: CGFloat
    let sheets: SongSheets

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @State private var chosen = List.recent

    private enum List: Hashable, CaseIterable {
        case recent, replayed, lifetime
    }

    private static let agoWidth: CGFloat = 130
    private static let wideFrom: CGFloat = 640

    var body: some View {
        if let shown {
            VStack(alignment: .leading, spacing: 0) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 16) {
                        heading
                        Spacer(minLength: 0)
                        choice(shown)
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        heading
                        choice(shown)
                    }
                }
                Text(caption(shown))
                    .font(.system(size: 13))
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6)
                    .padding(.bottom, 10)
                    .padding(.horizontal, StatsColumns.edge)
                LazyVStack(spacing: 0) { rows(shown) }
            }
            .padding(.horizontal, 10)
            .padding(.top, 14)
            .padding(.bottom, 10)
            .hiFiCard()
        }
    }

    private var heading: some View {
        Text(StatsStrings.historyGroupTitle)
            .font(.system(size: 15.5, weight: .semibold))
            .foregroundStyle(tokens.hifi.text.resolve(scheme))
            .lineLimit(1)
            .padding(.leading, StatsColumns.edge)
            .accessibilityAddTraits(.isHeader)
    }

    // MARK: Which list

    private var available: [List] {
        List.allCases.filter { list in
            switch list {
            case .recent: !model.recentPlays.isEmpty
            case .replayed: !model.replayedRows.isEmpty
            case .lifetime: !lifetime.isEmpty
            }
        }
    }

    private var shown: List? {
        available.contains(chosen) ? chosen : available.first
    }

    private func choice(_ shown: List) -> some View {
        HiFiSegments(
            StatsStrings.historyGroupTitle,
            selection: Binding(get: { shown }, set: { chosen = $0 }),
            choices: available.map { list in
                switch list {
                case .recent: .init(list, StatsStrings.recentPlays, identifier: "stats.history.recent")
                case .replayed: .init(list, StatsStrings.mostReplayed, identifier: "stats.history.replayed")
                case .lifetime: .init(list, StatsStrings.lifetimeMostPlayed, identifier: "stats.history.lifetime")
                }
            }
        )
    }

    private func caption(_ list: List) -> LocalizedStringResource {
        switch list {
        case .recent: StatsStrings.recentCaption
        case .replayed: StatsStrings.replayedCaption
        case .lifetime: StatsStrings.lifetimeCaption
        }
    }

    // MARK: Rows

    @ViewBuilder
    private func rows(_ list: List) -> some View {
        switch list {
        case .recent:
            ForEach(model.recentPlays) { recentRow($0) }
                .accessibilityIdentifier("stats.recentPlays")
        case .replayed:
            ForEach(model.replayedRows.prefix(ListeningStatsViewModel.replayedDisplayLimit)) { replayedRow($0) }
        case .lifetime:
            ForEach(lifetime, id: \.track.id) { lifetimeRow($0) }
        }
    }

    private func recentRow(_ play: RecentPlay) -> some View {
        StatsSongRow(title: play.event.title, artist: play.event.artistName, song: play.resolved, sheets: sheets) {
            if play.event.skipped {
                Image(systemName: "forward.end.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                    .help(Text(StatsStrings.skippedBadge))
                    .accessibilityLabel(Text(StatsStrings.skippedBadge))
            }
            StatsFigure(StatsValueFormat.shortDuration(play.event.secondsListened))
                .frame(width: StatsColumns.time, alignment: .trailing)
            StatsFigure(Date(timeIntervalSince1970: play.event.startedAt).formatted(.relative(presentation: .named)))
                .frame(width: Self.agoWidth, alignment: .trailing)
        }
    }

    /// The share comes last and strongest: it is what the list is ordered by.
    private func replayedRow(_ row: ReplayedRow) -> some View {
        StatsSongRow(title: row.identity.title, artist: row.identity.artistName, song: row.resolved, sheets: sheets) {
            if width >= Self.wideFrom {
                ReplayCurve(intensities: row.intensities)
                    .frame(width: min(320, width * 0.3))
            }
            Text(StatsStrings.passes(count: row.totalPasses))
                .font(.system(size: 13.5, weight: .medium).monospacedDigit())
                .foregroundStyle(tokens.hifi.label.resolve(scheme))
                .lineLimit(1)
                .frame(width: Self.agoWidth, alignment: .trailing)
            StatsFigure(StatsValueFormat.percent(row.replayAffinity), isStrong: true)
                .frame(width: StatsColumns.plays, alignment: .trailing)
                .help(Text(StatsStrings.replayAffinity))
                .accessibilityLabel(Text(StatsStrings.replayAffinity))
                .accessibilityValue(Text(verbatim: StatsValueFormat.percent(row.replayAffinity)))
        }
    }

    private func lifetimeRow(_ song: ProfileScopedTrack) -> some View {
        StatsSongRow(
            title: song.track.displayTitle,
            artist: song.track.artistName,
            song: song,
            sheets: sheets,
            onPlay: { playAll(from: song) },
            figures: {
                Text(StatsPanelStrings.playCount(song.playCount))
                    .font(.system(size: 13.5, weight: .semibold).monospacedDigit())
                    .foregroundStyle(tokens.hifi.text.resolve(scheme))
                    .lineLimit(1)
                StatsFigure(song.track.duration.map(SongWaveGeometry.clock) ?? "")
                    .frame(width: StatsColumns.time, alignment: .trailing)
                FavouriteButton(isFavourite: song.isFavourite) {
                    TrackRowActions(environment: environment)
                        .toggleFavourite(song.track, wasFavourite: song.isFavourite)
                }
                .font(.system(size: 14))
                .hiFiInk()
                .frame(width: SongColumns.heartWidth)
            }
        )
    }

    /// This one list is played through: the listener's favourites, from the chosen one on.
    private func playAll(from song: ProfileScopedTrack) {
        environment.coordinator.setQueue(
            lifetime.map { TrackRef(record: $0.track) },
            startingAt: lifetime.firstIndex { $0.track.id == song.track.id } ?? 0,
            source: .stats
        )
        environment.queue.refresh()
    }
}
