// LibraryBrowserMenus — what a song can be asked to do, and the sheets that follow.
//
// The context menu, the playlist choices the selection bar shares with it, and every
// sheet and alert either of them opens. Split from `LibraryBrowserView.swift` to keep
// both inside the SwiftLint file-length budget; members are internal for that reason.
import DesignSystem
import Persistence
import Services
import SwiftUI
import ViewModels

/// A pending "New Playlist…" request carrying the tracks to add once the user
/// names the playlist (wraps a non-`Identifiable` `Set` for `.sheet(item:)`).
struct NewPlaylistRequest: Identifiable {
    let id = UUID()
    let trackIds: Set<Int64>
}

extension LibraryBrowserView {
    @ViewBuilder
    func menuItems(for ids: Set<Int64>) -> some View {
        Button { play(ids) } label: {
            Label { Text(MacAMPStrings.menuPlay) } icon: { Image(systemName: "play.fill") }
        }
        Button { playNext(ids) } label: {
            Label { Text(MacAMPStrings.menuPlayNext) } icon: { Image(systemName: "text.insert") }
        }
        Button { enqueue(ids) } label: {
            Label { Text(MacAMPStrings.menuAddToQueue) } icon: { Image(systemName: "text.append") }
        }
        KaraokeRenderMenuButton(
            filePaths: records(for: ids).map(\.filePath),
            enabled: settings.karaokeEnabled
        )
        Divider()
        addToPlaylistMenu(ids)
        moreLikeThisMenuItem(ids)
        Divider()
        Button { editTags(ids) } label: {
            Label { editTagsLabel(for: ids) } icon: { Image(systemName: "tag") }
        }
        Button { analyzeLoudness(ids) } label: {
            Label {
                Text(ReplayGainTagStrings.analyze)
            } icon: {
                Image(systemName: "waveform.badge.magnifyingglass")
            }
        }
        Button { requestReplayGainWrite(ids) } label: {
            Label { Text(ReplayGainTagStrings.write) } icon: { Image(systemName: "tag.square") }
        }
        Button { verifyFiles(ids) } label: {
            Label { Text(IntegrityStrings.menuVerify) } icon: { Image(systemName: "checkmark.shield") }
        }
        .accessibilityIdentifier("track.action.verifyFiles")
        Divider()
        Button(role: .destructive) { deleteTracksConfirm = ids } label: {
            Label { Text(MacAMPStrings.menuDeleteTracks(ids.count)) } icon: { Image(systemName: "trash") }
        }
    }

    func addToPlaylistMenu(_ ids: Set<Int64>) -> some View {
        Menu {
            playlistChoices(ids)
        } label: {
            Label { Text(MacAMPStrings.menuAddToPlaylist) } icon: { Image(systemName: "music.note.list") }
        }
    }

    @ViewBuilder
    func playlistChoices(_ ids: Set<Int64>) -> some View {
        Button {
            newPlaylistRequest = NewPlaylistRequest(trackIds: ids)
        } label: {
            Label { Text(MacAMPStrings.menuNewPlaylist) } icon: { Image(systemName: "plus") }
        }
        if !environment.playlists.playlists.isEmpty {
            Divider()
        }
        ForEach(environment.playlists.playlists, id: \.playlist.id) { item in
            Button(item.playlist.name) {
                addTracks(ids, toPlaylist: item.playlist)
            }
        }
    }
}

// MARK: - Sheets

extension LibraryBrowserView {
    private func tagsEdited() {
        environment.songCovers.forget(editedTracks)
        editedTracks = []
        Task { await reloadTracks() }
    }

    /// Everything the menu opens on top of the list.
    func withSheets(_ content: some View) -> some View {
        content
            .sheet(item: $tagEditRequest, onDismiss: tagsEdited) { request in
                TagEditorSheet(records: request.records)
            }
            .sheet(item: $replayGainWriteRequest) { request in
                ReplayGainWriteSheet(plan: request.plan)
                    .environment(environment)
                    .designTokens(tokens)
            }
            .sheet(item: $integrityReportRequest) { request in
                IntegrityReportSheet(targets: request.targets)
                    .environment(environment)
                    .designTokens(tokens)
            }
            .sheet(item: $newPlaylistRequest) { request in
                PlaylistNameSheet(
                    title: MacAMPStrings.playlistsNew,
                    confirmLabel: MacAMPStrings.playlistsCreate
                ) { name in
                    createPlaylistAndAdd(named: name, trackIds: request.trackIds)
                }
                .designTokens(tokens)
            }
            .alert(
                Text(MacAMPStrings.menuDeleteTracksTitle),
                isPresented: Binding(
                    get: { deleteTracksConfirm != nil },
                    set: { if !$0 { deleteTracksConfirm = nil } }
                )
            ) {
                Button(String(localized: MacAMPStrings.sidebarDeletePlaylist), role: .destructive) {
                    guard let ids = deleteTracksConfirm else { return }
                    let count = ids.count
                    Task {
                        let repository = TrackRepository(environment.database)
                        for trackId in ids {
                            _ = try? repository.deleteTrack(id: trackId)
                        }
                        await reloadTracks()
                        environment.toast.show(text: String(localized: MacAMPStrings.tracksDeletedToast(count)))
                    }
                    deleteTracksConfirm = nil
                }
            } message: {
                if let ids = deleteTracksConfirm {
                    Text(MacAMPStrings.menuDeleteTracks(ids.count))
                }
            }
    }
}
