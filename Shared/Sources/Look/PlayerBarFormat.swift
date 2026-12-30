import Foundation

/// The one-line answer to "what am I listening to": the container, and the number that
/// says how good it is.
enum PlayerBarFormat {
    /// Sample rate for lossless files, bitrate for the others — the figure each kind is
    /// judged by. Just the container when the tags carry neither.
    static func text(filePath: String, bitrate: Int?, sampleRate: Int?) -> String {
        let container = URL(fileURLWithPath: filePath).pathExtension.uppercased()
        let quality = isLossless(container, bitrate: bitrate) ? rateText(sampleRate) : bitrateText(bitrate)
        return [container, quality ?? rateText(sampleRate) ?? ""].filter { !$0.isEmpty }.joined(separator: ", ")
    }

    private static let losslessContainers: Set<String> = [
        "FLAC", "ALAC", "WAV", "WAVE", "AIFF", "AIF", "AIFC", "APE", "WV", "TTA", "DSF", "DFF", "SHN", "CAF",
    ]

    /// `m4a` holds both kinds; no lossy codec in it runs anywhere near 500 kbps.
    private static func isLossless(_ container: String, bitrate: Int?) -> Bool {
        losslessContainers.contains(container) || (bitrate ?? 0) >= 500_000
    }

    private static func bitrateText(_ bitrate: Int?) -> String? {
        guard let bitrate, bitrate >= 1000 else { return nil }
        return "\(bitrate / 1000) kbps"
    }

    private static func rateText(_ hertz: Int?) -> String? {
        guard let hertz, hertz > 0 else { return nil }
        let kilo = Double(hertz) / 1000
        return kilo == kilo.rounded() ? "\(Int(kilo)) kHz" : String(format: "%.1f kHz", kilo)
    }
}
