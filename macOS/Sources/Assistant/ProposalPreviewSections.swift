// ProposalPreviewSections — what each kind of suggestion looks like in the right panel: a new
// playlist as a cassette with its songs, a new order, a new name, changed tags.
//
// Every value that came out of a generator or off a file is `Text(verbatim:)`.
import DesignSystem
import Metadata
import Persistence
import SwiftUI
import ViewModels

// MARK: - A new playlist

struct SuggestedPlaylist<Keys: View>: View {
    let proposal: AIProposal
    let request: CreatePlaylistRequest
    let model: ProposalPreviewModel
    @ViewBuilder var keys: Keys

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            deck
            Text(verbatim: request.name)
                .font(.system(size: 21, weight: .semibold))
                .tracking(-0.3)
                .foregroundStyle(tokens.hifi.text.resolve(scheme))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 18)
            Text(verbatim: summary)
                .font(.system(size: 13.5, weight: .medium))
                .foregroundStyle(tokens.hifi.label.resolve(scheme))
                .accessibilityIdentifier("assistant.proposalSelectionCount")
                .padding(.top, 3)
            if let about = request.summary {
                words(Text(verbatim: about)).padding(.top, 8)
            }
            if request.querySpec?.lowConfidence == true {
                words(Text(ProposalPreviewStrings.lowConfidence)).padding(.top, 8)
            }
            keys.padding(.top, 14)
            EnergyBars(values: included.map { model.energies[$0] })
                .padding(.top, 18)
            SuggestedSongs(
                title: ProposalPreviewStrings.tracksSection,
                detail: AssistantScreenStrings.untick,
                trackIds: request.orderedTrackIds,
                model: model
            )
            .padding(.top, 20)
        }
    }

    private var deck: some View {
        DeckTape(content: tape, isLive: false, identifier: "assistant.cassette")
            .frame(width: 224, height: 140)
            .frame(height: 164)
            .behindDeckGlass()
            .padding(12)
            .deckCase()
            // A black machine by day too.
            .environment(\.colorScheme, .dark)
    }

    private var tape: DeckModel.Content {
        DeckModel.Content(
            tapeID: "proposal.\(proposal.id)",
            title: request.name,
            detail: "",
            label: proposal.tapeLabel,
            tape: nil,
            songs: [],
            song: 0
        )
    }

    private var included: [Int64] {
        request.orderedTrackIds.filter(model.isIncluded)
    }

    private var summary: String {
        SongListStrings.summary(
            count: included.count,
            seconds: included.reduce(0) { $0 + (model.songs[$1]?.duration ?? 0) }
        )
    }

    private func words(_ text: Text) -> some View {
        text
            .font(.system(size: 13.5))
            .lineSpacing(2)
            .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// How lively one song after the other is, in the lit cells of a meter.
///
/// Only shown when nearly every song has been measured: bars with gaps would look as if the
/// silent ones were calm.
struct EnergyBars: View {
    let values: [Double?]

    @Environment(\.designTokens) private var tokens
    @Environment(\.coverGlow) private var glow

    private static let most = 40

    var body: some View {
        let bars = Self.bars(values)
        if !bars.isEmpty {
            VStack(spacing: 7) {
                Canvas { context, size in
                    let step = size.width / CGFloat(bars.count)
                    let cell: CGFloat = 5
                    let rows = Int(size.height / cell)
                    for (column, value) in bars.enumerated() {
                        let lit = max(1, Int((value * Double(rows)).rounded()))
                        for row in 0 ..< lit {
                            let box = CGRect(
                                x: CGFloat(column) * step,
                                y: size.height - CGFloat(row + 1) * cell,
                                width: max(1, step - 2),
                                height: cell - 1.5
                            )
                            let share = Double(row) / Double(max(1, rows - 1))
                            context.fill(Path(box), with: .color(glow.low.mixed(with: glow.high, amount: share).color))
                        }
                    }
                }
                .frame(height: 50)
                HStack {
                    Text(AssistantScreenStrings.firstSong).frame(maxWidth: .infinity, alignment: .leading)
                    Text(AssistantScreenStrings.energy)
                    Text(AssistantScreenStrings.lastSong).frame(maxWidth: .infinity, alignment: .trailing)
                }
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(tokens.hifi.gold.dark.color.opacity(0.85))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            }
            .padding(12)
            .onGlass()
            .accessibilityElement(children: .combine)
        }
    }

    /// What to draw for these songs, `0...1`; nothing when too few are known. Long lists are
    /// drawn as averages of neighbours.
    static func bars(_ values: [Double?]) -> [Double] {
        let known = values.compactMap(\.self)
        guard known.count >= 3, Double(known.count) >= Double(values.count) * 0.8 else { return [] }
        guard known.count > most else { return known.map { min(max($0, 0), 1) } }
        return (0 ..< most).map { index in
            let part = known[index * known.count / most ..< (index + 1) * known.count / most]
            return min(max(part.reduce(0, +) / Double(part.count), 0), 1)
        }
    }
}

// MARK: - A new order

struct SuggestedOrder: View {
    let diff: PlaylistOrganizeDiff
    let model: ProposalPreviewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            if diff.additions.isEmpty, diff.removals.isEmpty, !diff.moves.isEmpty {
                EnergyBars(values: diff.proposedTrackIds.map { model.energies[$0] })
            }
            songs(ProposalPreviewStrings.additionsSection, diff.additions)
            songs(ProposalPreviewStrings.removalsSection, diff.removals)
            songs(ProposalPreviewStrings.movesSection, diff.moves)
        }
    }

    @ViewBuilder
    private func songs(_ title: LocalizedStringResource, _ trackIds: [Int64]) -> some View {
        if !trackIds.isEmpty {
            SuggestedSongs(title: title, trackIds: trackIds, model: model)
        }
    }
}

// MARK: - Songs with a tick

struct SuggestedSongs: View {
    let title: LocalizedStringResource
    var detail: LocalizedStringResource?
    let trackIds: [Int64]
    let model: ProposalPreviewModel

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let listed = Array(trackIds.prefix(ProposalPreviewModel.maxRows))
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                PanelHeading(title)
                Spacer(minLength: 0)
                TickAll(section: title, trackIds: listed, model: model)
            }
            if let detail {
                Text(detail)
                    .font(.system(size: 13))
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
            }
            ForEach(Array(listed.enumerated()), id: \.offset) { index, trackId in
                row(trackId)
                    .overlay(alignment: .top) {
                        if index > 0 { ReviewHairline().padding(.leading, SongColumns.checkWidth) }
                    }
            }
            .padding(.top, 6)
        }
    }

    private func row(_ trackId: Int64) -> some View {
        let song = model.songs[trackId]
        return HStack(spacing: 0) {
            ReviewTick(trackId: trackId, model: model)
            HStack(spacing: 10) {
                SongPicture(track: song)
                ReviewSongName(song: song)
                if let duration = song?.duration {
                    Text(verbatim: SongWaveGeometry.clock(duration))
                        .font(.system(size: 13, weight: .medium).monospacedDigit())
                        .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                }
            }
            .opacity(model.isIncluded(trackId) ? 1 : 0.42)
            // One element with a name: the title and the artist, or that the song is gone.
            .accessibilityElement(children: .combine)
            .accessibilityLabel(
                model.title(for: trackId).map { Text(verbatim: $0) } ?? Text(ProposalPreviewStrings.unknownTrack)
            )
        }
        .frame(height: 48)
    }
}

// MARK: - A new name

struct SuggestedName: View {
    let name: String
    let current: String?
    let label: TapeLabel

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 14) {
            TapeIcon(label: label, width: 52)
            VStack(alignment: .leading, spacing: 3) {
                if let current {
                    Text(verbatim: current)
                        .font(.system(size: 14, weight: .medium))
                        .strikethrough()
                        .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                }
                Text(verbatim: name)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(tokens.hifi.gold.resolve(scheme))
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .hiFiCard()
    }
}
