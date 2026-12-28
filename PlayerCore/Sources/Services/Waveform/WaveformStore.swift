// WaveformStore — remembered loudness curves, one tiny file per song.
//
// Files in the caches folder rather than a database column: a curve can always be
// measured again, so it must never make a library backup bigger, and losing the whole
// folder costs nothing but a second of reading per song.
//
// The file name is a hash of the song's path, size and modification date, so an edited
// or replaced file is measured afresh without anyone having to clear anything.
import CryptoKit
import Decoding
import Foundation

struct WaveformStore {
    let directory: URL

    /// Bumped whenever the measuring changes, which retires every older file.
    static let version = 1
    /// Past this many files the oldest are dropped, down to ``keptFiles``.
    static let maximumFiles = 6000
    static let keptFiles = 5000

    func load(_ source: DecoderSource) -> [Float]? {
        guard let url = fileURL(for: source), let data = try? Data(contentsOf: url) else { return nil }
        guard data.count == WaveformShape.levelCount else { return nil }
        return data.map { Float($0) / 255 }
    }

    func save(_ levels: [Float], for source: DecoderSource) {
        guard levels.count == WaveformShape.levelCount, let url = fileURL(for: source) else { return }
        let data = Data(levels.map { UInt8((min(1, max(0, $0)) * 255).rounded()) })
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
    }

    /// Drops the oldest files once there are too many of them.
    func prune(maximum: Int = maximumFiles, keeping kept: Int = keptFiles) {
        let key = URLResourceKey.contentModificationDateKey
        guard
            let files = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: [key]),
            files.count > maximum
        else { return }
        let byAge = files
            .map { (url: $0, date: (try? $0.resourceValues(forKeys: [key]))?.contentModificationDate ?? .distantPast) }
            .sorted { $0.date > $1.date }
        for file in byAge.dropFirst(kept) {
            try? FileManager.default.removeItem(at: file.url)
        }
    }

    /// `nil` when the song's file is not there, which is also when nothing may be saved.
    private func fileURL(for source: DecoderSource) -> URL? {
        guard
            let attributes = try? FileManager.default.attributesOfItem(atPath: source.url.path),
            let size = attributes[.size] as? NSNumber,
            let modified = attributes[.modificationDate] as? Date
        else { return nil }
        let range = source.frameRange.map { "\($0.lowerBound)-\($0.upperBound)" } ?? "whole"
        let identity = "\(Self.version)|\(source.url.path)|\(size)|\(modified.timeIntervalSince1970)|\(range)"
        let name = SHA256.hash(data: Data(identity.utf8)).map { String(format: "%02x", $0) }.joined()
        return directory.appendingPathComponent(name).appendingPathExtension("wave")
    }
}
