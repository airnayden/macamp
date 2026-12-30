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

#Preview("Signal path") {
    SignalPathPopover(trackRecord: nil)
        .environment(AppEnvironment.preview())
        .designTokens(.standard)
}
