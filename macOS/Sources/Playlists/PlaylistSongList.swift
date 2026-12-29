// PlaylistSongList — the songs of a playlist on their sides, on a sheet of dark glass.
//
// The whole playlist is one list, headings and all, so a song is moved from one side to the
// other the way it is moved anywhere else, and the sides fill up again by themselves.
import DesignSystem
import Persistence
import Services
import SwiftUI
import ViewModels

struct PlaylistSongList: View {
    let model: PlaylistTapeModel
    @Binding var selection: Set<Int64>
    let onPlay: (Set<Int64>) -> Void
    let onMove: (IndexSet, Int) -> Void
    let onRemove: (Set<Int64>) -> Void
    let onChange: @MainActor () async -> Void

    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings
    @State private var marks = SongMarks()
    @State private var sheets = SongSheets()

    var body: some View {
        VStack(spacing: 0) {
            List(selection: $selection) {
                ForEach(model.lines) { line in
                    row(line)
                        .listRowInsets(EdgeInsets())
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                }
                .onMove(perform: model.filter.isOn ? nil : onMove)
            }
            .listStyle(.plain)
            .environment(\.defaultMinListRowHeight, PlaylistSongRow.height)
            .scrollContentBackground(.hidden)
            .background { BareListStyle() }
            .fadesAtEnds(8)
            .contextMenu(forSelectionType: Int64.self, menu: menu, primaryAction: onPlay)
            .onDeleteCommand { if !selection.isEmpty { onRemove(selection) } }
            .accessibilityIdentifier("playlist.songs")
            if selection.count > 1 { selectionBar }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        // No taller than its songs: under a short playlist the artwork goes on.
        .frame(maxHeight: selection.count > 1 ? .infinity : height)
        .hiFiCard()
        .frame(maxHeight: .infinity, alignment: .top)
        .padding(.bottom, 20)
        .songSheets(sheets, onChange: onChange)
        .task(id: TrackRowActions(environment: environment).activeProfileId) { await marks.load(environment) }
        .onFavouriteChange(in: environment) { change in
            marks.apply(change.trackIds, isFavourite: change.isFavourite)
        }
    }

    private var height: CGFloat {
        model.lines.reduce(16) { $0 + Self.height(of: $1) }
    }

    private static func height(of line: PlaylistTapeModel.Line) -> CGFloat {
        switch line {
        case .side(.front): SideHeading.height
        case .side(.back), .leftOver: SideHeading.height + SideHeading.gap
        case .song: PlaylistSongRow.height
        }
    }

    // MARK: Lines

    @ViewBuilder
    private func row(_ line: PlaylistTapeModel.Line) -> some View {
        switch line {
        case let .side(side):
            SideHeading(side: side, tape: model.tape, room: model.sideLength)
                .padding(.top, side == .back ? SideHeading.gap : 0)
                .moveDisabled(true)
                .selectionDisabled()
        case .leftOver:
            LeftOverHeading(
                count: model.entries.count - model.tape.endIndex,
                seconds: model.tape.leftOver
            )
            .padding(.top, SideHeading.gap)
            .moveDisabled(true)
            .selectionDisabled()
        case let .song(entry):
            songRow(entry)
                .tag(entry.id)
        }
    }

    private func songRow(_ entry: PlaylistEntry) -> some View {
        let song = model.songs[entry.trackId]
        let isCurrent = entry.trackId == environment.player.currentTrack?.trackID
        return PlaylistSongRow(
            song: song,
            state: SongRowState(
                isCurrent: isCurrent,
                isPlaying: isCurrent && environment.player.isPlaying,
                isSelected: selection.contains(entry.id),
                isFavourite: song.map(marks.isFavourite) ?? false,
                karaoke: song.flatMap {
                    environment.karaokeRowState(filePath: $0.filePath, enabled: settings.karaokeEnabled)
                }
            ),
            canMove: !model.filter.isOn,
            actions: SongRowActions(
                play: { isCurrent ? environment.player.togglePlayPause() : onPlay([entry.id]) },
                toggleSelection: {},
                toggleFavourite: { song.map { marks.toggleFavourite($0, in: environment) } },
                makeKaraoke: song.flatMap {
                    environment.karaokeRenderAction(filePath: $0.filePath, enabled: settings.karaokeEnabled)
                },
                dequeueKaraoke: song.flatMap {
                    environment.karaokeDequeueAction(filePath: $0.filePath, enabled: settings.karaokeEnabled)
                }
            ),
            onRemove: { onRemove([entry.id]) }
        )
        .itemProvider { song.flatMap(SongDrag.provider) }
        .task(id: entry.id) { await model.loadSongs(around: entry) }
        .accessibilityIdentifier("playlist.song.\(entry.trackId)")
    }

    // MARK: Picked songs

    @ViewBuilder
    private func menu(_ ids: Set<Int64>) -> some View {
        if !ids.isEmpty {
            SongMenu(songs: model.loadedSongs(at: ids), sheets: sheets, onPlay: { onPlay(ids) }, extra: {
                Divider()
                Button(role: .destructive) { onRemove(ids) } label: {
                    Label { Text(MacAMPStrings.playlistRemove) } icon: { Image(systemName: "minus.circle") }
                }
            })
        }
    }

    private var selectionBar: some View {
        let picked = model.loadedSongs(at: selection)
        let paths = picked.map(\.filePath)
            .filter { environment.canRequestKaraokeRender(filePath: $0, enabled: settings.karaokeEnabled) }
        return SongSelectionBar(
            count: selection.count,
            onPlayNext: { TrackRowActions(environment: environment).playNext(picked.map { TrackRef(record: $0) }) },
            onEditTags: { sheets.editTags(picked) },
            onMakeKaraoke: paths.isEmpty ? nil : { paths.forEach(environment.requestKaraokeRender) },
            onClear: { selection.removeAll() },
            playlistItems: { SongPlaylistChoices(songs: picked, sheets: sheets) }
        )
    }
}

// MARK: - Headings

private struct SideHeading: View {
    let side: Tape.Side
    let tape: Tape
    /// Seconds that fit on a side, `nil` where the tape is as long as the playlist.
    let room: Double?

    static let height: CGFloat = 46
    static let gap: CGFloat = 14

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 14) {
            Text(side == .front ? NowPlayingStrings.sideA : NowPlayingStrings.sideB)
                .font(HiFiFont.display(15.5, bold: true))
                .fixedSize()
            SegmentBar(fraction: fraction, height: 8)
                .accessibilityHidden(true)
            time
                .font(HiFiFont.display(13.5))
                .fixedSize()
        }
        .foregroundStyle(tokens.hifi.gold.resolve(scheme))
        .padding(.horizontal, 10)
        .frame(height: Self.height)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("playlist.side.\(side.rawValue)")
    }

    private var used: Double {
        tape.length(of: side)
    }

    /// Without a set length the fuller side is the measure of the other.
    private var fraction: Double {
        let whole = room ?? max(tape.length(of: .front), tape.length(of: .back))
        return whole > 0 ? used / whole : 0
    }

    private var time: Text {
        let used = SongWaveGeometry.clock(used)
        guard let room else { return Text(verbatim: used) }
        return Text(PlaylistPageStrings.used(used, free: SongWaveGeometry.clock(max(0, room - self.used))))
    }
}

private struct LeftOverHeading: View {
    let count: Int
    let seconds: Double

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 14) {
            Text(PlaylistPageStrings.leftOver)
                .font(HiFiFont.display(15.5, bold: true))
                .fixedSize()
            Rectangle()
                .fill(tokens.hifi.veil.resolve(scheme).opacity(0.16))
                .frame(height: 1)
            Text(verbatim: SongListStrings.summary(count: count, seconds: seconds))
                .font(HiFiFont.display(13.5))
                .lineLimit(1)
        }
        .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
        .padding(.horizontal, 10)
        .frame(height: SideHeading.height)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("playlist.leftOver")
    }
}
