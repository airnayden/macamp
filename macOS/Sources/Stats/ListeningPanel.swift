// ListeningPanel — the metal front of "Your listening": when in the day and the week music
// is played in the chosen period, and the four figures that sum the period up.
//
// It computes no statistics. The counts per hour and per weekday arrive finished from
// `ListeningDigestBuilder`; here they are only drawn, and the tallest one is picked out.
import DesignSystem
import Services
import SwiftUI
import ViewModels

struct ListeningPanel: View {
    let model: ListeningStatsViewModel
    /// `nil` hides the written insights altogether.
    let narrator: (any InsightNarrating)?
    let profile: Int64
    let width: CGFloat

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    private static let chartHeight: CGFloat = 196
    private static let weekdaysWidth: CGFloat = 236
    private static let figuresBesideFrom: CGFloat = 760

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            top
            if let digest, digest.totalPlays > 0 {
                HStack(spacing: 12) {
                    ListeningBars(
                        bars: hours(digest),
                        summary: hourSummary(digest),
                        identifier: "stats.hourChart"
                    )
                    ListeningBars(
                        bars: weekdays(digest),
                        summary: weekdaySummary(digest),
                        identifier: "stats.weekdayChart"
                    )
                    .frame(width: min(Self.weekdaysWidth, width * 0.3))
                }
                .frame(height: Self.chartHeight)
            }
            if let narrator {
                ListeningInsights(digest: digest, narrator: narrator)
                    .id(profile) // never tell one listener about another
            }
            if model.selectedWindow == .allTime, let month = model.digest?.rawHorizonYearMonth, !month.isEmpty {
                Text(StatsStrings.rawHorizonCaption(month: StatsValueFormat.month(month)))
                    .font(.system(size: 12.5))
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .metalCase()
        .accessibilityElement(children: .contain)
    }

    private var digest: ListeningWindowDigest? {
        model.selectedWindowDigest
    }

    // MARK: In words

    @ViewBuilder
    private var top: some View {
        if let busiest = model.mostActiveDaypart {
            if width >= Self.figuresBesideFrom {
                HStack(spacing: 32) {
                    headline(StatsStrings.mostIn(busiest.daypart))
                    Spacer(minLength: 0)
                    figures
                }
            } else {
                headline(StatsStrings.mostIn(busiest.daypart))
                figures
            }
        } else if narrator == nil {
            headline(StatsStrings.nothingPlayed)
        }
    }

    private func headline(_ text: LocalizedStringResource) -> some View {
        Text(text)
            .font(.system(size: 18, weight: .semibold))
            .foregroundStyle(tokens.hifi.text.resolve(scheme))
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    // MARK: In figures

    /// A period without plays shows no figures: "0 % played to the end" would be made up.
    @ViewBuilder
    private var figures: some View {
        if let digest, digest.totalPlays > 0 {
            HStack(alignment: .top, spacing: 26) {
                figure(digest.totalPlays.formatted(), StatsStrings.cardPlays)
                figure(StatsValueFormat.shortDuration(digest.totalListenedSeconds), StatsStrings.cardListeningTime)
                figure(
                    StatsValueFormat.percent(model.completionRate(for: model.selectedWindow)),
                    StatsStrings.cardCompletion
                )
                figure(StatsValueFormat.percent(digest.skipRate), StatsStrings.cardSkipRate)
            }
            .fixedSize(horizontal: width >= Self.figuresBesideFrom, vertical: false)
        }
    }

    private func figure(_ value: String, _ label: LocalizedStringResource) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: value)
                .font(HiFiFont.display(20, bold: true))
                .foregroundStyle(tokens.hifi.gold.resolve(scheme))
            Text(label)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .accessibilityElement(children: .combine)
    }

    // MARK: Hours and weekdays

    private func hours(_ digest: ListeningWindowDigest) -> [ListeningBar] {
        (0 ..< ListeningLocalTime.hoursPerDay).map { hour in
            let name = ClockHour.name(hour)
            return ListeningBar(
                name: name,
                mark: hour.isMultiple(of: ClockHour.markEvery) ? name : nil,
                plays: digest.hourHistogram.count > hour ? digest.hourHistogram[hour] : 0
            )
        }
    }

    /// From the day the listener's week starts on. The counts start on Sunday, and so do the
    /// calendar's names.
    private func weekdays(_ digest: ListeningWindowDigest) -> [ListeningBar] {
        let calendar = Calendar.current
        return (0 ..< ListeningLocalTime.daysPerWeek).map { offset in
            let day = (calendar.firstWeekday - 1 + offset) % ListeningLocalTime.daysPerWeek
            return ListeningBar(
                name: calendar.standaloneWeekdaySymbols[day],
                mark: calendar.shortStandaloneWeekdaySymbols[day],
                plays: digest.weekdayHistogram.count > day ? digest.weekdayHistogram[day] : 0
            )
        }
    }

    private func hourSummary(_ digest: ListeningWindowDigest) -> LocalizedStringResource {
        let counts = digest.hourHistogram
        guard let most = ListeningBar.busiest(counts) else { return StatsStrings.clockHourTitle }
        return StatsStrings.clockHourPeak(hour: most, plays: counts[most])
    }

    private func weekdaySummary(_ digest: ListeningWindowDigest) -> LocalizedStringResource {
        let counts = digest.weekdayHistogram
        guard let most = ListeningBar.busiest(counts) else { return StatsStrings.clockWeekdayTitle }
        return StatsStrings.clockWeekdayPeak(
            day: Calendar.current.standaloneWeekdaySymbols[most],
            plays: counts[most]
        )
    }
}

/// "22:00", or "10 PM" where that is how the hour is read.
enum ClockHour {
    static let markEvery = 3

    static func name(_ hour: Int, locale: Locale = .autoupdatingCurrent) -> String {
        let isTwelveHour = [.oneToTwelve, .zeroToEleven].contains(locale.hourCycle)
        guard isTwelveHour else { return "\(hour):00" }
        var style = Date.FormatStyle(locale: locale).hour()
        style.timeZone = .gmt
        return Date(timeIntervalSinceReferenceDate: Double(hour) * 3600).formatted(style)
    }
}

/// A short reading of the period in words, and the button that has it written anew.
///
/// When the words exist is decided by ``StatsInsightsModel``. They arrive finished in the
/// listener's language, so they are shown as they are.
private struct ListeningInsights: View {
    let digest: ListeningWindowDigest?

    @State private var model: StatsInsightsModel
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    init(digest: ListeningWindowDigest?, narrator: any InsightNarrating) {
        self.digest = digest
        _model = State(wrappedValue: StatsInsightsModel(narrator: narrator))
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            words
                .font(.system(size: 13.5))
                .lineSpacing(2)
                .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("stats.insightsCard")
            Button {
                Task { await model.refresh(for: digest) }
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(tokens.hifi.gold.resolve(scheme))
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(model.isGenerating)
            .pointingHandCursor()
            .help(Text(StatsInsightsStrings.refresh))
            .accessibilityLabel(Text(StatsInsightsStrings.refresh))
            .accessibilityIdentifier("stats.insights.refreshButton")
        }
        .task { await model.loadIfNeeded(for: digest) }
    }

    private var words: Text {
        if let narrative = model.narrative, !narrative.isEmpty { return Text(verbatim: narrative) }
        return Text(model.isGenerating ? StatsInsightsStrings.generating : StatsInsightsStrings.empty)
    }
}
