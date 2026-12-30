// SuggestedTags — changed tags in the right panel: a card for every song, and in it what is there
// now and what it would become.
//
// Every value that came out of a generator or off a file is `Text(verbatim:)`.
import DesignSystem
import Metadata
import Persistence
import SwiftUI
import ViewModels

struct SuggestedTags: View {
    let patches: [TagPatch]
    /// Off where the title says already which one it is.
    let namesFields: Bool
    let model: ProposalPreviewModel

    var body: some View {
        let listed = Array(patches.prefix(ProposalPreviewModel.maxRows))
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Spacer(minLength: 0)
                TickAll(section: ProposalPreviewStrings.tagsSection, trackIds: listed.map(\.trackId), model: model)
            }
            ForEach(Array(listed.enumerated()), id: \.offset) { _, patch in
                card(patch)
            }
        }
    }

    private func card(_ patch: TagPatch) -> some View {
        let song = model.songs[patch.trackId]
        let changes = TagChangeRow.changes(patch.patch, of: song)
        return HStack(alignment: .top, spacing: 0) {
            ReviewTick(trackId: patch.trackId, model: model)
                .padding(.top, -7)
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    SongPicture(track: song)
                    ReviewSongName(song: song)
                }
                .help(Text(verbatim: patch.fileURL.lastPathComponent))
                ReviewHairline()
                ForEach(changes) { change in
                    TagChangeLine(change: change, namesField: namesFields)
                }
                if changes.isEmpty { TagChangeLine(change: nil, namesField: true) }
            }
        }
        .opacity(model.isIncluded(patch.trackId) ? 1 : 0.45)
        .padding(.leading, 12)
        .padding(.trailing, 14)
        .padding(.vertical, 11)
        .hiFiCard(cornerRadius: 9)
    }

    /// The one genre all of them would get, when nothing else would change.
    static func sharedGenre(of patches: [TagPatch]) -> String? {
        guard let genre = patches.first?.patch.genre,
              patches.allSatisfy({ $0.patch == WritableMetadata(genre: genre) })
        else { return nil }
        return genre
    }
}

/// One "old → new" inside a card.
struct TagChangeRow: Identifiable {
    let label: LocalizedStringResource
    /// What the library knows the file has now.
    let old: String?
    /// `nil` for a cover, which has no words.
    let value: String?

    var id: String {
        label.key
    }

    /// A table rather than a chain of `if let`s: ten branches would breach the
    /// `cyclomatic_complexity` budget, and a table also fixes the display order.
    static func changes(_ patch: WritableMetadata, of song: TrackRecord?) -> [TagChangeRow] {
        var rows = [
            row(ProposalPreviewStrings.fieldTitle, song?.title, patch.title),
            row(ProposalPreviewStrings.fieldArtist, song?.artistName, patch.artist),
            row(ProposalPreviewStrings.fieldAlbum, song?.albumTitle, patch.album),
            row(ProposalPreviewStrings.fieldAlbumArtist, song?.albumArtist, patch.albumArtist),
            row(ProposalPreviewStrings.fieldGenre, song?.genre, patch.genre),
            row(ProposalPreviewStrings.fieldComposer, song?.composer, patch.composer),
            row(ProposalPreviewStrings.fieldYear, song?.year, patch.year),
            row(ProposalPreviewStrings.fieldTrackNumber, song?.trackNumber, patch.trackNumber),
            row(ProposalPreviewStrings.fieldDiscNumber, song?.discNumber, patch.discNumber),
        ].compactMap(\.self)
        if let artwork = patch.artwork {
            rows.append(TagChangeRow(
                label: artwork.isEmpty
                    ? ProposalPreviewStrings.fieldArtworkRemoved
                    : ProposalPreviewStrings.fieldArtworkReplaced,
                old: nil,
                value: nil
            ))
        }
        return rows
    }

    /// `nil` where the patch leaves the field alone.
    private static func row(
        _ label: LocalizedStringResource,
        _ old: (some CustomStringConvertible)?,
        _ new: (some CustomStringConvertible)?
    ) -> TagChangeRow? {
        new.map { TagChangeRow(label: label, old: old.map { "\($0)" }, value: "\($0)") }
    }
}

private struct TagChangeLine: View {
    /// `nil` when nothing would change.
    let change: TagChangeRow?
    let namesField: Bool

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            if namesField || change?.value == nil {
                Text(change?.label ?? ProposalPreviewStrings.fieldsUnchanged)
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
            }
            if let old = change?.old, !old.isEmpty {
                Text(verbatim: old)
                    .strikethrough()
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                Image(systemName: "arrow.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                    .accessibilityHidden(true)
            }
            if let value = change?.value {
                Text(verbatim: value)
                    .fontWeight(.semibold)
                    .foregroundStyle(tokens.hifi.gold.resolve(scheme))
                    .layoutPriority(1)
            }
        }
        .font(.system(size: 13.5, weight: .medium))
        .lineLimit(1)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
