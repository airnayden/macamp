import Foundation
@testable import Metadata
import Testing

/// A song is on its album, on compilations, on bootlegs. MusicBrainz names them in no order.
@Suite("MusicBrainzReleaseTests")
struct MusicBrainzReleaseTests {
    private func release(
        _ title: String,
        _ type: String?,
        _ more: [String] = [],
        status: String = "Official"
    ) -> String {
        let kind = type.map { #""primary-type":"\#($0)","# } ?? ""
        let others = more.map { "\"\($0)\"" }.joined(separator: ",")
        return #"{"title":"\#(title)","status":"\#(status)","release-group":{\#(kind)"secondary-types":[\#(others)]}}"#
    }

    private func recording(_ releases: [String], length: Int, score: Int = 100) -> String {
        #"{"title":"Song","score":\#(score),"length":\#(length),"releases":[\#(releases.joined(separator: ","))]}"#
    }

    private func album(_ recordings: [String], duration: TimeInterval? = nil) throws -> String? {
        let body = #"{"recordings":[\#(recordings.joined(separator: ","))]}"#
        return try MusicBrainzClient.parseFirstMatch(from: Data(body.utf8), duration: duration)?.album
    }

    @Test("the studio album is taken before anything else the song is on")
    func studioAlbum() throws {
        let releases = [
            release("Hits of the Year", "Album", ["Compilation"]),
            release("Leaked", "Album", status: "Bootleg"),
            release("The Song", "Single"),
            release("The Album", "Album"),
        ]
        #expect(try album([recording(releases, length: 200_000)]) == "The Album")
        #expect(try album([recording(Array(releases.prefix(3)), length: 200_000)]) == "The Song")
        #expect(try album([recording(Array(releases.prefix(2)), length: 200_000)]) == "Hits of the Year")
    }

    @Test("a music video is longer than any recording, and still belongs to the album")
    func longerCut() throws {
        let hits = recording([release("Hits of the Year", "Album", ["Compilation"])], length: 219_000)
        let album = recording([release("The Album", "Album")], length: 219_500)
        let other = recording([release("Another Song's Album", "Album")], length: 219_000, score: 60)
        #expect(try self.album([hits, other, album], duration: 251) == "The Album")
    }

    @Test("another version has to be much nearer in length than the studio one")
    func versions() throws {
        let live = recording([release("Live", "Album", ["Live"])], length: 264_000)
        let studio = recording([release("The Album", "Album")], length: 250_000)
        let reissue = recording([release("The Album, Reissued", "Album", ["Compilation"])], length: 251_000)
        #expect(try album([studio, live], duration: 264) == "Live")
        #expect(try album([live, studio], duration: 259) == "The Album")
        #expect(try album([reissue, studio], duration: 252) == "The Album")
    }

    @Test("the album itself is taken rather than its anniversary edition, and the year is the song's own")
    func firstEdition() throws {
        let body = #"""
        {"recordings":[{"title":"Song","first-release-date":"1977-02-04","releases":[
        {"title":"The Album (Deluxe)","date":"2013","release-group":{"primary-type":"Album"}},
        {"title":"The Album","date":"1978","release-group":{"primary-type":"Album"}}]}]}
        """#
        let match = try #require(try MusicBrainzClient.parseFirstMatch(from: Data(body.utf8)))
        #expect(match.album == "The Album")
        #expect(match.year == 1977)
    }

    @Test("a video that is on no release does not hide the album")
    func onNoRelease() throws {
        let video = recording([], length: 251_000)
        let song = recording([release("The Album", "Album")], length: 219_000)
        #expect(try album([video, song], duration: 251) == "The Album")
    }
}
