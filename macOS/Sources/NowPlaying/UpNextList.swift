// UpNextList — what plays after this song: first the listener's own queue, which can be put
// in another order here, then what the player goes on to by itself.
import DesignSystem
import Persistence
import Services
import SwiftUI
import ViewModels

struct UpNextList: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @State private var upcoming: [TrackRef] = []

    private static let limit = 50

    var body: some View {
        let queued = environment.queue.manualEntries
        Group {
            if queued.isEmpty, upcoming.isEmpty {
                note(environment.player.repeatMode == .one ? NowPlayingStrings.repeatsSong : NowPlayingStrings
                    .nothingNext)
                    .padding(.horizontal, 26)
                    .padding(.top, 8)
            } else {
                list(queued)
            }
        }
        .task(id: Key(environment)) {
            environment.queue.refresh()
            upcoming = environment.queue.upcoming(limit: Self.limit)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("nowPlaying.upNext")
    }

    /// Everything that can change what comes next.
    struct Key: Equatable {
        let song: UUID?
        let shuffle: Bool
        let repeatMode: RepeatMode
        let entries: Int
        let source: PlaybackSource?

        @MainActor
        init(_ environment: AppEnvironment) {
            song = environment.player.currentTrack?.id
            shuffle = environment.player.shuffle
            repeatMode = environment.player.repeatMode
            entries = environment.queue.entries.count
            source = environment.currentSource
        }
    }

    private func list(_ queued: [TrackRef]) -> some View {
        List {
            if !queued.isEmpty {
                queueHeading.plainRow()
                ForEach(Array(queued.enumerated()), id: \.element.id) { index, song in
                    UpNextRow(
                        song: song,
                        isQueued: true,
                        onPlay: { environment.queue.playManual(at: index) },
                        onRemove: { environment.queue.removeManual(at: index) }
                    )
                    .plainRow()
                }
                .onMove { environment.queue.dropManual(from: $0, before: $1) }
            }
            if !upcoming.isEmpty {
                if !queued.isEmpty { heading(NowPlayingStrings.afterThat).plainRow() }
                ForEach(upcoming) { song in
                    UpNextRow(song: song, isQueued: false, onPlay: { environment.queue.play(song) }, onRemove: nil)
                        .plainRow()
                }
            } else if environment.player.repeatMode == .one {
                note(NowPlayingStrings.repeatsSong)
                    .padding(.vertical, 12)
                    .plainRow()
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .environment(\.defaultMinListRowHeight, 1)
        .fadesAtEnds(14)
    }

    private var queueHeading: some View {
        HStack {
            heading(NowPlayingStrings.queued)
            Spacer()
            Button { environment.queue.clearManual() } label: {
                Text(MacAMPStrings.queueClear)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(tokens.hifi.gold.resolve(scheme))
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
            .accessibilityIdentifier("nowPlaying.upNext.clear")
        }
    }

    private func heading(_ words: LocalizedStringResource) -> some View {
        Text(words)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
            .padding(.vertical, 8)
            .accessibilityAddTraits(.isHeader)
    }

    private func note(_ words: LocalizedStringResource) -> some View {
        Text(words)
            .font(.system(size: 14))
            .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
            .fixedSize(horizontal: false, vertical: true)
    }
}

private extension View {
    func plainRow() -> some View {
        listRowInsets(EdgeInsets(top: 0, leading: 18, bottom: 0, trailing: 18))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
    }
}

struct UpNextRow: View {
    let song: TrackRef
    let isQueued: Bool
    /// Only the cover and the names, for the foot of the right panel.
    var isShort = false
    let onPlay: () -> Void
    let onRemove: (() -> Void)?

    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @State private var record: TrackRecord?
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 12) {
            if let record {
                SongCover(track: record, isCurrent: false, isPlaying: false, isRowHovered: isHovered, onPlay: onPlay)
            } else {
                Color.clear.frame(width: SongColumns.coverSize, height: SongColumns.coverSize)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(tokens.hifi.text.resolve(scheme))
                if let artist = song.artist, !artist.isEmpty {
                    Text(verbatim: artist)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                }
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            if !isShort { KaraokeMark(filePath: song.filePath, isRowHovered: isHovered) }
            if let duration = song.duration, !isShort {
                Text(verbatim: SongWaveGeometry.clock(duration))
                    .font(.system(size: 13, weight: .medium).monospacedDigit())
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
            }
            if let onRemove, !isShort { edit(onRemove) }
        }
        .padding(.horizontal, 8)
        .frame(height: isShort ? 48 : 52)
        .background {
            if isHovered {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(tokens.hifi.veil.resolve(scheme).opacity(0.07))
            }
        }
        .opacity(song.isPlayable ? 1 : 0.55)
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
        .onTapGesture(count: 2, perform: onPlay)
        .contextMenu {
            Button(action: onPlay) { Text(MacAMPStrings.menuPlay) }
            KaraokeRenderMenuButton(filePaths: [song.filePath], enabled: settings.karaokeEnabled)
            if let onRemove { Button(action: onRemove) { Text(MacAMPStrings.queueRemove) } }
        }
        .task(id: song.trackID) { await load() }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(isQueued ? "nowPlaying.queued" : "nowPlaying.upcoming")
    }

    private func edit(_ onRemove: @escaping () -> Void) -> some View {
        HStack(spacing: 2) {
            Button(action: onRemove) {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .bold))
                    .frame(width: 26, height: 30)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
            .help(Text(MacAMPStrings.queueRemove))
            .accessibilityLabel(Text(MacAMPStrings.queueRemove))
            // Says that the row can be dragged; the whole row is the handle.
            Image(systemName: "line.3.horizontal")
                .font(.system(size: 12, weight: .semibold))
                .opacity(isHovered ? 1 : 0.45)
                .accessibilityHidden(true)
        }
        .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
    }

    private var title: String {
        song.title ?? song.url.deletingPathExtension().lastPathComponent
    }

    private func load() async {
        guard let id = song.trackID else { return }
        let found = try? await environment.database.writer.read { try TrackRecord.fetchOne($0, key: id) }
        guard !Task.isCancelled else { return }
        record = found
    }
}
