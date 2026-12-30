// SignalPathPopover — the player-bar readout of what MacAMP is doing to the audio.
//
// A thin view over `SignalPathModel`: every decision (which stages are engaged,
// whether the chain is direct, whether anything is resampling) is made by that pure
// mapper in PlayerCore, and this file only draws the result. Values are
// `Text(verbatim:)` tokens from the mapper; labels come from `SignalPathStrings`.
//
// # No timer, ever
//
// The panel reads live state when it appears and then sits still. The only
// asynchronous work is ONE device-clock read, driven by `.task` — which runs when
// the popover's content is built and is cancelled when it goes away. SwiftUI does
// not construct `.popover` content while the popover is closed, so a hidden panel
// costs exactly nothing and the idle-CPU budget is unaffected. Do NOT add
// `onActiveTick` or a `TimelineView` here.
import DesignSystem
import Persistence
import SwiftUI
import ViewModels

/// The signal-path panel presented from the player bar's format.
struct SignalPathPopover: View {
    /// The full record for the playing track, which carries the bit depth a
    /// ``TrackRef`` does not.
    var trackRecord: TrackRecord?

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    @State private var deviceRate: Double?

    var body: some View {
        let model = SignalPathModel(SignalPathReading.inputs(environment, record: trackRecord, deviceRate: deviceRate))
        VStack(alignment: .leading, spacing: 14) {
            header(model)
            sourceSection(model)
            processingSection(model)
            outputSection(model)
            SettingLine()
            verdict(model)
        }
        .padding(16)
        .frame(width: 350)
        .background { MetalSurface().padding(-20) }
        .task { deviceRate = await SignalPathReading.deviceRate(environment) }
    }
}

// MARK: - Sections

private extension SignalPathPopover {
    func header(_ model: SignalPathModel) -> some View {
        HStack(spacing: 8) {
            Text(SignalPathStrings.title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(tokens.hifi.text.resolve(scheme))
            Spacer(minLength: 0)
            if model.isDSD {
                Text(SignalPathStrings.dsdBadge)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(tokens.hifi.gold.resolve(scheme))
                    .accessibilityIdentifier("signalPath.dsdBadge")
            }
        }
    }

    func sourceSection(_ model: SignalPathModel) -> some View {
        section(SignalPathStrings.sectionSource) {
            row(SignalPathStrings.fieldFormat, Text(verbatim: model.sourceFormat), id: "signalPath.sourceFormat")
            if environment.player.currentTrack == nil { SettingDetail(SignalPathStrings.stateNotPlaying) }
        }
    }

    func processingSection(_ model: SignalPathModel) -> some View {
        section(SignalPathStrings.sectionProcessing) {
            row(SignalPathStrings.fieldReplayGain, Text(verbatim: model.replayGainText))
            row(SignalPathStrings.fieldTotalGain, Text(verbatim: model.composedGainText), isActive: model.gainActive)
            stage(
                SignalPathStrings.fieldGraphicEQ,
                isActive: model.graphicEQActive,
                inactive: SignalPathStrings.stateFlat
            )
            stage(SignalPathStrings.fieldParametricEQ, isActive: model.parametricEQActive)
            stage(SignalPathStrings.fieldCrossfeed, isActive: model.crossfeedActive)
            row(
                SignalPathStrings.fieldBalance,
                model.balanceActive ? Text(verbatim: model.balanceText) : Text(SignalPathStrings.stateCentre),
                isActive: model.balanceActive
            )
        }
    }

    func outputSection(_ model: SignalPathModel) -> some View {
        section(SignalPathStrings.sectionOutput) {
            row(SignalPathStrings.fieldEngineFormat, Text(verbatim: model.connectionFormat))
            row(SignalPathStrings.fieldDeviceRate, Text(verbatim: model.deviceRateText))
            stage(SignalPathStrings.srcBadge, isActive: model.srcActive, id: "signalPath.srcIndicator")
            if model.srcActive { SettingDetail(SignalPathStrings.srcSubtitle) }
        }
    }

    /// The badge, and the sentence that keeps it honest. Both are always present —
    /// a direct path and a processed path are two answers to one question, not a
    /// present/absent decoration.
    func verdict(_ model: SignalPathModel) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) {
                Image(systemName: model.directPath ? "checkmark.seal.fill" : "waveform.path")
                    .foregroundStyle(tokens.hifi.gold.resolve(scheme))
                    .accessibilityHidden(true)
                Text(model.directPath ? SignalPathStrings.directPathTitle : SignalPathStrings.processedTitle)
                    .foregroundStyle(tokens.hifi.text.resolve(scheme))
                    // On the TEXT, not the enclosing stack: a container exposes an
                    // empty label, so an assertion on the badge would read nothing.
                    .accessibilityIdentifier("signalPath.verdict")
            }
            .font(.system(size: 13, weight: .semibold))
            SettingDetail(model.directPath ? SignalPathStrings.directPathSubtitle : SignalPathStrings.processedSubtitle)
        }
    }
}

// MARK: - Building blocks

private extension SignalPathPopover {
    func section(_ header: LocalizedStringResource, @ViewBuilder rows: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(header)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(tokens.hifi.gold.resolve(scheme))
                .padding(.bottom, 1)
            rows()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    func stage(
        _ label: LocalizedStringResource,
        isActive: Bool,
        inactive: LocalizedStringResource = SignalPathStrings.stateOff,
        id: String? = nil
    ) -> some View {
        row(label, Text(isActive ? SignalPathStrings.stateOn : inactive), isActive: isActive, id: id)
    }

    /// A lamp for whatever is engaged, so the panel can be read at a glance.
    ///
    /// The identifier lands on the VALUE text, not on the row, so an assertion reads the
    /// mapped token exactly rather than a container's combined label.
    func row(_ label: LocalizedStringResource, _ value: Text, isActive: Bool = false, id: String? = nil) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            HiFiLamp(isOn: isActive, size: 6)
            Text(label)
                .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: 128, alignment: .leading)
            value
                .monospacedDigit()
                .foregroundStyle(tokens.hifi.text.resolve(scheme))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier(id ?? "")
        }
        .font(.system(size: 12.5, weight: .medium))
    }
}
