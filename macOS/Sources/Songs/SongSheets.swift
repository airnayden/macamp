// SongSheets — the questions and forms the song menu opens on top of a list, and the
// longer jobs it starts. Every list of songs has one, so the same menu does the same
// thing on every screen.
import DesignSystem
import Persistence
import Services
import SwiftUI
import ViewModels

/// A pending "New Playlist…" with the songs that go into it once it has a name.
struct NewPlaylistRequest: Identifiable {
    let id = UUID()
    /// In the order they were listed.
    let trackIds: [Int64]
}

@MainActor
@Observable
final class SongSheets {
    var tagEdit: TagEditorRequest?
    var replayGainWrite: ReplayGainWriteRequest?
    var integrityReport: IntegrityReportRequest?
    var newPlaylist: NewPlaylistRequest?
    var deletion: Set<Int64>?
    /// Songs handed to the tag editor, whose covers may have changed when it closes.
    fileprivate(set) var edited: [TrackRecord] = []

    func editTags(_ songs: [TrackRecord]) {
        guard let request = TrackRowActions.tagEditRequest(for: songs) else { return }
        edited = request.records
        tagEdit = request
    }

    /// Only reads the audio and writes MacAMP's own notes about it, so it starts at once.
    func analyzeLoudness(_ songs: [TrackRecord], in environment: AppEnvironment) {
        let trackIds = songs.compactMap(\.id)
        guard !trackIds.isEmpty else { return }
        Task {
            await environment.loudness.scan.analyze(trackIds: trackIds)
            environment.toast.show(
                text: String(localized: ReplayGainTagStrings.analyzeToast(trackIds.count)),
                icon: "waveform.badge.magnifyingglass"
            )
        }
    }

    /// Changes files the listener owns, so this only shows what would be written. Nothing
    /// is until the sheet is confirmed; the three dots in the menu say so.
    func askToWriteReplayGain(_ songs: [TrackRecord], in environment: AppEnvironment) {
        let targets = songs.compactMap { song in
            song.id.map { ReplayGainTagTarget(trackId: $0, filePath: song.filePath) }
        }
        guard !targets.isEmpty else { return }
        replayGainWrite = ReplayGainWriteRequest(plan: environment.loudness.tagWriter.plan(for: targets))
    }

    /// The report itself starts the check once it is on screen. Nothing else may: checking
    /// decodes every file from end to end.
    func verifyFiles(_ songs: [TrackRecord]) {
        let targets = IntegrityCheckTarget.targets(from: songs)
        guard !targets.isEmpty else { return }
        integrityReport = IntegrityReportRequest(targets: targets)
    }

    func namePlaylist(for songs: [TrackRecord]) {
        newPlaylist = NewPlaylistRequest(trackIds: songs.compactMap(\.id))
    }
}

extension View {
    /// Everything the song menu opens on top of a list.
    ///
    /// - Parameter onChange: reads the list again after tags were edited or songs deleted.
    func songSheets(_ sheets: SongSheets, onChange: @escaping @MainActor () async -> Void) -> some View {
        modifier(SongSheetsModifier(sheets: sheets, onChange: onChange))
    }
}

private struct SongSheetsModifier: ViewModifier {
    @Bindable var sheets: SongSheets
    let onChange: @MainActor () async -> Void

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens

    func body(content: Content) -> some View {
        content
            .sheet(item: $sheets.tagEdit, onDismiss: tagsEdited) { request in
                TagEditorSheet(records: request.records)
            }
            .sheet(item: $sheets.replayGainWrite) { request in
                ReplayGainWriteSheet(plan: request.plan)
                    .environment(environment)
                    .designTokens(tokens)
            }
            .sheet(item: $sheets.integrityReport) { request in
                IntegrityReportSheet(targets: request.targets)
                    .environment(environment)
                    .designTokens(tokens)
            }
            .sheet(item: $sheets.newPlaylist) { request in
                PlaylistNameSheet(
                    title: MacAMPStrings.playlistsNew,
                    confirmLabel: MacAMPStrings.playlistsCreate
                ) { name in
                    TrackRowActions(environment: environment).createPlaylist(named: name, with: request.trackIds)
                }
                .designTokens(tokens)
            }
            .alert(
                Text(MacAMPStrings.menuDeleteTracksTitle),
                isPresented: Binding(get: { sheets.deletion != nil }, set: { if !$0 { sheets.deletion = nil } })
            ) {
                Button(String(localized: MacAMPStrings.sidebarDeletePlaylist), role: .destructive, action: delete)
            } message: {
                if let ids = sheets.deletion { Text(MacAMPStrings.menuDeleteTracks(ids.count)) }
            }
    }

    private func tagsEdited() {
        environment.songCovers.forget(sheets.edited)
        sheets.edited = []
        Task { await onChange() }
    }

    private func delete() {
        guard let ids = sheets.deletion else { return }
        sheets.deletion = nil
        Task {
            let repository = TrackRepository(environment.database)
            for id in ids {
                _ = try? repository.deleteTrack(id: id)
            }
            await onChange()
            environment.toast.show(text: String(localized: MacAMPStrings.tracksDeletedToast(ids.count)))
        }
    }
}
