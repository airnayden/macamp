// PlaylistDetailView — one playlist as a cassette: the tape, how long a drive it is for, and its
// songs on side A and side B.
//
// The songs can be put in another order across the sides, and a swipe takes one off the
// playlist; it stays in the library.
import DesignSystem
import Persistence
import SwiftUI
import ViewModels

struct PlaylistDetailView: View {
    let playlist: PlaylistRecord

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dismiss) private var dismiss
    @State private var model: PlaylistTapeModel?
    @State private var name: String?
    @State private var sheet: PlaylistSheet?
    @State private var songSheets = SongSheets()
    @State private var editMode = EditMode.inactive

    var body: some View {
        Group {
            if let model, model.isLoaded { list(model) } else { Waiting() }
        }
        .onStage()
        .navigationTitle(Text(verbatim: ""))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if model?.entries.isEmpty == false { EditButton() }
                Menu {
                    PlaylistItems(playlist: current, sheet: $sheet) { dismiss() }
                } label: {
                    Image(systemName: "ellipsis")
                }
                .accessibilityLabel(Text(NowPlayingStrings.more))
                .accessibilityIdentifier("playlist.more")
            }
        }
        .environment(\.editMode, $editMode)
        .task(id: LoadKey(playlists: environment.playlists.revision, library: environment.libraryRevision)) {
            await load()
        }
        .sheet(item: $sheet) { PlaylistSheetContent(sheet: $0) }
        .songSheets(songSheets)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("playlist.page")
    }

    // MARK: Songs

    private func list(_ model: PlaylistTapeModel) -> some View {
        List {
            PlaylistHead(
                playlist: current,
                model: model,
                onPlay: { actions.toggle(current) },
                onShuffle: { actions.play(current, shuffled: true) },
                onChoose: { minutes in change { $0.setMinutes(minutes) } }
            )
            .bareRow()
            .moveDisabled(true)
            if model.entries.isEmpty {
                NothingHere(
                    icon: "music.note",
                    title: MacAMPStrings.playlistTracksEmptyTitle,
                    message: MacAMPStrings.playlistTracksEmptyMessage
                )
                .bareRow()
            }
            ForEach(model.lines) { line in
                row(line, model).bareRow()
            }
            .onMove { source, destination in change { $0.moveLines(from: source, to: destination) } }
        }
        .bareList()
    }

    @ViewBuilder
    private func row(_ line: PlaylistTapeModel.Line, _ model: PlaylistTapeModel) -> some View {
        switch line {
        case let .side(side):
            SideHeading(side: side, tape: model.tape).moveDisabled(true)
        case .leftOver:
            LeftOverHeading(count: model.entries.count - model.tape.endIndex).moveDisabled(true)
        case let .song(entry):
            songRow(entry, model)
        }
    }

    private func songRow(_ entry: PlaylistEntry, _ model: PlaylistTapeModel) -> some View {
        Button { play(entry, model) } label: {
            if let song = model.songs[entry.trackId] {
                SongRow(track: song)
            } else {
                Color.clear.frame(height: 60)
            }
        }
        .buttonStyle(.plain)
        .disabled(editMode.isEditing)
        .accessibilityHint(Text(MacAMPStrings.a11yHintPlayTrack))
        .task { await model.loadSongs(around: entry) }
        .contextMenu {
            if let song = model.songs[entry.trackId] {
                SongMenu(track: song, sheets: songSheets)
                Divider()
            }
            removeButton(entry)
        }
        .swipeActions(edge: .trailing) { removeButton(entry) }
        .accessibilityIdentifier("playlist.song")
    }

    private func removeButton(_ entry: PlaylistEntry) -> some View {
        Button(role: .destructive) { change { $0.remove([entry.id]) } } label: {
            Label { Text(MacAMPStrings.playlistRemove) } icon: { Image(systemName: "minus.circle") }
        }
    }

    // MARK: Reading and changing

    private struct LoadKey: Equatable {
        let playlists: Int
        let library: Int
    }

    /// The playlist as it is now: it may have been renamed since this page was opened, and the
    /// loaded record follows a new cassette a moment later.
    private var current: PlaylistRecord {
        var record = playlist
        if let name { record.name = name }
        if let model { record.tapeMinutes = model.minutes }
        return record
    }

    private var actions: PlaylistActions {
        PlaylistActions(environment: environment)
    }

    private func load() async {
        let id = playlist.id
        let found = try? await environment.database.writer.read { try PlaylistRecord.fetchOne($0, key: id) }
        if let record = found ?? nil { name = record.name }
        let model = model ?? PlaylistTapeModel(
            playlist: found.flatMap(\.self) ?? playlist,
            playlists: PlaylistRepository(environment.database),
            tracks: TrackRepository(environment.database),
            onWrite: { [playlists = environment.playlists] in playlists.noteChange() }
        )
        await model.load()
        guard !Task.isCancelled else { return }
        if self.model == nil { self.model = model }
    }

    private func play(_ entry: PlaylistEntry, _ model: PlaylistTapeModel) {
        if actions.isPlaying(playlist.id), entry.trackId == environment.player.currentTrack?.trackID {
            environment.player.togglePlayPause()
        } else {
            actions.play(current, from: model.entries.firstIndex(of: entry))
        }
    }

    /// Changes the tape, and what comes next where it is playing.
    private func change(_ change: (PlaylistTapeModel) -> Void) {
        guard let model else { return }
        let before = model.entries.prefix(model.tape.endIndex).map(\.trackId)
        change(model)
        guard actions.isPlaying(playlist.id) else { return }
        let onTape = Set(model.entries.prefix(model.tape.endIndex).map(\.id))
        Task {
            let songs = await model.songs(at: onTape)
            actions.refit(from: before, to: songs, of: model.playlistId)
        }
    }
}

#Preview {
    NavigationStack {
        PlaylistDetailView(playlist: PlaylistRecord(id: 1, name: "My Mix"))
            .environment(AppEnvironment.preview())
            .environment(AppSettings.preview)
    }
}
