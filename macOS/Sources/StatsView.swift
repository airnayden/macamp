// StatsView — "Your listening": when music is played, what is played most, and the history.
//
// The page has two parts, because mixing them is how a statistics screen starts lying:
//
//  * What follows the period chosen in the header. Choosing another one costs no database
//    work: the view model loaded every period in one pass, so `selectedWindow` is only
//    read again (see `ListeningStatsViewModel`). Never reload on a change of it.
//  * The history at the bottom, which ignores the period: the latest plays, the parts
//    replayed most, and the library's own play counters.
import DesignSystem
import Persistence
import Services
import SwiftUI
import ViewModels

struct StatsView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings

    /// Built on the first load: a `@State` default would open repositories every time the
    /// view is made again.
    @State private var model: ListeningStatsViewModel?
    /// The library's own counters. Not from the digest: they are older than the detailed
    /// history and count plays it never saw.
    @State private var lifetime = LifetimePlays()
    @State private var sheets = SongSheets()

    /// From here on the artists and genres stand beside the songs, not below them.
    private static let besideFrom: CGFloat = 860
    private static let besideWidth: CGFloat = 280
    private static let gap: CGFloat = 16

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: String(localized: StatsPanelStrings.title)) {
                EmptyView()
            } buttons: {
                if case .history = stage {
                    ListeningPeriodPicker(selection: period)
                    HeaderButton(
                        icon: "arrow.clockwise",
                        title: StatsPanelStrings.refresh,
                        isIconOnly: true,
                        action: refresh
                    )
                    .accessibilityIdentifier("stats.refresh")
                }
                RightPanelButton()
            }
            content
        }
        .songSheets(sheets) { await load() }
        .task(id: profile) { await load() }
        .onFavouriteChange(in: environment) { change in
            for index in lifetime.songs.indices where change.trackIds.contains(lifetime.songs[index].track.id ?? 0) {
                lifetime.songs[index].isFavourite = change.isFavourite
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch stage {
        case .loading:
            LoadingScreen()
        case .empty:
            EmptyScreen(
                icon: LibrarySection.stats.systemImage,
                title: StatsPanelStrings.emptyTitle,
                message: StatsPanelStrings.emptyMessage
            )
            .accessibilityIdentifier("stats.emptyState")
        case let .history(model):
            page(model)
        }
    }

    private func page(_ model: ListeningStatsViewModel) -> some View {
        GeometryReader { proxy in
            let width = proxy.size.width - (ScreenMetrics.inset + 10) * 2
            ScrollView {
                VStack(alignment: .leading, spacing: Self.gap) {
                    ListeningPanel(model: model, narrator: narrator, profile: profile, width: width)
                    if (model.selectedWindowDigest?.totalPlays ?? 0) > 0 {
                        mostPlayed(model, width: width)
                    }
                    ListeningHistory(model: model, lifetime: lifetime.songs, width: width, sheets: sheets)
                        .padding(.top, 10)
                }
                .padding(.horizontal, ScreenMetrics.inset + 10)
                .padding(.top, 4)
                .padding(.bottom, 28)
            }
        }
    }

    @ViewBuilder
    private func mostPlayed(_ model: ListeningStatsViewModel, width: CGFloat) -> some View {
        if width >= Self.besideFrom {
            HStack(alignment: .top, spacing: Self.gap) {
                MostPlayedSongs(model: model, width: width - Self.besideWidth - Self.gap, sheets: sheets)
                VStack(spacing: Self.gap) { names(model) }
                    .frame(width: Self.besideWidth)
            }
        } else {
            MostPlayedSongs(model: model, width: width, sheets: sheets)
            HStack(alignment: .top, spacing: Self.gap) { names(model) }
        }
    }

    @ViewBuilder
    private func names(_ model: ListeningStatsViewModel) -> some View {
        MostPlayedNames(
            title: StatsStrings.topArtists,
            stats: model.selectedWindowDigest?.topArtists ?? [],
            areArtists: true
        )
        MostPlayedNames(title: StatsStrings.topGenres, stats: model.selectedWindowDigest?.topGenres ?? [])
    }

    // MARK: What there is to show

    private enum Stage {
        case loading, empty, history(ListeningStatsViewModel)
    }

    /// The spinner covers only the very first pass: loading again leaves the page in place.
    private var stage: Stage {
        guard let model, model.digest != nil || !model.isLoading else { return .loading }
        let recorded = model.digest?.window(.allTime)?.totalPlays ?? 0
        return recorded == 0 && lifetime.total == 0 && lifetime.songs.isEmpty ? .empty : .history(model)
    }

    private var period: Binding<ListeningWindowKind> {
        Binding(get: { model?.selectedWindow ?? .last30Days }, set: { model?.selectedWindow = $0 })
    }

    /// `nil` while the written insights are switched off, or the assistant as a whole is.
    private var narrator: (any InsightNarrating)? {
        settings.isEnabled(.insights) ? environment.intelligence?.narrator : nil
    }

    private var profile: Int64 {
        environment.profileService.activeProfile.id ?? ProfileRecord.guestID
    }

    // MARK: Loading

    private func refresh() {
        Task { await load() }
        environment.toast.show(text: String(localized: StatsPanelStrings.refreshed), icon: "arrow.clockwise")
    }

    private func load() async {
        let profile = profile
        let tracks = TrackRepository(environment.database)
        let model = model ?? ListeningStatsViewModel(
            digestBuilder: ListeningDigestBuilder(environment.database),
            events: PlayEventRepository(environment.database),
            heat: PlaySegmentHeatRepository(environment.database),
            tracks: tracks
        )
        var counted = LifetimePlays()
        counted.total = await (try? tracks.totalPlayCount(profileId: profile)) ?? 0
        counted.songs = await (try? tracks.topPlayedTracks(profileId: profile, limit: LifetimePlays.limit)) ?? []
        await model.refresh(profileId: profile)
        guard !Task.isCancelled else { return }
        lifetime = counted
        self.model = model
    }
}

/// What the library's play counters say, whatever the period.
private struct LifetimePlays {
    static let limit = 25

    var total = 0
    var songs: [ProfileScopedTrack] = []
}

/// The four periods side by side, or in a menu where the header has no room for them.
private struct ListeningPeriodPicker: View {
    @Binding var selection: ListeningWindowKind

    @Environment(\.showsControlWords) private var showsWords

    var body: some View {
        Group {
            if showsWords {
                HiFiSegments(
                    StatsStrings.windowFilterLabel,
                    selection: $selection,
                    choices: ListeningWindowKind.allCases.map {
                        .init($0, StatsStrings.windowName($0), identifier: "stats.window.\($0.rawValue)")
                    }
                )
            } else {
                Menu {
                    Picker(selection: $selection) {
                        ForEach(ListeningWindowKind.allCases, id: \.self) { kind in
                            Text(StatsStrings.windowName(kind)).tag(kind)
                        }
                    } label: {
                        Text(StatsStrings.windowFilterLabel)
                    }
                    .pickerStyle(.inline)
                } label: {
                    HStack(spacing: 6) {
                        Text(StatsStrings.windowName(selection))
                        Image(systemName: "chevron.up.chevron.down").font(.system(size: 9, weight: .bold))
                    }
                }
                .menuStyle(.button)
                .menuIndicator(.hidden)
                .buttonStyle(HiFiControlStyle())
                .fixedSize()
            }
        }
        .help(Text(StatsStrings.windowFilterHelp))
        .accessibilityIdentifier("stats.windowFilter")
    }
}

#Preview {
    StatsView()
        .environment(AppEnvironment.preview())
        .environment(AppSettings.preview)
        .environment(NavigationModel())
        .designTokens(.standard)
        .frame(width: 900, height: 700)
}
