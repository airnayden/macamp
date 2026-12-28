// KaraokeButton — the round karaoke (vocal-removal) button of the full player.
//
// Two pieces, split so every state is previewable:
//   • `KaraokeButton` — the CONTAINER. Reads the coarse ``KaraokeButtonState`` and
//     the press seams from the live `PlayerViewModel`, then defers to the pure
//     `KaraokeButtonContent`. Absent from the view tree (and the accessibility
//     hierarchy) entirely while ``KaraokeButtonState/hidden``.
//   • `KaraokeButtonContent` — the PURE, state-driven visual, so all five visible
//     states render in `#Preview` (the live model reaches only three hermetically).
//
// What each state says and does is in ``KaraokeButtonSpec``, which the player bar's
// square karaoke key reads too.
//
// It MIRRORS ``TransportButton``'s standard-prominence circular styling but is a
// SEPARATE control (`TransportButton` is a fixed-`Kind` glyph button with no
// six-state / progress-ring / render-vs-toggle support).
//
// Isolation (macOS UI-performance rule 3): the preparation ring is a LEAF
// (`KaraokeProgressRing`) that reads ONLY `PlayerViewModel.karaokePreparationProgress`,
// so a progress update re-renders the arc alone — never the surrounding view.
import DesignSystem
import SwiftUI
import ViewModels

/// The full player's karaoke toggle. Reads the derived state + press seams
/// from the live model and defers to ``KaraokeButtonContent``. Self-hides (renders
/// nothing) while ``KaraokeButtonState/hidden``, so a host `HStack` is unchanged
/// when karaoke is off in Settings.
struct KaraokeButton: View {
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        KaraokeButtonContent(
            state: environment.player.karaokeButtonState,
            onToggle: { environment.player.toggleKaraoke() },
            onRender: { environment.player.requestKaraokeRender() }
        )
    }
}

/// The pure, state-driven karaoke button visual. Fed the derived state + the two press
/// actions by ``KaraokeButton`` (or an explicit state by `#Preview`).
struct KaraokeButtonContent: View {
    let state: KaraokeButtonState
    let onToggle: () -> Void
    let onRender: () -> Void

    /// Matches ``TransportButton/Size/small`` (the other transport glyphs).
    static let diameter: CGFloat = 36
    private static let glyphScale: CGFloat = 0.40

    var body: some View {
        if let spec = KaraokeButtonSpec(state: state, onToggle: onToggle, onRender: onRender) {
            Button(action: spec.action) {
                Image(systemName: spec.icon)
                    .font(.system(size: Self.diameter * Self.glyphScale, weight: .semibold))
            }
            .buttonStyle(KaraokeButtonStyle(diameter: Self.diameter, isActive: spec.lamp == .active))
            .disabled(!spec.isEnabled)
            .help(Text(spec.help))
            .accessibilityLabel(Text(MacAMPStrings.karaokeAccessibilityLabel))
            .accessibilityValue(spec.readyValue)
            .accessibilityHint(Text(spec.hint))
            .accessibilityIdentifier(spec.identifier)
            .overlay {
                if spec.lamp == .preparing { KaraokeProgressRing(diameter: Self.diameter) }
            }
            .overlay(alignment: .topTrailing) {
                if spec.lamp == .ready { KaraokeReadyIndicator() }
            }
            .pointingHandCursor()
        }
    }
}

/// The karaoke preparation progress ring — a value-driven arc around the mic glyph.
///
/// A LEAF that reads ONLY `PlayerViewModel.karaokePreparationProgress`, so a progress
/// update re-renders this arc alone and nothing else (UI-performance rule 3). The
/// `trim` is plain / value-driven — no implicit animation, no ticker — so
/// reduce-motion needs no special handling: nothing here animates.
private struct KaraokeProgressRing: View {
    let diameter: CGFloat

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    private static let lineWidth: CGFloat = 2
    private static let inset: CGFloat = 5

    var body: some View {
        Circle()
            .trim(from: 0, to: environment.player.karaokePreparationProgress ?? 0)
            .stroke(
                tokens.colors.accent.resolve(scheme),
                style: StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round)
            )
            .rotationEffect(.degrees(-90))
            .frame(width: diameter - Self.inset * 2, height: diameter - Self.inset * 2)
            .allowsHitTesting(false)
    }
}

/// A small accent dot marking ``KaraokeButtonState/ready`` — the current track has a
/// cached instrumental, so a press engages karaoke instantly (vs. the distinct
/// `mic.badge.plus` glyph of ``KaraokeButtonState/renderable``, whose press renders
/// on demand). Decorative + non-interactive: it never blocks the tap, and the ready
/// state is announced to VoiceOver via the button's accessibility value.
private struct KaraokeReadyIndicator: View {
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    private static let dotSize: CGFloat = 8

    var body: some View {
        Circle()
            .fill(tokens.colors.accent.resolve(scheme))
            .frame(width: Self.dotSize, height: Self.dotSize)
            .padding(tokens.spacing.xxSmall)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// Standard-prominence circular button styling, mirroring the private
/// `TransportButtonStyle` (glyph + subtle hover fill, accent when active, press
/// scale suppressed under reduce-motion). Reads `\.isEnabled` so the disabled state
/// renders greyed while the `Button`'s own `.disabled(true)` keeps the press inert.
private struct KaraokeButtonStyle: ButtonStyle {
    let diameter: CGFloat
    let isActive: Bool

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @Environment(\.themePresentation) private var presentation
    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovered = false

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        return configuration.label
            .foregroundStyle(foreground)
            .frame(width: diameter, height: diameter)
            .background(Circle().fill(fill(pressed: pressed)))
            .contentShape(Circle())
            .scaleEffect(presentation.reduceMotion ? 1 : (pressed ? 0.9 : 1))
            .animation(
                presentation.reduceMotion ? nil : .spring(duration: tokens.motion.quick),
                value: pressed
            )
            .onHover { isHovered = $0 }
    }

    private var foreground: Color {
        guard isEnabled else { return tokens.colors.textDisabled.resolve(scheme) }
        return isActive
            ? tokens.colors.accent.resolve(scheme)
            : tokens.colors.textPrimary.resolve(scheme)
    }

    private func fill(pressed: Bool) -> Color {
        guard isEnabled else { return tokens.colors.surface.resolve(scheme).opacity(0.001) }
        if isActive { return tokens.colors.accentMuted.resolve(scheme) }
        if pressed { return tokens.colors.surfaceRaised.resolve(scheme) }
        if isHovered { return tokens.colors.surfaceRaised.resolve(scheme).opacity(0.6) }
        return tokens.colors.surface.resolve(scheme).opacity(0.001)
    }
}

#Preview("Karaoke · Renderable") {
    KaraokeButtonContent(state: .renderable, onToggle: {}, onRender: {})
        .environment(AppEnvironment.preview())
        .padding()
}

#Preview("Karaoke · Preparing") {
    KaraokeButtonContent(state: .preparing(0.6), onToggle: {}, onRender: {})
        .environment(AppEnvironment.preview())
        .padding()
}

#Preview("Karaoke · Ready") {
    KaraokeButtonContent(state: .ready, onToggle: {}, onRender: {})
        .environment(AppEnvironment.preview())
        .padding()
}

#Preview("Karaoke · Active") {
    KaraokeButtonContent(state: .active, onToggle: {}, onRender: {})
        .environment(AppEnvironment.preview())
        .padding()
}

#Preview("Karaoke · Disabled") {
    KaraokeButtonContent(state: .disabled(reason: .modelNotBundled), onToggle: {}, onRender: {})
        .environment(AppEnvironment.preview())
        .padding()
}
