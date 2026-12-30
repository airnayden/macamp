// VisualizerStrings — user-facing copy for the macOS visualizer host.
//
// Every label resolves through a `LocalizedStringResource` with an English
// `defaultValue`, so the running app and previews show real copy now and the
// dotted keys (`visualizer.<area>.<element>`) are the single handoff list for
// Task 44. The mode keys deliberately match `VisualizerMode.localizationKey`
// (`visualizer.mode.<rawValue>`).
import Foundation
import Visualizer

/// Localized copy for the visualizer surface and its overlay controls.
enum VisualizerStrings {
    static let title = LocalizedStringResource(
        "visualizer.title",
        defaultValue: "Visualizer",
        comment: "Title of the audio visualizer surface"
    )
    static let modeLabel = LocalizedStringResource(
        "visualizer.mode.label",
        defaultValue: "Kind of visualizer",
        comment: "Accessibility label for the visualizer mode switcher"
    )
    static let enterFullScreen = LocalizedStringResource(
        "visualizer.action.enterFullScreen",
        defaultValue: "Full screen",
        comment: "Button that puts the visualizer window into native full screen"
    )
    static let exitFullScreen = LocalizedStringResource(
        "visualizer.action.exitFullScreen",
        defaultValue: "Leave full screen",
        comment: "Button that leaves native full screen"
    )
    static let idleMessage = LocalizedStringResource(
        "visualizer.idle.message",
        defaultValue: "Play a song to see it",
        comment: "Shown over the visualizer while nothing plays"
    )

    /// What a kind is called on its key. Keys match ``VisualizerMode/localizationKey``.
    static func modeName(_ mode: VisualizerMode) -> LocalizedStringResource {
        switch mode {
        case .bars:
            LocalizedStringResource(
                "visualizer.mode.bars",
                defaultValue: "Bars",
                comment: "Frequency-domain spectrum bars visual mode"
            )
        case .oscilloscope:
            LocalizedStringResource(
                "visualizer.mode.oscilloscope",
                defaultValue: "Wave",
                comment: "Time-domain waveform visual mode"
            )
        case .particles:
            LocalizedStringResource(
                "visualizer.mode.particles",
                defaultValue: "Sparks",
                comment: "Spectrum-reactive particle field visual mode"
            )
        case .aurora:
            LocalizedStringResource(
                "visualizer.mode.aurora",
                defaultValue: "Aurora",
                comment: "Flowing aurora art visual mode"
            )
        }
    }
}
