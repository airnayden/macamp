// AddToPlaylistSheet — picks an existing (plain) playlist to append a track to,
// or creates a new one on the spot.
//
// Presented from the menu of a song and from the player. Lists the shared
// ``PlaylistViewModel``'s playlists (keyset-paginated — only the loaded window
// lives in memory). Tapping a playlist appends the track through the view model's
// off-actor `addTrack`; the "New Playlist…" row seeds a ``PlaylistNameSheet`` that
// creates the list then adds the track. All data operations go through the view
// model; nothing blocks the main actor.
import DesignSystem
import Persistence
import SwiftUI

/// A modal that adds one track to a chosen (or freshly created) playlist.
struct AddToPlaylistSheet: View {
    let track: TrackRecord

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dismiss) private var dismiss

    @State private var isCreating = false

    var body: some View {
        NavigationStack {
            List {
                Button { isCreating = true } label: { newPlaylistRow }
                    .buttonStyle(.plain)
                    .bareRow()
                ForEach(targets, id: \.playlist.id) { item in
                    Button { add(to: item.playlist) } label: { row(item) }
                        .buttonStyle(.plain)
                        .bareRow()
                        .onAppear { paginate(item) }
                }
            }
            .bareList()
            .onStage()
            .navigationTitle(Text(MacAMPStrings.playlistAddToTitle))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) { dismiss() } label: {
                        Text(MacAMPStrings.playlistsCancel)
                    }
                }
            }
            .task { await loadIfNeeded() }
            .sheet(isPresented: $isCreating) {
                PlaylistNameSheet(
                    title: MacAMPStrings.playlistsNew,
                    confirmLabel: MacAMPStrings.playlistsCreate,
                    onCommit: createAndAdd
                )
            }
        }
    }
}

// MARK: - Rows

private extension AddToPlaylistSheet {
    /// Playlists a track can be added to.
    var targets: [PlaylistWithTrackCount] {
        environment.playlists.playlists
    }

    var newPlaylistRow: some View {
        HStack(spacing: 14) {
            Image(systemName: "plus")
                .font(.system(size: 20, weight: .semibold))
                .frame(width: 72, height: 45)
            Text(MacAMPStrings.playlistAddToNew).words(16, .semibold)
            Spacer(minLength: 0)
        }
        .foregroundStyle(tokens.hifi.gold.resolve(scheme))
        .modifier(RowRoom())
    }

    func row(_ item: PlaylistWithTrackCount) -> some View {
        HStack(spacing: 14) {
            CassetteView(
                face: CassetteFace(
                    title: item.playlist.name,
                    detail: "",
                    label: .label(forPlaylist: item.playlist.id),
                    hasTwoSides: item.playlist.tapeMinutes != nil
                ),
                side: .front,
                played: 0,
                tapeID: DeckModel.tapeID(ofPlaylist: item.playlist.id ?? 0),
                isTurning: false
            )
            .frame(width: 72, height: 45)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: item.playlist.name)
                    .words(16, .semibold)
                    .foregroundStyle(tokens.hifi.text.resolve(scheme))
                Text(verbatim: SongCountStrings.songs(item.trackCount))
                    .words(14)
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
            }
            .lineLimit(1)
            Spacer(minLength: 0)
        }
        .modifier(RowRoom())
        .accessibilityElement(children: .combine)
    }
}

private struct RowRoom: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, ScreenLayout.edge)
            .padding(.vertical, 9)
            .contentShape(Rectangle())
    }
}

// MARK: - Data

private extension AddToPlaylistSheet {
    func loadIfNeeded() async {
        guard environment.playlists.playlists.isEmpty else { return }
        try? await environment.playlists.loadInitialPlaylists()
    }

    func paginate(_ item: PlaylistWithTrackCount) {
        guard item.playlist.id == targets.last?.playlist.id else { return }
        Task { try? await environment.playlists.loadMorePlaylists() }
    }

    func add(to playlist: PlaylistRecord) {
        guard let trackId = track.id, let playlistId = playlist.id else { dismiss(); return }
        Task {
            try? await environment.playlists.addTrack(trackId, toPlaylist: playlistId)
            dismiss()
        }
    }

    func createAndAdd(named name: String) {
        guard let trackId = track.id else { dismiss(); return }
        Task {
            let playlist = try? await environment.playlists.createPlaylist(named: name)
            if let playlistId = playlist?.id {
                try? await environment.playlists.addTrack(trackId, toPlaylist: playlistId)
            }
            dismiss()
        }
    }
}

#Preview {
    let sampleTitle = "Song"
    return AddToPlaylistSheet(track: TrackRecord(filePath: "/music/song.flac", title: sampleTitle))
        .environment(AppEnvironment.preview())
        .designTokens(.standard)
}
