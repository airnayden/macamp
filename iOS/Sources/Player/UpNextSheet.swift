// UpNextSheet — what plays after this song: first the listener's own queue, which can be put in
// another order here, then what the player goes on to by itself.
import DesignSystem
import Persistence
import Services
import SwiftUI
import ViewModels

struct UpNextSheet: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var upcoming: [TrackRef] = []
    @State private var records: [Int64: TrackRecord] = [:]

    private static let limit = 50

    var body: some View {
        let queued = environment.queue.manualEntries
        VStack(spacing: 0) {
            SheetHead(title: NowPlayingStrings.upNext) {
                if !queued.isEmpty {
                    Button { environment.queue.clearManual() } label: { Text(NowPlayingStrings.clearQueue) }
                        .buttonStyle(HiFiControlStyle(height: HiFiControlMetrics.touchHeight))
                        .padding(.trailing, 8)
                }
            }
            if queued.isEmpty, upcoming.isEmpty {
                NothingHere(
                    icon: "list.bullet",
                    title: NowPlayingStrings.nothingNext,
                    message: environment.player.repeatMode == .one
                        ? NowPlayingStrings.repeatsSong : NowPlayingStrings.queueHint
                )
            } else {
                list(queued)
            }
        }
        .onStage()
        .task(id: Key(environment)) { await load() }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("upNext")
    }

    /// Everything that can change what comes next.
    private struct Key: Equatable {
        let song: UUID?
        let shuffle: Bool
        let repeatMode: RepeatMode
        let entries: Int
        let queued: [UUID]

        @MainActor
        init(_ environment: AppEnvironment) {
            song = environment.player.currentTrack?.id
            shuffle = environment.player.shuffle
            repeatMode = environment.player.repeatMode
            entries = environment.queue.entries.count
            queued = environment.queue.manualEntries.map(\.id)
        }
    }

    private func load() async {
        environment.queue.refresh()
        upcoming = environment.queue.upcoming(limit: Self.limit)
        let wanted = Set((environment.queue.manualEntries + upcoming).compactMap(\.trackID))
        var rest = Array(wanted.subtracting(records.keys))[...]
        let repository = TrackRepository(environment.database)
        while !rest.isEmpty {
            let some = Array(rest.prefix(TrackRepository.tracksPerRead))
            rest = rest.dropFirst(some.count)
            for track in await (try? repository.tracks(ids: some)) ?? [] {
                if let id = track.id { records[id] = track }
            }
        }
    }

    private func list(_ queued: [TrackRef]) -> some View {
        List {
            if !queued.isEmpty {
                heading(NowPlayingStrings.queued)
                ForEach(Array(queued.enumerated()), id: \.element.id) { index, song in
                    row(song, isQueued: true) { environment.queue.playManual(at: index) }
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) { environment.queue.removeManual(at: index) } label: {
                                Label { Text(NowPlayingStrings.removeFromQueue) } icon: {
                                    Image(systemName: "minus.circle")
                                }
                            }
                        }
                }
                .onMove(perform: move)
            }
            if !upcoming.isEmpty {
                if !queued.isEmpty { heading(NowPlayingStrings.afterThat) }
                ForEach(upcoming) { song in
                    row(song, isQueued: false) { environment.queue.play(song) }
                }
            }
        }
        .bareList()
    }

    private func heading(_ words: LocalizedStringResource) -> some View {
        SectionHeading(words)
            .padding(.horizontal, ScreenLayout.edge)
            .padding(.vertical, 8)
            .bareRow()
            .moveDisabled(true)
    }

    private func row(_ song: TrackRef, isQueued: Bool, onPlay: @escaping () -> Void) -> some View {
        Button(action: onPlay) {
            UpNextRow(song: song, record: song.trackID.flatMap { records[$0] }, isQueued: isQueued)
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text(MacAMPStrings.a11yHintPlayTrack))
        .bareRow()
    }

    private func move(from source: IndexSet, to destination: Int) {
        guard let from = source.first else { return }
        // A list counts the gap with the song still in it, the queue without it.
        environment.queue.moveManual(from: from, to: destination > from ? destination - 1 : destination)
    }
}

private struct UpNextRow: View {
    let song: TrackRef
    let record: TrackRecord?
    let isQueued: Bool

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 12) {
            SongPicture(track: record)
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: song.shownTitle)
                    .modifier(SongTitleWords())
                    .foregroundStyle(tokens.hifi.text.resolve(scheme))
                if let artist = song.artist, !artist.isEmpty {
                    Text(verbatim: artist)
                        .words(14)
                        .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                }
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            if let seconds = song.duration {
                Text(verbatim: SongWaveGeometry.clock(seconds))
                    .words(14)
                    .monospacedDigit()
            }
            if isQueued {
                // Says that the row can be dragged; the whole row is the handle.
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 14, weight: .semibold))
                    .accessibilityHidden(true)
            }
        }
        .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
        .padding(.horizontal, ScreenLayout.edge)
        .frame(minHeight: 60)
        .opacity(song.isPlayable ? 1 : 0.55)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
