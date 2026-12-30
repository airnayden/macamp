// SongAboutView — everything about the playing song on one page: who it is by, how the
// listener has listened to it, something to read, and what kind of file it is.
import DesignSystem
import Persistence
import Services
import SwiftUI
import ViewModels

struct SongAboutView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @State private var model = SongAboutModel()

    var body: some View {
        let song = environment.player.currentTrack
        Group {
            if let song {
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        SongAboutHead(song: song, record: model.record)
                        listening
                        replayed(song)
                        SongReading(model: model) { Task { await lookUp() } }
                        if let record = model.record {
                            facts(RightPanelStrings.details, record.detailFacts)
                            facts(TagsPanelStrings.sectionAudio, record.audioFacts)
                            facts(TagsPanelStrings.sectionFile, record.fileFacts)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, PanelMetrics.inset)
                    .padding(.vertical, 12)
                }
                .fadesAtEnds(14)
            } else {
                HiFiNote(title: TagsPanelStrings.emptyTitle, message: InfoPanelStrings.emptyMessage)
                    .padding(.horizontal, PanelMetrics.inset)
                    .padding(.top, 8)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
        .task(id: LoadKey(song: song?.trackID, profile: environment.profileService.activeProfile.id)) {
            await model.load(song, in: environment)
        }
        .task(id: LookUpKey(song: song?.id, isOnline: settings.onlineDataEnabled)) { await lookUp() }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("rightPanel.about")
    }

    private struct LoadKey: Equatable {
        let song: Int64?
        let profile: Int64?
    }

    private struct LookUpKey: Equatable {
        let song: UUID?
        let isOnline: Bool
    }

    private func lookUp() async {
        await model.lookUp(environment.player.currentTrack, in: environment, online: settings.onlineDataEnabled)
    }

    // MARK: Parts

    @ViewBuilder
    private var listening: some View {
        if let plays = model.plays {
            VStack(alignment: .leading, spacing: 6) {
                PanelHeading(RightPanelStrings.yourListening)
                line(StatsPanelStrings.playCount(plays))
                if let through = model.listenedThrough, through > 0 {
                    line(StatsPanelStrings.listenedCount(through))
                }
                if let history = model.history {
                    if history.skips > 0 { line(StatsPanelStrings.skipCount(count: history.skips)) }
                    FactRows(facts: history.facts)
                }
            }
        }
    }

    private func line(_ words: LocalizedStringResource) -> some View {
        Text(words)
            .font(.system(size: 13))
            .foregroundStyle(tokens.hifi.label.resolve(scheme))
    }

    /// Only once a song was heard often enough for its curve to mean something.
    @ViewBuilder
    private func replayed(_ song: TrackRef) -> some View {
        if let curve = model.replayed {
            VStack(alignment: .leading, spacing: 8) {
                PanelHeading(RightPanelStrings.replayed)
                ReplayHeatCurve(intensities: curve, isRevealed: true)
                    .hiFiInk()
                    .frame(height: 34)
                    .padding(.horizontal, 8)
                    .padding(.top, 8)
                    .onGlass()
                if let duration = song.duration {
                    HStack {
                        Text(verbatim: SongWaveGeometry.clock(0))
                        Spacer()
                        Text(verbatim: SongWaveGeometry.clock(duration))
                    }
                    .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                }
            }
        }
    }

    @ViewBuilder
    private func facts(_ title: LocalizedStringResource, _ facts: [SongFact]) -> some View {
        if !facts.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                PanelHeading(title)
                FactRows(facts: facts)
            }
        }
    }
}

/// The song's cover, its name, and links to its artist and album.
private struct SongAboutHead: View {
    let song: TrackRef
    let record: TrackRecord?

    @Environment(AppEnvironment.self) private var environment
    @Environment(NavigationModel.self) private var nav
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @State private var cover: CGImage?

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ArtworkView(image: cover, cornerRadius: 6, shadow: tokens.elevation.low)
                .frame(width: 84, height: 84)
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: song.shownTitle)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(tokens.hifi.text.resolve(scheme))
                    .lineLimit(3)
                    .textSelection(.enabled)
                if let artist = song.artist, !artist.isEmpty {
                    ArtistLink(name: artist, artistId: record?.artistId)
                        .font(.system(size: 13.5, weight: .medium))
                        .hiFiInk()
                }
                if let title = record?.albumTitle, !title.isEmpty {
                    AlbumLink(title: title, albumId: record?.albumId)
                        .font(.system(size: 13.5, weight: .medium))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .contentShape(Rectangle())
        .contextMenu {
            CopySongButton(text: SongCopy.line(title: song.shownTitle, artist: song.artist))
        }
        .task(id: environment.player.artwork?.contentHash) {
            cover = await AlbumArtImage.decodeOffMain(environment.player.artwork?.data, maxPixel: 168)
        }
    }
}

/// What was written about the song, its artist and its album.
private struct SongReading: View {
    let model: SongAboutModel
    let onRetry: () -> Void

    @Environment(AppSettings.self) private var settings

    var body: some View {
        if model.isLookingUp, model.reading.isEmpty {
            ProgressView { Text(RightPanelStrings.looksUp).font(.system(size: 13)) }
                .controlSize(.small)
                .frame(maxWidth: .infinity)
        } else if model.reading.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                note(settings.onlineDataEnabled ? InfoPanelStrings.noInfo : PreferencesStrings.onlineDataDisabledHint)
                if settings.onlineDataEnabled {
                    Button(action: onRetry) { Text(InfoPanelStrings.retry) }
                        .buttonStyle(HiFiControlStyle())
                        .pointingHandCursor()
                }
            }
        } else {
            if let text = model.reading.song { ReadingText(InfoPanelStrings.trackHeading, text) }
            if let text = model.reading.artist { ReadingText(InfoPanelStrings.artistHeading, text) }
            if let text = model.reading.album { ReadingText(InfoPanelStrings.albumHeading, text) }
        }
    }

    private func note(_ words: LocalizedStringResource) -> some View {
        SoftText(Text(words))
    }
}

/// A text from the internet under its heading, with the genres it was filed under.
struct ReadingText: View {
    let heading: LocalizedStringResource
    let text: String
    let tags: [String]

    init(_ heading: LocalizedStringResource, _ text: String, tags: [String] = []) {
        self.heading = heading
        self.text = text
        self.tags = tags
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            PanelHeading(heading)
            SoftText(Text(verbatim: text)).textSelection(.enabled)
            if !tags.isEmpty {
                SoftText(Text(verbatim: tags.prefix(10).joined(separator: ", "))).textSelection(.enabled)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct SoftText: View {
    let text: Text

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    init(_ text: Text) {
        self.text = text
    }

    var body: some View {
        text
            .font(.system(size: 13.5))
            .lineSpacing(3)
            .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Names on the left, what they are on the right.
struct FactRows: View {
    let facts: [SongFact]

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(facts) { fact in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(fact.label)
                        .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(width: 104, alignment: .leading)
                    Text(verbatim: fact.value)
                        .foregroundStyle(tokens.hifi.text.resolve(scheme))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .font(.system(size: 13))
    }
}
