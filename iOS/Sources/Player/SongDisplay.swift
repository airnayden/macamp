// SongDisplay — where in the song we are: the clock, what kind of file it is, the time left, and
// the song's own loudness as a wave to drag in.
//
// Black glass in the neon look. The tube look has number tubes, a green eye that follows the
// music, and the wave on a lit dial.
//
// It is the only part of the player that looks at the clock, so a tick draws nothing else anew.
import DesignSystem
import Persistence
import SwiftUI
import ViewModels

struct SongDisplay: View {
    enum Style {
        /// In the player.
        case full
        /// One row, in the strip of an iPad.
        case strip
    }

    var style = Style.full
    var isRunning = true

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.coverGlow) private var glow
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var wave: SongWaveViewModel?
    @State private var heat: ScrubberHeatViewModel?
    @State private var rise = 0.0
    /// Where a finger drags the song to, as a share of it. `nil` when none does.
    @State private var dragged: Double?
    @State private var format = ""

    var body: some View {
        Group {
            switch (style, tokens.look) {
            case (.full, .neon): neon
            case (.full, .tube): tubes
            case (.strip, _): strip
            }
        }
        .onActiveTick(isActive: isRunning && environment.player.isPlaying, every: 0.5) {
            // A drag owns the position until it ends.
            if dragged == nil { environment.player.refreshProgress() }
        }
        .task(id: environment.player.currentTrack?.id) { await load() }
        .onChange(of: levels.isEmpty, initial: true) { _, isEmpty in
            guard !isEmpty else { return rise = 0 }
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.5)) { rise = 1 }
        }
    }

    // MARK: The two looks

    private var neon: some View {
        VStack(spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                clock(size: 26).frame(maxWidth: .infinity, alignment: .leading)
                formatLine
                Text(verbatim: remaining)
                    .font(tokens.display(16))
                    .foregroundStyle(tokens.hifi.textSoft.dark.color)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .accessibilityHidden(true)
            }
            waveBox(endLabel: nil)
        }
        .padding(.horizontal, 14)
        .padding(.top, 10)
        .padding(.bottom, 4)
        .onGlass(cornerRadius: 9)
    }

    private var tubes: some View {
        VStack(spacing: 12) {
            HStack {
                clock(size: 26).frame(maxWidth: .infinity, alignment: .leading)
                formatLine
                MagicEye(size: 54).frame(maxWidth: .infinity, alignment: .trailing)
            }
            waveBox(endLabel: remaining)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .onLitDial(cornerRadius: 9)
                .padding(.horizontal, 3)
        }
    }

    private var strip: some View {
        HStack(spacing: 16) {
            clock(size: 24)
            if tokens.look == .tube {
                waveBox(endLabel: remaining)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .onLitDial()
            } else {
                waveBox(endLabel: nil)
                Text(verbatim: remaining)
                    .font(tokens.display(15))
                    .foregroundStyle(tokens.hifi.textSoft.dark.color)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, tokens.look == .tube ? 0 : 14)
        .frame(height: 82)
        .background { if tokens.look == .neon { Color.clear.onGlass(cornerRadius: 9) } }
    }

    // MARK: Parts

    @ViewBuilder
    private func clock(size: CGFloat) -> some View {
        let time = SongWaveGeometry.clock(shownElapsed)
        Group {
            if tokens.look == .tube {
                NumberTubes(text: time, size: NumberTubeSize(width: size * 0.84), isLit: hasSong)
            } else {
                Text(verbatim: time)
                    .font(tokens.display(size, bold: true))
                    .foregroundStyle(hasSong ? glow.clock.color : tokens.hifi.cellOff.color)
                    .lineLimit(1)
                    .fixedSize()
            }
        }
        .accessibilityHidden(true)
    }

    private var formatLine: some View {
        Text(verbatim: format)
            .font(tokens.display(14))
            .foregroundStyle(tokens.hifi.gold.dark.color)
            .lineLimit(1)
            .fixedSize()
    }

    private func waveBox(endLabel: String?) -> some View {
        GeometryReader { proxy in
            SongWave(
                levels: levels,
                progress: shownProgress,
                duration: duration,
                hotspot: heat?.heat.flatMap(SongWaveGeometry.hotspot(in:)),
                rise: rise,
                endLabel: endLabel
            )
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { dragged = Self.share(at: $0.location.x, of: proxy.size.width) }
                    .onEnded { gesture in
                        seek(to: Self.share(at: gesture.location.x, of: proxy.size.width) * duration)
                        dragged = nil
                    },
                isEnabled: hasSong
            )
        }
        .frame(height: SongWaveGeometry.waveHeight + 4 + SongWaveGeometry.rulerHeight)
        .accessibilityElement()
        .accessibilityLabel(Text(DesignSystemStrings.seekLabel))
        .accessibilityValue(
            Text(verbatim: "\(SongWaveGeometry.clock(shownElapsed)) / \(SongWaveGeometry.clock(duration))")
        )
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: seek(to: environment.player.elapsed + 5)
            case .decrement: seek(to: environment.player.elapsed - 5)
            @unknown default: break
            }
        }
        .accessibilityIdentifier("player.seek")
    }
}

// MARK: - Position and what is read for a song

private extension SongDisplay {
    var levels: [Float] {
        wave?.levels ?? []
    }

    var duration: Double {
        environment.player.duration
    }

    var hasSong: Bool {
        environment.player.currentTrack != nil && duration > 0
    }

    var shownProgress: Double {
        if let dragged { return dragged }
        guard duration > 0 else { return 0 }
        return min(1, max(0, environment.player.elapsed / duration))
    }

    var shownElapsed: Double {
        if let dragged { return dragged * duration }
        return hasSong ? environment.player.elapsed : 0
    }

    var remaining: String {
        hasSong ? "-" + SongWaveGeometry.clock(max(0, duration - shownElapsed)) : ""
    }

    static func share(at position: CGFloat, of width: CGFloat) -> Double {
        width > 0 ? min(1, max(0, position / width)) : 0
    }

    func seek(to seconds: Double) {
        guard hasSong else { return }
        environment.player.seek(to: min(duration, max(0, seconds)))
    }

    func load() async {
        dragged = nil
        let track = environment.player.currentTrack
        let wave = wave ?? SongWaveViewModel(provider: environment.waveforms)
        self.wave = wave
        let heat = heat ?? ScrubberHeatViewModel(repository: PlaySegmentHeatRepository(environment.database))
        self.heat = heat
        async let measured: Void = wave.load(track)
        async let replayed: Void = heat.load(profileId: environment.activeProfileId, trackId: track?.trackID)
        if let track {
            let record = await environment.record(of: track)
            format = PlayerBarFormat.text(
                filePath: track.filePath,
                bitrate: record?.bitrate,
                sampleRate: record?.sampleRate
            )
        } else {
            format = ""
        }
        _ = await (measured, replayed)
    }
}
