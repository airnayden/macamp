import Foundation

// MARK: - ParsedPlaylistEntry

/// A raw path extracted from a playlist, tagged with its 1-based source line.
struct ParsedPlaylistEntry: Equatable {
    let lineNumber: Int
    let rawPath: String
}

// MARK: - PlaylistParser

enum PlaylistParser {
    static func parse(contents: String, format: PlaylistFormat) throws -> [ParsedPlaylistEntry] {
        switch format {
        case .m3u, .m3u8:
            parseM3U(contents)
        case .pls:
            parsePLS(contents)
        case .json:
            try parseJSON(contents)
        }
    }

    static func parseM3U(_ contents: String) -> [ParsedPlaylistEntry] {
        var entries: [ParsedPlaylistEntry] = []
        for (index, line) in numberedLines(contents).enumerated() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.hasPrefix("#") {
                continue
            }
            entries.append(ParsedPlaylistEntry(lineNumber: index + 1, rawPath: trimmed))
        }
        return entries
    }

    static func parsePLS(_ contents: String) -> [ParsedPlaylistEntry] {
        var entries: [ParsedPlaylistEntry] = []
        for (index, line) in numberedLines(contents).enumerated() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard let path = fileValue(from: trimmed) else {
                continue
            }
            entries.append(ParsedPlaylistEntry(lineNumber: index + 1, rawPath: path))
        }
        return entries
    }

    /// Returns the value of a PLS `FileN=...` line (key matched case-insensitively),
    /// or `nil` for any other line (`Title`/`Length`/headers/blank).
    static func fileValue(from line: String) -> String? {
        guard let separator = line.firstIndex(of: "=") else {
            return nil
        }
        let key = line[line.startIndex ..< separator].lowercased()
        guard key.hasPrefix("file") else {
            return nil
        }
        let value = line[line.index(after: separator)...].trimmingCharacters(in: .whitespaces)
        return value.isEmpty ? nil : value
    }

    static func parseJSON(_ contents: String) throws -> [ParsedPlaylistEntry] {
        let document: JSPFDocument
        do {
            document = try JSONDecoder().decode(JSPFDocument.self, from: Data(contents.utf8))
        } catch {
            throw PlaylistIOError.malformedPlaylist
        }
        var entries: [ParsedPlaylistEntry] = []
        for (index, track) in (document.playlist.track ?? []).enumerated() {
            guard let location = track.location?.first(where: { !$0.isEmpty }) else {
                continue
            }
            entries.append(ParsedPlaylistEntry(lineNumber: index + 1, rawPath: locationPath(location)))
        }
        return entries
    }

    /// The filesystem path a `file:` URI names: percent-decoded, a `localhost` host
    /// dropped, the run of leading slashes collapsed to one. Anything else (a plain
    /// path, or a stream URL that simply will not resolve) comes back unchanged.
    ///
    /// Decoded by hand rather than through `URL`, for two reasons. `URL` rewrites a
    /// path's Unicode normalization, and the library matches on exact bytes. And
    /// players write sloppy URIs (unescaped spaces, `#` and `%` in names, `file:/x`),
    /// which `URL(string:)` either rejects or splits into a query and fragment.
    static func locationPath(_ location: String) -> String {
        guard let scheme = location.range(of: "file:", options: [.anchored, .caseInsensitive]) else {
            return location
        }
        var remainder = location[scheme.upperBound...]
        if let host = remainder.range(of: "//localhost/", options: [.anchored, .caseInsensitive]) {
            remainder = remainder[remainder.index(before: host.upperBound)...]
        }
        let decoded = remainder.removingPercentEncoding ?? String(remainder)
        guard let firstNonSlash = decoded.firstIndex(where: { $0 != "/" }) else {
            return "/"
        }
        return decoded.hasPrefix("/") ? "/" + decoded[firstNonSlash...] : decoded
    }

    /// Splits into lines, so line numbers track the source file exactly: a Windows
    /// `\r\n` is one line, and a classic-Mac `\r` (what Music.app's M3U export
    /// writes) is a line break rather than part of one long line.
    private static func numberedLines(_ contents: String) -> [String] {
        let text = contents.hasPrefix("\u{FEFF}") ? String(contents.dropFirst()) : contents
        return text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .components(separatedBy: "\n")
    }
}

// MARK: - PlaylistRenderRow

struct PlaylistRenderRow: Equatable {
    let path: String
    let title: String
    let durationSeconds: Double?
}

// MARK: - PlaylistRenderer

enum PlaylistRenderer {
    static func renderM3U(_ rows: [PlaylistRenderRow]) -> String {
        var lines = ["#EXTM3U"]
        for row in rows {
            lines.append("#EXTINF:\(seconds(row.durationSeconds)),\(row.title)")
            lines.append(row.path)
        }
        return lines.joined(separator: "\n") + "\n"
    }

    static func renderPLS(_ rows: [PlaylistRenderRow]) -> String {
        var lines = ["[playlist]"]
        for (index, row) in rows.enumerated() {
            let number = index + 1
            lines.append("File\(number)=\(row.path)")
            lines.append("Title\(number)=\(row.title)")
            lines.append("Length\(number)=\(seconds(row.durationSeconds))")
        }
        lines.append("NumberOfEntries=\(rows.count)")
        lines.append("Version=2")
        return lines.joined(separator: "\n") + "\n"
    }

    private static let macampJSPFVersion = 1

    static func renderJSPF(_ rows: [PlaylistRenderRow]) throws -> String {
        let tracks = rows.map { row in
            JSPFTrack(
                location: [locationURI(row.path)],
                title: row.title,
                duration: milliseconds(row.durationSeconds)
            )
        }
        let document = JSPFDocument(
            playlist: JSPFPlaylist(
                title: nil,
                track: tracks,
                extension: JSPFExtension(macampVersion: macampJSPFVersion)
            )
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let data = try encoder.encode(document)
        guard let json = String(bytes: data, encoding: .utf8) else {
            throw PlaylistIOError.malformedPlaylist
        }
        return json.hasSuffix("\n") ? json : json + "\n"
    }

    static func locationURI(_ path: String) -> String {
        guard path.hasPrefix("/") else {
            return path
        }
        return URL(fileURLWithPath: path).absoluteString
    }

    private static func milliseconds(_ duration: Double?) -> Int? {
        guard let duration else {
            return nil
        }
        return Int((duration * 1000).rounded())
    }

    private static func seconds(_ duration: Double?) -> Int {
        guard let duration else {
            return -1
        }
        return Int(duration.rounded())
    }
}

// MARK: - JSPF model

private struct JSPFDocument: Codable {
    var playlist: JSPFPlaylist
}

private struct JSPFPlaylist: Codable {
    var title: String?
    var track: [JSPFTrack]?
    var `extension`: JSPFExtension?
}

private struct JSPFTrack: Codable {
    var location: [String]?
    var title: String?
    var duration: Int?
}

private struct JSPFExtension: Codable {
    var macampVersion: Int?

    enum CodingKeys: String, CodingKey {
        case macampVersion = "macamp:version"
    }
}

// MARK: - Path & title resolution

extension PlaylistFileIO {
    /// Every absolute path the library might hold a raw playlist entry under, most
    /// literal first: `file:` URIs decode to their path, absolute paths pass
    /// through, relative paths resolve against `basePath`. The first candidate keeps
    /// the entry's own Unicode normalization and is what an unresolved entry reports.
    ///
    /// `track.filePath` is matched byte for byte, but the scanner stores each path in
    /// whatever Unicode normalization the volume holds it in (APFS keeps the creating
    /// app's, usually NFC; HFS+ forces NFD), and a playlist from another player or
    /// machine may use the other. So the NFC and NFD forms follow the literal one.
    /// Then, only for an entry containing `\`, the same with `\` read as a separator:
    /// foobar2000 and Winamp write relative Windows paths, but `\` is a legal
    /// character in a macOS filename, so the literal reading is always tried first.
    static func candidatePaths(_ rawPath: String, basePath: String) -> [String] {
        let location = PlaylistParser.locationPath(rawPath.trimmingCharacters(in: .whitespacesAndNewlines))
        var spellings = [standardizedPath(location, basePath: basePath)]
        if location.contains("\\") {
            let forwardSlashed = location.replacingOccurrences(of: "\\", with: "/")
            spellings.append(standardizedPath(forwardSlashed, basePath: basePath))
        }
        // Deduplicated on bytes: Swift's `==` treats NFC and NFD as equal.
        var seen = Set<[UInt8]>()
        var candidates: [String] = []
        for spelling in spellings {
            let forms = [
                spelling,
                spelling.precomposedStringWithCanonicalMapping,
                spelling.decomposedStringWithCanonicalMapping,
            ]
            for form in forms where seen.insert(Array(form.utf8)).inserted {
                candidates.append(form)
            }
        }
        return candidates
    }

    /// `realpath(3)` of `path`, or nil when nothing exists there. Symlinks are
    /// resolved and every component comes back as the volume stores it (its case
    /// and Unicode normalization), which is exactly what a scan of a library folder
    /// records: library roots are canonicalized with `realpath` too.
    static func realPath(_ path: String) -> String? {
        guard let resolved = realpath(path, nil) else {
            return nil
        }
        defer { free(resolved) }
        return String(cString: resolved)
    }

    /// Joins a relative `path` onto `basePath` and drops `.`, `..` and empty
    /// components. Purely lexical, and deliberately not `URL`-based:
    /// `URL(fileURLWithPath:)` rewrites the path to NFD, so a library path the
    /// scanner stored as NFC could never match.
    static func standardizedPath(_ path: String, basePath: String) -> String {
        let absolute = path.hasPrefix("/") ? path : basePath + "/" + path
        var components: [Substring] = []
        for component in absolute.split(separator: "/") {
            switch component {
            case ".":
                continue
            case "..":
                _ = components.popLast()
            default:
                components.append(component)
            }
        }
        return "/" + components.joined(separator: "/")
    }

    static func outputPath(
        for absolutePath: String,
        pathStyle: PlaylistPathStyle,
        basePath: String?
    ) -> String {
        switch pathStyle {
        case .absolute:
            return absolutePath
        case .relative:
            guard let basePath else {
                return absolutePath
            }
            return relativePath(for: absolutePath, basePath: basePath)
        }
    }

    static func relativePath(for absolutePath: String, basePath: String) -> String {
        let base = URL(fileURLWithPath: basePath, isDirectory: true).standardizedFileURL.path
        let prefix = base.hasSuffix("/") ? base : base + "/"
        guard absolutePath.hasPrefix(prefix) else {
            return absolutePath
        }
        return String(absolutePath.dropFirst(prefix.count))
    }

    static func displayTitle(for track: TrackRecord) -> String {
        let title = track.title ?? URL(fileURLWithPath: track.filePath).lastPathComponent
        if let artist = track.artistName, !artist.isEmpty {
            return "\(artist) - \(title)"
        }
        return title
    }
}
