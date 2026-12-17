// PlaylistImportExportViewModel+FileText — decoding a picked playlist file to text.
//
// Split out of `PlaylistImportExportViewModel.swift` for its SwiftLint file budget.
// Pure and `nonisolated`: called from the detached read in `importPlaylist(from:)`,
// so it is `internal` rather than the `private` it was in the primary file.
import Foundation

extension PlaylistImportExportViewModel {
    /// Reads a playlist file as text, in whichever encoding the player that wrote it
    /// chose: UTF-16 (Windows "Unicode" saves, with or without a byte-order mark),
    /// then UTF-8, then Windows-1252 (legacy `.m3u`/`.pls`), and finally Latin-1.
    /// Windows-1252 is tried before Latin-1 because the two differ in exactly the
    /// range that holds typographic punctuation (`–`, `’`, `…`), and Latin-1 goes
    /// last because it accepts every byte sequence.
    nonisolated static func readContents(of url: URL) throws -> String {
        let data = try Data(contentsOf: url)
        if let encoding = utf16Encoding(of: data), let text = String(data: data, encoding: encoding) {
            return text
        }
        for encoding: String.Encoding in [.utf8, .windowsCP1252, .isoLatin1] {
            if let text = String(data: data, encoding: encoding) {
                return text
            }
        }
        throw PlaylistImportExportError.unreadableFile
    }

    /// The UTF-16 flavour of `data`, or nil if it is not UTF-16. A byte-order mark
    /// settles it. A file without one is still recognisable by its NUL bytes,
    /// which no 8-bit text playlist contains but every ASCII character of UTF-16
    /// carries: a NUL at an even offset means big-endian, an odd offset little-endian.
    nonisolated static func utf16Encoding(of data: Data) -> String.Encoding? {
        let mark = Array(data.prefix(2))
        if mark == [0xFF, 0xFE] || mark == [0xFE, 0xFF] {
            return .utf16
        }
        guard data.count.isMultiple(of: 2), let nul = data.firstIndex(of: 0) else {
            return nil
        }
        return (nul - data.startIndex).isMultiple(of: 2) ? .utf16BigEndian : .utf16LittleEndian
    }
}
