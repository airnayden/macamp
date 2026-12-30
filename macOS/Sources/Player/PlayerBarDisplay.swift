// PlayerBarDisplay — the middle of the player bar: the song, and where in it we are.
//
// One long black glass. On it the song itself, the clock, the song's own loudness as a wave
// to click and drag in, the time that is left, and — where there is room — the live
// spectrum. A gold bar under the wave marks the part this profile plays most. The tube look
// has the same things standing on its metal instead: number tubes for the clock, a lit dial
// for the wave and a green eye for the spectrum.
//
// `PlayerBarSeek` is the ONLY part of the bar that observes `environment.player.elapsed`,
// so the twice-a-second tick redraws the wave and its two clocks and nothing else.
import DesignSystem
import Persistence
import SwiftUI
import ViewModels

struct PlayerBarDisplay<Song: View>: View {
    let layout: PlayerBarLayout
    @ViewBuilder let song: Song

    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings

    var body: some View {
        let plan = PlayerDisplayLayout(
            width: layout.displayWidth,
            isCompact: layout.isCompact,
            duration: environment.player.duration,
            wantsSpectrum: settings.showVisualizer,
            look: layout.look
        )
        let row = HStack(spacing: layout.songGap) {
            song
            HStack(spacing: plan.gap) {
                PlayerBarSeek(plan: plan)
                if plan.showsSpectrum { PlayerBarSpectrum(width: plan.spectrumWidth) }
            }
        }
        .padding(.horizontal, layout.glassPadding)
        .frame(width: layout.glassWidth, height: PlayerBarLayout.contentHeight)
        if layout.look == .neon { row.onGlass(cornerRadius: 9) } else { row }
    }
}

private struct PlayerBarSpectrum: View {
    let width: CGFloat

    @Environment(\.designTokens) private var tokens

    /// How much lower than the wave's foot a centred spectrum would end, twice over.
    private static let rulerRoom: CGFloat = {
        let wave = SongWaveGeometry.waveHeight
        let block = wave + 4 + SongWaveGeometry.rulerHeight
        return PlayerDisplayLayout.spectrumHeight + block - 2 * wave
    }()

    var body: some View {
        switch tokens.look {
        case .neon:
            InlineSpectrumHost(minimumInterval: 1.0 / 30.0)
                .frame(width: width, height: PlayerDisplayLayout.spectrumHeight)
                // Stands on the same line as the wave, above the ruler.
                .padding(.bottom, Self.rulerRoom)
        case .tube:
            MagicEye(size: width)
        }
    }
}

/// The clock, the wave and the time left. Also in the little player in the menu bar.
struct PlayerBarSeek: View {
    let plan: PlayerDisplayLayout

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.coverGlow) private var glow
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var wave: SongWaveViewModel?
    @State private var heat: ScrubberHeatViewModel?
    @State private var rise = 0.0
    /// Where the pointer drags the song to, as a share of it. `nil` when not dragging.
    @State private var dragged: Double?
    @State private var hovered: Double?

    var body: some View {
        HStack(spacing: plan.gap) {
            clock
            if tokens.look == .tube {
                seekable
                    .frame(width: plan.waveWidth)
                    .padding(.horizontal, plan.dialPadding)
                    .frame(maxHeight: .infinity)
                    .onLitDial()
            } else {
                seekable
                    .frame(width: plan.waveWidth)
            }
            if plan.showsRemaining, tokens.look == .neon {
                Text(verbatim: remaining)
                    .font(tokens.display(plan.remainingSize))
                    .foregroundStyle(tokens.hifi.textSoft.dark.color)
                    .lineLimit(1)
                    .frame(width: plan.remainingWidth, alignment: .trailing)
            }
        }
        .onActiveTick(isActive: environment.player.isPlaying, every: 0.5) { tickProgress() }
        .task(id: environment.player.currentTrack?.id) { await loadWave() }
        .task(id: heatKey) { await loadHeat() }
        .onChange(of: levels.isEmpty, initial: true) { _, isEmpty in raiseWave(isEmpty: isEmpty) }
    }

    @ViewBuilder
    private var clock: some View {
        let time = SongWaveGeometry.clock(shownElapsed)
        if tokens.look == .tube {
            NumberTubes(text: time, size: plan.digits, isLit: hasSong)
                .frame(width: plan.clockWidth, alignment: .leading)
        } else {
            Text(verbatim: time)
                .font(tokens.display(plan.clockSize, bold: true))
                .foregroundStyle(hasSong ? glow.clock.color : tokens.hifi.cellOff.color)
                .lineLimit(1)
                .frame(width: plan.clockWidth, alignment: .leading)
        }
    }

    private var remaining: String {
        hasSong ? "-" + SongWaveGeometry.clock(max(0, duration - shownElapsed)) : ""
    }

    private var seekable: some View {
        SongWave(
            levels: levels,
            progress: shownProgress,
            duration: duration,
            hotspot: hotspot,
            rise: rise,
            endLabel: tokens.look == .tube && plan.showsRemaining ? remaining : nil
        )
        .overlay(alignment: .topLeading) { mostReplayedTooltip }
        .overlay(alignment: .topLeading) { timeBubble }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { dragged = share(at: $0.location.x) }
                .onEnded { gesture in
                    seek(to: share(at: gesture.location.x) * duration)
                    dragged = nil
                },
            isEnabled: hasSong
        )
        .onContinuousHover { phase in
            switch phase {
            case let .active(location): hovered = share(at: location.x)
            case .ended: hovered = nil
            }
        }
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

    /// Names the gold bar. Only its own stretch of the ruler carries the tooltip, so the
    /// words never claim more of the song than the bar does.
    @ViewBuilder
    private var mostReplayedTooltip: some View {
        if hasSong, let hotspot {
            Color.clear
                .frame(width: (hotspot.upperBound - hotspot.lowerBound) * plan.waveWidth, height: 16)
                .contentShape(Rectangle())
                .help(Text(MacAMPStrings.playerMostReplayed))
                .offset(x: hotspot.lowerBound * plan.waveWidth, y: SongWaveGeometry.waveHeight)
        }
    }

    /// The moment under the pointer, on a small plate above the display.
    @ViewBuilder
    private var timeBubble: some View {
        if hasSong, let share = dragged ?? hovered {
            // A point on the wave that the plate stands on, centred.
            Color.clear
                .frame(width: 0, height: 0)
                .overlay(alignment: .bottom) {
                    Text(verbatim: SongWaveGeometry.clock(share * duration))
                        .font(tokens.display(14, bold: true))
                        .foregroundStyle(glow.clock.color)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background {
                            MetalSurface().clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                        }
                        .shadow(color: .black.opacity(0.5), radius: 8, y: 3)
                        .fixedSize()
                }
                .offset(x: share * plan.waveWidth, y: -16)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

/// What the gold bar belongs to: it is read anew for another song and for another listener.
struct ScrubberHeatLoadKey: Equatable {
    let profileId: Int64
    let trackId: Int64?
}

// MARK: - Position

private extension PlayerBarSeek {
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

    func share(at position: CGFloat) -> Double {
        guard plan.waveWidth > 0 else { return 0 }
        return min(1, max(0, position / plan.waveWidth))
    }

    func seek(to seconds: Double) {
        guard hasSong else { return }
        environment.player.seek(to: min(duration, max(0, seconds)))
    }

    func tickProgress() {
        // Playing or not is decided by `onActiveTick`, which also delivers one last tick
        // on pause. A drag owns the position until it ends.
        guard dragged == nil else { return }
        environment.player.refreshProgress()
    }
}

// MARK: - The wave and the gold bar

private extension PlayerBarSeek {
    var levels: [Float] {
        wave?.levels ?? []
    }

    var hotspot: ClosedRange<Double>? {
        heat?.heat.flatMap(SongWaveGeometry.hotspot(in:))
    }

    var heatKey: ScrubberHeatLoadKey {
        ScrubberHeatLoadKey(
            profileId: environment.profileService.activeProfile.id ?? ProfileRecord.guestID,
            trackId: environment.player.currentTrack?.trackID
        )
    }

    func loadWave() async {
        dragged = nil
        let model = wave ?? SongWaveViewModel(provider: environment.waveforms)
        if wave == nil { wave = model }
        await model.load(environment.player.currentTrack)
    }

    func loadHeat() async {
        let key = heatKey
        let model = heat ?? ScrubberHeatViewModel(repository: PlaySegmentHeatRepository(environment.database))
        if heat == nil { heat = model }
        await model.load(profileId: key.profileId, trackId: key.trackId)
    }

    /// Lets the wave grow out of the flat line once the song has been read.
    func raiseWave(isEmpty: Bool) {
        guard !isEmpty else {
            rise = 0
            return
        }
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.5)) { rise = 1 }
    }
}
