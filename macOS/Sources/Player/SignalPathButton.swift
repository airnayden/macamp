// SignalPathButton — the player bar's format line, which opens the signal path.
//
// The line already says what kind of file is playing; the signal path is the rest of
// that same sentence, so the line opens it rather than the bar growing another key.
// Deliberately terser than `SignalPathModel.sourceFormat`, which belongs in the panel
// where there is room for it.
//
// The popover's content is not constructed while it is closed, so the panel costs
// nothing when hidden (see `SignalPathPopover` for the no-timer contract).
import DesignSystem
import Persistence
import SwiftUI

/// The gold format line of the player bar, presenting the signal-path panel.
struct SignalPathButton: View {
    /// The full record for the playing track, which carries the bit depth a
    /// ``TrackRef`` does not.
    var trackRecord: TrackRecord?

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @Environment(\.schemeAroundGlass) private var schemeAroundGlass

    @State private var isPresented = false
    @State private var isHovered = false

    var body: some View {
        if let display = formatText, !display.isEmpty {
            Button {
                isPresented.toggle()
            } label: {
                Text(verbatim: display)
                    .font(tokens.display(12.5))
                    .foregroundStyle(tokens.hifi.gold.resolve(scheme))
                    .underline(isHovered)
                    .lineLimit(1)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { isHovered = $0 }
            .pointingHandCursor()
            .help(Text(SignalPathStrings.help))
            .accessibilityLabel(Text(SignalPathStrings.accessibilityLabel))
            .accessibilityHint(Text(SignalPathStrings.accessibilityHint))
            .accessibilityIdentifier("player.signalPathButton")
            .popover(isPresented: $isPresented) {
                SignalPathPopover(trackRecord: trackRecord)
                    .environment(environment)
                    .designTokens(tokens)
                    .environment(\.colorScheme, schemeAroundGlass ?? scheme)
            }
        }
    }

    private var formatText: String? {
        guard let track = environment.player.currentTrack else { return nil }
        return PlayerBarFormat.text(
            filePath: track.filePath,
            bitrate: track.bitrate ?? trackRecord?.bitrate,
            sampleRate: track.sampleRate ?? trackRecord?.sampleRate
        )
    }
}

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

#Preview("Signal path") {
    SignalPathPopover(trackRecord: nil)
        .environment(AppEnvironment.preview())
        .designTokens(.standard)
}
