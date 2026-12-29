// LyricsLookup — asking for the playing song's lyrics, and saying what came of it.
//
// Shared by the right panel, the full player and the karaoke stage, so one song is looked
// up once however many of them are open.
import DesignSystem
import Lyrics
import Services
import SwiftUI
import ViewModels

extension AppEnvironment {
    /// Looks up the lyrics of the song that is playing.
    ///
    /// The request names no album because ``TrackRef`` carries none. An exact lookup at
    /// the online service can miss without it, which its search by length then covers.
    ///
    /// - Parameter explicit: the listener pressed a button for it, so it is asked for
    ///   again even if the answer is already known.
    func lookUpLyrics(online: Bool, explicit: Bool = false) {
        guard let track = player.currentTrack else { return lyrics.clear() }
        let request = LyricsRequest(
            trackURL: track.url,
            title: track.title,
            artist: track.artist,
            album: nil,
            duration: track.duration
        )
        let options: LyricsOptions = online ? .online : .offline
        if explicit {
            lyrics.resolve(request: request, options: options, explicit: true)
        } else {
            lyrics.follow(request: request, options: options)
        }
    }
}

extension LyricsViewModel {
    /// What to tell the listener about the last lookup, `nil` when there is nothing to say.
    var lookupMessage: LocalizedStringResource? {
        switch fetchOutcome {
        case .noMatch: MacAMPStrings.lyricsFetchNoMatch
        case .failed: fetchFailure?.message ?? MacAMPStrings.lyricsFetchFailed
        case .idle, .loading, .found: nil
        }
    }
}

private extension LyricsFetchFailure {
    var message: LocalizedStringResource {
        switch self {
        case let .serviceStatus(status):
            MacAMPStrings.lyricsFetchHTTPFailure(
                status,
                reason: HTTPURLResponse.localizedString(forStatusCode: status)
            )
        case .invalidRequest: MacAMPStrings.lyricsFetchInvalidRequest
        case .invalidResponse: MacAMPStrings.lyricsFetchInvalidResponse
        case let .network(code, message): MacAMPStrings.lyricsFetchNetworkFailure(code, reason: message)
        case let .other(message): MacAMPStrings.lyricsFetchFailureDetail(message)
        }
    }
}
