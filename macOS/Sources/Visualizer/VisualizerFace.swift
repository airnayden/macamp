// VisualizerFace — the fourth face of the full player: the sound itself, in lights in front
// of the MacAMP picture, and the keys for its four kinds.
import DesignSystem
import SwiftUI
import ViewModels
import Visualizer

struct VisualizerFace: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(NavigationModel.self) private var nav
    @Environment(\.coverGlow) private var glow
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let model = environment.visualizer
        ZStack {
            MetalVisualizerView(
                model: model,
                mode: model.mode,
                glow: glow,
                appActive: scenePhase == .active,
                reduceMotion: reduceMotion
            )
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel(Text(VisualizerStrings.title))
            .accessibilityIdentifier("visualizer.surface")
            if environment.player.currentTrack == nil {
                HiFiNote(title: VisualizerStrings.idleMessage, isCentred: true)
                    .wordShade(height: 70, fade: .around)
            }
            VisualizerModeKeys(selection: model.mode, onSelect: model.setMode)
                .padding(20)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                .opacity(nav.nowPlayingShowsControls ? 1 : 0)
                .allowsHitTesting(nav.nowPlayingShowsControls)
        }
    }
}

private struct VisualizerModeKeys: View {
    let selection: VisualizerMode
    let onSelect: (VisualizerMode) -> Void

    var body: some View {
        HStack(spacing: 8) {
            ForEach(VisualizerMode.allCases, id: \.self) { mode in
                Button { onSelect(mode) } label: {
                    LampWords(text: Text(VisualizerStrings.modeName(mode)), isLit: mode == selection)
                }
                .buttonStyle(HiFiKeyStyle(isLit: mode == selection, height: 32))
                .fixedSize()
                .pointingHandCursor()
                .accessibilityAddTraits(mode == selection ? .isSelected : [])
                .accessibilityIdentifier("visualizer.mode.\(mode)")
            }
        }
        .padding(8)
        .metalCase(cornerRadius: 10)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(VisualizerStrings.modeLabel))
    }
}

/// Fills the display with the window, or gives it back.
struct FullScreenButton: View {
    @Environment(NavigationModel.self) private var nav

    var body: some View {
        let isFull = nav.nowPlaying.fillsDisplay
        HeaderButton(
            icon: isFull ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right",
            title: isFull ? VisualizerStrings.exitFullScreen : VisualizerStrings.enterFullScreen
        ) { (NSApp.keyWindow ?? NSApp.mainWindow)?.toggleFullScreen(nil) }
            .accessibilityIdentifier("visualizer.fullScreen")
    }
}
