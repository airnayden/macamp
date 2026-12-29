import DesignSystem
import Metadata
import Observation
import Persistence
import Services
import SwiftUI
import ViewModels

/// What MacAMP knows about one song: its tags, how it was listened to, and what has been
/// written about it.
@MainActor
@Observable
final class SongAboutModel {
    /// Texts from the internet, each `nil` when nothing was found.
    struct Reading: Equatable {
        var song: String?
        var artist: String?
        var album: String?

        var isEmpty: Bool {
            song == nil && artist == nil && album == nil
        }
    }

    private(set) var record: TrackRecord?
    private(set) var plays: Int?
    private(set) var listenedThrough: Int?
    /// `nil` when no play of this song was written down. Songs played before MacAMP kept
    /// that history still have a count, so nothing here may be shown as a zero.
    private(set) var history: TrackPlayStats?
    private(set) var replayed: [Float]?
    private(set) var reading = Reading()
    private(set) var isLookingUp = false

    /// Reads what the library knows. Quick, so it is there before the panel is looked at.
    func load(_ song: TrackRef?, in environment: AppEnvironment) async {
        guard let id = song?.trackID else {
            (record, plays, listenedThrough, history, replayed) = (nil, nil, nil, nil, nil)
            return
        }
        let profileId = TrackRowActions(environment: environment).activeProfileId
        let tracks = TrackRepository(environment.database)
        let found = await Task.detached {
            (try? tracks.fetchTrack(id: id), try? tracks.resolvedTrack(profileId: profileId, trackId: id))
        }.value
        let stats = try? await PlayEventRepository(environment.database)
            .trackPlayStats(profileId: profileId, trackId: id)
        let heat = ScrubberHeatViewModel(repository: PlaySegmentHeatRepository(environment.database))
        await heat.load(profileId: profileId, trackId: id)
        guard !Task.isCancelled else { return }
        record = found.0 ?? nil
        plays = found.1?.playCount
        listenedThrough = found.1?.listenedCount
        history = stats ?? nil
        replayed = heat.heat
    }

    /// Looks for something to read. Answers that are known come back at once.
    func lookUp(_ song: TrackRef?, in environment: AppEnvironment, online: Bool) async {
        guard let song, online else {
            reading = Reading()
            isLookingUp = false
            return
        }
        isLookingUp = true
        let title = song.title ?? ""
        let artist = song.artist ?? ""
        let album = await albumTitle(of: song, in: environment) ?? ""
        let service = environment.infoService
        async let aboutSong = title.isEmpty ? nil : service.trackInfo(title: title, artist: artist, mbid: nil)
        async let aboutArtist = artist.isEmpty ? nil : service.artistInfo(name: artist, mbid: nil)
        async let aboutAlbum = album.isEmpty ? nil : service.albumInfo(title: album, artist: artist, mbid: nil)
        let found = await Reading(
            song: Self.text(aboutSong?.description),
            artist: Self.text(aboutArtist?.biography),
            album: Self.text(aboutAlbum?.description)
        )
        guard !Task.isCancelled else { return }
        reading = found
        isLookingUp = false
    }

    private func albumTitle(of song: TrackRef, in environment: AppEnvironment) async -> String? {
        guard let id = song.trackID else { return nil }
        return try? await environment.database.writer.read { try TrackRecord.fetchOne($0, key: id)?.albumTitle }
    }

    /// `nil` for a text with nothing in it.
    static func text(_ value: String?) -> String? {
        let words = value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return words.isEmpty ? nil : words
    }
}

/// One line of facts: `Bitrate   320 kbps`.
struct SongFact: Identifiable {
    let label: LocalizedStringResource
    let value: String

    var id: String {
        label.key
    }

    /// `nil` when there is nothing to say.
    init?(_ label: LocalizedStringResource, _ value: String?) {
        guard let value, !value.isEmpty else { return nil }
        self.label = label
        self.value = value
    }
}

extension TrackRecord {
    var detailFacts: [SongFact] {
        [
            SongFact(TagsPanelStrings.fieldAlbumArtist, albumArtist),
            SongFact(TagsPanelStrings.fieldGenre, genre),
            SongFact(TagsPanelStrings.fieldYear, year.map(String.init)),
            SongFact(TagsPanelStrings.fieldTrackNumber, trackNumber.map(String.init)),
            SongFact(TagsPanelStrings.fieldDiscNumber, discNumber.map(String.init)),
        ].compactMap(\.self)
    }

    var audioFacts: [SongFact] {
        let bits = bitrate.flatMap { $0 > 0 ? "\($0 / 1000) kbps" : nil }
        let samples = sampleRate.flatMap { $0 > 0 ? String(format: "%.1f kHz", Double($0) / 1000) : nil }
        return [
            SongFact(TagsPanelStrings.fieldDuration, duration.map(SongWaveGeometry.clock)),
            SongFact(TagsPanelStrings.fieldBitrate, bits),
            SongFact(TagsPanelStrings.fieldSampleRate, samples),
            SongFact(TagsPanelStrings.fieldBitDepth, bitDepth.flatMap { $0 > 0 ? "\($0)-bit" : nil }),
            SongFact(TagsPanelStrings.fieldChannels, channelCount.map(String.init)),
        ].compactMap(\.self)
    }

    var fileFacts: [SongFact] {
        [
            SongFact(TagsPanelStrings.fieldFilePath, filePath),
            SongFact(
                TagsPanelStrings.fieldFileSize,
                fileSize.map { ByteCountFormatter.string(fromByteCount: $0, countStyle: .file) }
            ),
        ].compactMap(\.self)
    }
}

extension TrackPlayStats {
    var facts: [SongFact] {
        let last = Date(timeIntervalSince1970: lastPlayedAt).formatted(.relative(presentation: .named))
        let first = Date(timeIntervalSince1970: firstPlayedAt).formatted(date: .abbreviated, time: .omitted)
        return [
            SongFact(StatsPanelStrings.lastPlayed, last),
            SongFact(StatsPanelStrings.firstPlayed, first),
            SongFact(StatsPanelStrings.timeListened, Self.listened(secondsListened)),
        ].compactMap(\.self)
    }

    /// `2 hr, 5 min`, or seconds under a minute.
    private static func listened(_ seconds: Double) -> String {
        let time = Duration.seconds(max(0, seconds))
        guard seconds >= 60 else {
            return time.formatted(.units(allowed: [.seconds], width: .abbreviated, zeroValueUnits: .show(length: 1)))
        }
        return time.formatted(.units(allowed: [.hours, .minutes], width: .abbreviated, maximumUnitCount: 2))
    }
}
