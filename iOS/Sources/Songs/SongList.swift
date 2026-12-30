// SongList — songs to play, below whatever a screen puts on top of them.
//
// A tap plays the list from that song, or pauses it if it is the one playing. A long press and
// a swipe offer the rest. Only the loaded songs are in memory; the last one asks for more.
import DesignSystem
import Persistence
import Services
import SwiftUI

struct SongList<Header: View>: View {
    let tracks: [TrackRecord]
    let source: PlaybackSource
    var leading = SongRow.Leading.cover
    var onReachEnd: () -> Void = {}
    /// Every song of the list, for one that is still being read. `nil` when `tracks` is all.
    var everySong: (() async -> [TrackRecord])?
    @ViewBuilder let header: Header

    @Environment(AppEnvironment.self) private var environment
    @State private var sheets = SongSheets()

    var body: some View {
        List {
            header.bareRow()
            ForEach(tracks, id: \.id) { track in
                Button { play(track) } label: { SongRow(track: track, leading: leading) }
                    .buttonStyle(.plain)
                    .accessibilityHint(Text(MacAMPStrings.a11yHintPlayTrack))
                    .bareRow()
                    .onAppear { if track.id == tracks.last?.id { onReachEnd() } }
                    .contextMenu { SongMenu(track: track, sheets: sheets) }
                    .songSwipes(track, in: environment)
            }
        }
        .bareList()
        .songSheets(sheets)
    }

    private func play(_ track: TrackRecord) {
        guard let everySong, track.id != environment.player.currentTrack?.trackID else {
            return environment.playOrPause(tracks, at: track, source: source)
        }
        Task { await environment.play(everySong(), from: track, source: source) }
    }
}

extension SongList where Header == EmptyView {
    init(tracks: [TrackRecord], source: PlaybackSource, onReachEnd: @escaping () -> Void = {}) {
        self.init(tracks: tracks, source: source, onReachEnd: onReachEnd) { EmptyView() }
    }
}

// MARK: - What else can be done with a song

/// Which sheet about a song is open.
@MainActor
@Observable
final class SongSheets {
    var adding: SongToAdd?
    var editing: TagEditorRequest?

    struct SongToAdd: Identifiable {
        let track: TrackRecord
        var id: String {
            track.filePath
        }
    }
}

struct SongMenu: View {
    let track: TrackRecord
    let sheets: SongSheets

    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        item(MacAMPStrings.songPlayNext, "text.line.first.and.arrowtriangle.forward") {
            environment.queue.playNextManual(contentsOf: [TrackRef(record: track)])
        }
        item(MacAMPStrings.songAddToQueue, "text.line.last.and.arrowtriangle.forward") {
            environment.queue.enqueueManual(TrackRef(record: track))
        }
        Divider()
        FavouriteItem(trackId: track.id)
        item(MacAMPStrings.playlistAddTo, "text.badge.plus") { sheets.adding = .init(track: track) }
        Divider()
        item(MacAMPStrings.tagsMenuSingle, "pencil") { sheets.editing = TagEditorRequest(records: [track]) }
        item(MacAMPStrings.tagsMenuAutoFill, "wand.and.stars") {
            sheets.editing = TagEditorRequest(records: [track], autoFill: true)
        }
    }

    private func item(
        _ title: LocalizedStringResource,
        _ icon: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label { Text(title) } icon: { Image(systemName: icon) }
        }
    }
}

struct FavouriteItem: View {
    let trackId: Int64?

    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        if let trackId {
            let isFavourite = environment.favourites.contains(trackId)
            Button { environment.favourites.toggle(trackId) } label: {
                Label {
                    Text(isFavourite ? MacAMPStrings.removeFavourite : MacAMPStrings.addFavourite)
                } icon: {
                    Image(systemName: isFavourite ? "heart.slash" : "heart")
                }
            }
        }
    }
}

extension View {
    @MainActor
    func songSwipes(_ track: TrackRecord, in environment: AppEnvironment) -> some View {
        swipeActions(edge: .leading) {
            Button { environment.queue.playNextManual(contentsOf: [TrackRef(record: track)]) } label: {
                Label {
                    Text(MacAMPStrings.songPlayNext)
                } icon: {
                    Image(systemName: "text.line.first.and.arrowtriangle.forward")
                }
            }
            .tint(HiFiColors.standard.choiceTop.dark.color)
        }
    }

    func songSheets(_ sheets: SongSheets) -> some View {
        modifier(SongSheetHost(sheets: sheets))
    }
}

private struct SongSheetHost: ViewModifier {
    @Bindable var sheets: SongSheets

    func body(content: Content) -> some View {
        content
            .sheet(item: $sheets.adding) { AddToPlaylistSheet(track: $0.track) }
            .sheet(item: $sheets.editing) { TagEditorSheet(records: $0.records, autoFillOnOpen: $0.autoFill) }
    }
}
