// VisualizerSheet — the iOS visualizer sheet, bound to `VisualizerViewModel`.
//
// Hosts the Metal visualizer surface (``MetalVisualizerView``) edge-to-edge with
// the switch between its modes (bars / oscilloscope / particles / aurora).
// iOS ships Metal modes ONLY — projectM is macOS-only. Frames are PULLED on the
// render cadence; nothing is pushed from the audio thread, and the GPU pauses
// whenever the sheet is dismissed or the app deactivates.
import DesignSystem
import SwiftUI
import ViewModels
import Visualizer

/// The visualizer surface plus its mode switcher, presented as a sheet.
struct VisualizerSheet: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dismiss) private var dismiss
    @Environment(\.designTokens) private var tokens
    @Environment(\.coverGlow) private var glow
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var model: VisualizerViewModel {
        environment.visualizer
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                stageBackground
                MetalVisualizerView(
                    model: model,
                    mode: model.mode,
                    accent: accentSIMD,
                    background: backgroundSIMD,
                    appActive: scenePhase == .active,
                    reduceMotion: reduceMotion
                )
                .ignoresSafeArea(edges: .bottom)
                modeSwitcher
            }
            .navigationTitle(Text(MacAMPStrings.visualizerModeName(model.mode)))
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(tokens.hifi.stage.dark.color, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { doneButton }
            }
        }
    }
}

// MARK: - Controls

private extension VisualizerSheet {
    var modeSwitcher: some View {
        HStack(spacing: 0) {
            ForEach(VisualizerMode.allCases, id: \.self) { mode in
                Button { model.setMode(mode) } label: {
                    ExtraKeyFace(icon: symbol(for: mode), isLit: model.mode == mode)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(MacAMPStrings.visualizerModeName(mode)))
                .accessibilityAddTraits(model.mode == mode ? .isSelected : [])
                .accessibilityIdentifier("visualizer.\(mode)")
            }
        }
        .inSlimTube(ground: 0.8)
        .frame(maxWidth: 420)
        .padding(.horizontal, ScreenLayout.edge)
        .padding(.bottom, tokens.spacing.xLarge)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(MacAMPStrings.visualizerModeLabel))
    }

    var doneButton: some View {
        Button { dismiss() } label: {
            Text(MacAMPStrings.done)
        }
    }

    var stageBackground: some View {
        tokens.hifi.stage.dark.color.ignoresSafeArea()
    }

    var accentSIMD: SIMD4<Float> {
        glow.high.simd4
    }

    func symbol(for mode: VisualizerMode) -> String {
        switch mode {
        case .bars: "waveform"
        case .oscilloscope: "waveform.path"
        case .particles: "sparkles"
        case .aurora: "sun.haze.fill"
        }
    }

    var backgroundSIMD: SIMD4<Float> {
        tokens.hifi.stage.dark.simd4
    }
}

#Preview {
    VisualizerSheet()
        .environment(AppEnvironment.preview())
        .designTokens(.standard)
}
