// SoundScreen — everything that shapes the sound, in one place: what it goes through right
// now, the ten faders, and where and how it is heard.
import DesignSystem
import Persistence
import SwiftUI
import ViewModels

struct SoundScreen: View {
    @Environment(\.windowTier) private var tier

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: String(localized: MacAMPStrings.playerSound)) { EmptyView() } buttons: {
                DetourCloseButton()
            }
            ScrollView {
                VStack(spacing: 12) {
                    VStack(spacing: 14) {
                        SoundStrip()
                        EqualizerBoard()
                    }
                    .padding(18)
                    .metalCase()
                    SoundControls()
                        .padding(18)
                        .metalCase()
                }
                .frame(maxWidth: 1180)
                // Room for the shadow of the cases, which the scroll view would cut off.
                .padding(.horizontal, 12)
                .padding(.top, 2)
                .padding(.bottom, 24)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
            .padding(.horizontal, tier == .small ? 0 : 8)
        }
        .followsCoverColours()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("sound.screen")
    }
}

// MARK: - What the sound goes through

/// The way of the sound on black glass, with a lamp for whatever takes part in it.
private struct SoundStrip: View {
    @Environment(AppEnvironment.self) private var environment

    @State private var record: TrackRecord?
    @State private var deviceRate: Double?

    var body: some View {
        let path = SignalPathModel(SignalPathReading.inputs(environment, record: record, deviceRate: deviceRate))
        ViewThatFits(in: .horizontal) {
            readings(path, file: path.sourceFormat)
            // In a small window, the two that matter most.
            readings(path, file: path.shortSourceFormat)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
        .onGlass()
        .task(id: environment.player.currentTrack?.trackID) {
            loadRecord()
            deviceRate = await SignalPathReading.deviceRate(environment)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("sound.path")
    }

    private func readings(_ path: SignalPathModel, file: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            SoundStripItem(
                name: SoundStrings.file,
                value: Text(verbatim: file),
                isLit: environment.player.currentTrack != nil
            )
            .fixedSize()
            SoundStripItem(
                name: SignalPathStrings.fieldReplayGain,
                value: Text(verbatim: path.replayGainText),
                isLit: path.inputs.replayGainDB != 0
            )
            SoundStripItem(
                name: MacAMPStrings.playerEqualizer,
                value: equalizer(path),
                isLit: path.graphicEQActive || path.parametricEQActive
            )
            SoundStripItem(
                name: SignalPathStrings.fieldCrossfeed,
                value: Text(path.crossfeedActive ? SignalPathStrings.stateOn : SignalPathStrings.stateOff),
                isLit: path.crossfeedActive
            )
            SoundStripItem(
                name: SignalPathStrings.sectionOutput,
                value: Text(verbatim: path.deviceRateText),
                isLit: deviceRate != nil
            )
        }
    }

    private func equalizer(_ path: SignalPathModel) -> Text {
        // With the faders level, the filters for the headphones are all there is.
        if path.parametricEQActive, !path.graphicEQActive { return Text(SoundStrings.headphonesTitle) }
        if let name = environment.equalizer.selectedPresetName { return Text(verbatim: name) }
        return Text(path.graphicEQActive ? MacAMPStrings.eqCustom : SignalPathStrings.stateFlat)
    }

    /// The song's full record, for the bit depth the queue does not carry.
    private func loadRecord() {
        guard let trackID = environment.player.currentTrack?.trackID else {
            record = nil
            return
        }
        record = try? environment.database.writer.read { database in
            try TrackRecord.fetchOne(database, key: trackID)
        }
    }
}

private struct SoundStripItem: View {
    let name: LocalizedStringResource
    let value: Text
    let isLit: Bool

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            HiFiLamp(isOn: isLit, size: 7).alignmentGuide(.firstTextBaseline) { $0[.bottom] + 1 }
            VStack(alignment: .leading, spacing: 3) {
                Text(name)
                    .font(HiFiFont.display(12.5))
                    .foregroundStyle(tokens.hifi.gold.resolve(scheme))
                value
                    .font(HiFiFont.display(15, bold: true))
                    .foregroundStyle(tokens.hifi.text.resolve(scheme))
            }
            .lineLimit(1)
            .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

#Preview("Sound") {
    SoundScreen()
        .environment(AppEnvironment.preview())
        .environment(AppSettings.preview)
        .environment(NavigationModel())
        .designTokens(.standard)
        .frame(width: 980, height: 640)
        .preferredColorScheme(.dark)
}
