// PlaylistHead — the top of a playlist's page, and the headings between its songs.
import DesignSystem
import Persistence
import SwiftUI
import ViewModels

struct PlaylistHead: View {
    let playlist: PlaylistRecord
    let model: PlaylistTapeModel
    let onPlay: () -> Void
    let onShuffle: () -> Void
    let onChoose: (Int?) -> Void

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 16) {
                cassette
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: playlist.name)
                        .headingWords(24)
                        .foregroundStyle(tokens.hifi.text.resolve(scheme))
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                        .accessibilityAddTraits(.isHeader)
                    Text(verbatim: SongCountStrings.short(count: model.entries.count, seconds: model.playingTime))
                        .words(14.5)
                        .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                    keys.padding(.top, 8)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            if !model.entries.isEmpty { drive }
        }
        .padding(.horizontal, ScreenLayout.edge)
        .padding(.bottom, 8)
    }

    private var cassette: some View {
        CassetteView(
            face: CassetteFace(
                title: playlist.name,
                detail: model.minutes.map { "C\($0)" } ?? "",
                label: .label(forPlaylist: playlist.id),
                hasTwoSides: model.minutes != nil
            ),
            side: .front,
            played: 0,
            tapeID: DeckModel.tapeID(ofPlaylist: model.playlistId),
            isTurning: isLive && environment.player.isPlaying
        )
        .aspectRatio(CassetteFace.size.width / CassetteFace.size.height, contentMode: .fit)
        .frame(width: 176)
        .shadow(color: .black.opacity(scheme == .dark ? 0.5 : 0.25), radius: 8, y: 5)
        .accessibilityHidden(true)
    }

    private var keys: some View {
        let isPlaying = isLive && environment.player.isPlaying
        return HStack(spacing: 8) {
            Button(action: onPlay) {
                Label {
                    Text(isPlaying ? DesignSystemStrings.transportPause : MacAMPStrings.albumPlay)
                } icon: {
                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                }
            }
            .buttonStyle(HiFiControlStyle(tone: .primary, height: HiFiControlMetrics.touchHeight))
            .accessibilityIdentifier("playlist.play")
            Button(action: onShuffle) { Image(systemName: "shuffle") }
                .buttonStyle(HiFiControlStyle(isIconOnly: true, height: HiFiControlMetrics.touchHeight))
                .accessibilityLabel(Text(MacAMPStrings.playlistShuffle))
        }
        // A list would leave out the words.
        .labelStyle(.titleAndIcon)
        .disabled(model.entries.isEmpty)
    }

    private var isLive: Bool {
        PlaylistActions(environment: environment).isPlaying(playlist.id)
    }

    private var drive: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeading(MacAMPStrings.driveQuestion)
            HiFiSegments(
                MacAMPStrings.driveQuestion,
                selection: Binding(get: { model.minutes }, set: onChoose),
                choices: [.init(nil, MacAMPStrings.driveAll, identifier: "playlist.minutes.all")]
                    + PlaylistTapeModel.cassettes.map {
                        .init($0, MacAMPStrings.minutes($0), identifier: "playlist.minutes.\($0)")
                    },
                inset: 6,
                height: 46,
                fillsWidth: true
            )
            .frame(maxWidth: 520)
        }
    }
}

struct SideHeading: View {
    let side: Tape.Side
    let tape: Tape

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 12) {
            Text(side == .front ? NowPlayingStrings.sideA : NowPlayingStrings.sideB)
                .font(tokens.display(15.5, bold: true))
                .foregroundStyle(tokens.hifi.gold.resolve(scheme))
                .fixedSize()
            DeckGauge(share: room > 0 ? used / room : 0)
            Text(MacAMPStrings.timeFree(SongWaveGeometry.clock(max(0, room - used))))
                .font(tokens.display(14))
                .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                .fixedSize()
        }
        .padding(.horizontal, ScreenLayout.edge)
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("playlist.side.\(side.rawValue)")
    }

    private var used: Double {
        tape.length(of: side)
    }

    /// Seconds that fit on it.
    private var room: Double {
        if case let .sides(room) = tape.cassette { room } else { used }
    }
}

/// Above the songs that fit on neither side.
struct LeftOverHeading: View {
    let count: Int

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 12) {
            Text(MacAMPStrings.notOnTape).font(tokens.display(15.5, bold: true)).fixedSize()
            Rectangle()
                .fill(tokens.hifi.veil.resolve(scheme).opacity(0.16))
                .frame(height: 1)
            Text(verbatim: SongCountStrings.songs(count)).font(tokens.display(14)).fixedSize()
        }
        .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
        .padding(.horizontal, ScreenLayout.edge)
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("playlist.leftOver")
    }
}
