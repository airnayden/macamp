// PlayerKeys — the volume, and shuffle, repeat, sound and up next in their slim tube.
import AVFAudio
import DesignSystem
import MediaPlayer
import Services
import SwiftUI

struct ExtraKeys: View {
    @Binding var sheet: PlayerSheet?

    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        let player = environment.player
        HStack(spacing: 0) {
            key("shuffle", DesignSystemStrings.transportShuffle, isLit: player.shuffle) {
                player.setShuffle(!player.shuffle)
            }
            key(
                player.repeatMode == .one ? "repeat.1" : "repeat",
                DesignSystemStrings.transportRepeat,
                isLit: player.repeatMode != .off,
                action: turnRepeat
            )
            .accessibilityValue(Text(NowPlayingStrings.name(of: player.repeatMode)))
            key("slider.vertical.3", NowPlayingStrings.sound, isLit: isShaped) { sheet = .sound }
            key("list.bullet", NowPlayingStrings.upNext, isLit: false) { sheet = .upNext }
        }
        .inSlimTube()
    }

    /// Whether the equalizer changes the sound at all.
    private var isShaped: Bool {
        environment.equalizer.bandGains.contains { abs($0) > 0.05 }
    }

    private func key(
        _ icon: String,
        _ name: LocalizedStringResource,
        isLit: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) { ExtraKeyFace(icon: icon, isLit: isLit) }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(name))
            .accessibilityAddTraits(isLit ? .isSelected : [])
            .accessibilityIdentifier("player.\(icon)")
    }

    private func turnRepeat() {
        let next: RepeatMode = switch environment.player.repeatMode {
        case .off: .all
        case .all: .one
        case .one: .off
        }
        environment.player.setRepeatMode(next)
    }
}

extension View {
    /// A row of keys in an unlit tube.
    ///
    /// - Parameter ground: how dark it is inside, for what may lie behind it.
    func inSlimTube(ground: Double = 0.35) -> some View {
        modifier(SlimTube(ground: ground))
    }
}

private struct SlimTube: ViewModifier {
    let ground: Double

    @Environment(\.designTokens) private var tokens

    func body(content: Content) -> some View {
        content
            .frame(height: 46)
            .background {
                Capsule()
                    .fill(.black.opacity(ground))
                    .overlay { Capsule().strokeBorder(tokens.hifi.veil.dark.color.opacity(0.4), lineWidth: 1) }
            }
    }
}

struct ExtraKeyFace: View {
    let icon: String
    let isLit: Bool

    @Environment(\.designTokens) private var tokens
    @Environment(\.coverGlow) private var glow

    var body: some View {
        Image(systemName: icon)
            .font(.system(size: 18, weight: .medium))
            .foregroundStyle((isLit ? glow.tube(for: .dark) : tokens.hifi.text.dark).color)
            .shadow(color: isLit ? glow.high.color.opacity(0.9) : .clear, radius: 6)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
    }
}

// MARK: - Volume

/// The iPhone's own volume, on a fader. The system only lets its own control set it, so that is
/// what lies here, drawn in the look of the app.
struct VolumeRow: View {
    @Environment(\.designTokens) private var tokens
    @State private var volume = Double(AVAudioSession.sharedInstance().outputVolume)

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "speaker.wave.2")
                .font(.system(size: 15, weight: .medium))
                .frame(width: 24)
            #if targetEnvironment(simulator)
                // The simulator has no volume to turn, and shows nothing here.
                HiFiFader(
                    value: $volume,
                    light: .line,
                    label: DesignSystemStrings.volumeLabel,
                    valueText: Text(volume, format: .percent.precision(.fractionLength(0)))
                )
            #else
                SystemVolume()
            #endif
            Text(verbatim: "\(Int((volume * 100).rounded()))")
                .font(tokens.display(14))
                .frame(width: 30, alignment: .trailing)
        }
        .foregroundStyle(tokens.hifi.textSoft.dark.color)
        .frame(height: 34)
        .onReceive(AVAudioSession.sharedInstance().publisher(for: \.outputVolume).receive(on: RunLoop.main)) {
            volume = Double($0)
        }
        .accessibilityElement(children: .contain)
    }
}

private struct SystemVolume: UIViewRepresentable {
    @Environment(\.designTokens) private var tokens
    @Environment(\.coverGlow) private var glow
    @Environment(\.displayScale) private var scale

    func makeUIView(context _: Context) -> CentredVolumeView {
        CentredVolumeView()
    }

    func updateUIView(_ view: CentredVolumeView, context _: Context) {
        let look = CentredVolumeView.Look(light: glow.tube(for: .dark), look: tokens.look)
        guard view.look != look else { return }
        view.look = look
        let handle = ImageRenderer(content: VolumeHandle().designTokens(tokens))
        handle.scale = scale
        view.setVolumeThumbImage(handle.uiImage, for: .normal)
        view.setMinimumVolumeSliderImage(Self.groove(look.light.color), for: .normal)
        view.setMaximumVolumeSliderImage(Self.groove(tokens.hifi.cellOff.color), for: .normal)
    }

    private static func groove(_ color: Color) -> UIImage {
        let height: CGFloat = 4
        let size = CGSize(width: height + 1, height: height)
        return UIGraphicsImageRenderer(size: size)
            .image { _ in
                UIColor(color).setFill()
                UIBezierPath(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: height / 2).fill()
            }
            .resizableImage(withCapInsets: UIEdgeInsets(top: 0, left: height / 2, bottom: 0, right: height / 2))
    }
}

/// The same as on ``HiFiFader``.
private struct VolumeHandle: View {
    @Environment(\.designTokens) private var tokens

    var body: some View {
        Group {
            if tokens.look == .tube {
                FaderHandle(size: HiFiFaderGeometry.handle, mark: .vertical)
            } else {
                Circle().fill(ColorValue(hex: 0xFFFAF2).color).frame(width: 18, height: 18)
            }
        }
        .environment(\.colorScheme, .dark)
        .padding(3)
    }
}

/// The system draws its slider at the top; here it lies in the middle.
private final class CentredVolumeView: MPVolumeView {
    struct Look: Equatable {
        let light: ColorValue
        let look: HiFiLook
    }

    var look: Look?

    override func volumeSliderRect(forBounds bounds: CGRect) -> CGRect {
        bounds
    }
}
