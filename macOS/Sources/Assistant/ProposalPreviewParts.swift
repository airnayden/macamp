// ProposalPreviewParts — what the suggestions in the right panel have in common: the ticks, a
// song's name, the line between two rows.
import DesignSystem
import Persistence
import SwiftUI
import ViewModels

/// Ticks a whole list, or unticks it. Of the listed rows only: unticking one that was never
/// drawn would be invisible.
struct TickAll: View {
    let section: LocalizedStringResource
    let trackIds: [Int64]
    let model: ProposalPreviewModel

    var body: some View {
        let isWhole = trackIds.allSatisfy(model.isIncluded)
        LinkButton(title: isWhole ? ProposalPreviewStrings.deselectAll : ProposalPreviewStrings.selectAll) {
            model.setIncluded(!isWhole, for: trackIds)
        }
        .accessibilityIdentifier("assistant.proposalSection.\(section.key).\(isWhole ? "deselectAll" : "selectAll")")
    }
}

struct ReviewTick: View {
    let trackId: Int64
    let model: ProposalPreviewModel

    var body: some View {
        SongCheckbox(isOn: model.isIncluded(trackId), name: ProposalPreviewStrings.includeTrack) {
            model.setIncluded(!model.isIncluded(trackId), for: trackId)
        }
        .accessibilityIdentifier("assistant.proposalTrack.\(trackId).included")
    }
}

struct ReviewSongName: View {
    let song: TrackRecord?

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            if let song {
                Text(verbatim: song.displayTitle)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(tokens.hifi.text.resolve(scheme))
                    .help(Text(verbatim: song.displayTitle))
                if let artist = song.artistName, !artist.isEmpty {
                    Text(verbatim: artist)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                }
            } else {
                Text(ProposalPreviewStrings.unknownTrack)
                    .font(.system(size: 14))
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
            }
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct ReviewHairline: View {
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Rectangle().fill(tokens.hifi.veil.resolve(scheme).opacity(0.1)).frame(height: 1)
    }
}
