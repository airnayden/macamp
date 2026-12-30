import DesignSystem
import SwiftUI

/// The launch splash: the MacAMP picture, and at its foot what is being done, how far it is
/// and which version this is. `MacAMPApp` shows it while the app warms up, then puts the main
/// window in its place.
struct SplashView: View {
    let phase: SplashPhase

    @Environment(\.designTokens) private var tokens
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isShown = false
    @State private var progress = 0.0

    var body: some View {
        Image(tokens.look == .tube ? "SplashTube" : "Splash")
            .resizable()
            .aspectRatio(contentMode: .fill)
            .overlay { shade }
            .overlay(alignment: .bottom) {
                foot
                    .padding(.horizontal, 28)
                    .padding(.bottom, 24)
                    .opacity(isShown ? 1 : 0)
            }
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .onAppear {
                withAnimation(.easeOut(duration: 0.6)) { isShown = true }
                move(to: phase)
            }
            .onChange(of: phase) { _, newPhase in move(to: newPhase) }
    }

    private var shade: some View {
        let ground = tokens.hifi.stage.dark.color
        return LinearGradient(
            colors: [ground.opacity(0), ground.opacity(0.9)],
            startPoint: UnitPoint(x: 0.5, y: 0.66),
            endPoint: .bottom
        )
    }

    private var foot: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .firstTextBaseline) {
                Text(phase.label)
                    .foregroundStyle(tokens.hifi.text.dark.color)
                    .contentTransition(.opacity)
                Spacer()
                Text(verbatim: versionLabel)
                    .monospacedDigit()
                    .foregroundStyle(tokens.hifi.textSoft.dark.color)
            }
            .font(.system(size: 13, weight: .medium))
            SegmentBar(fraction: progress, height: 7)
                .environment(\.colorScheme, .dark)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }

    private var versionLabel: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        guard let version, !version.isEmpty else { return "" }
        return version
    }

    private func move(to phase: SplashPhase) {
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.6)) { progress = phase.progress }
    }
}

/// What the launch is busy with, and how full the bar is by then.
enum SplashPhase: CaseIterable {
    case loadingLibrary
    case startingEngine

    var label: LocalizedStringResource {
        switch self {
        case .loadingLibrary: SplashStrings.loadingLibrary
        case .startingEngine: SplashStrings.startingEngine
        }
    }

    var progress: Double {
        switch self {
        case .loadingLibrary: 0.55
        case .startingEngine: 1.0
        }
    }
}

private enum SplashStrings {
    static let loadingLibrary = LocalizedStringResource(
        "app.splash.loadingLibrary",
        defaultValue: "Loading library…",
        comment: "Status shown on the launch splash while the music library loads"
    )
    static let startingEngine = LocalizedStringResource(
        "app.splash.startingEngine",
        defaultValue: "Starting audio engine…",
        comment: "Status shown on the launch splash while the audio engine starts"
    )
}
