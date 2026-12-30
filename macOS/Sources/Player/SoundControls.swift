// SoundControls — where the music is heard, and what is turned while listening. The same
// settings as under Settings ▸ Playback, within reach of the ear.
import DesignSystem
import Services
import SwiftUI
import ViewModels

struct SoundControls: View {
    @Environment(AppSettings.self) private var settings
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        SpreadOut(spacing: 26, narrowest: 270, rowSpacing: 16) { controls }
    }

    @ViewBuilder
    private var controls: some View {
        @Bindable var settings = settings
        @Bindable var crossfeed = environment.crossfeed
        SoundControl(title: Setting.output.title, detail: SoundStrings.throughDetail) {
            OutputMenu(router: environment.outputRouting)
        }
        BalanceControl()
        SoundControl(title: Setting.evenLoudness.title, detail: SignalPathStrings.fieldReplayGain) {
            SettingMenu(label: Setting.evenLoudness.title, selection: $settings.replayGainMode, choices: [
                .init(.album, SettingsStrings.evenLoudnessAlbum),
                .init(.track, SettingsStrings.evenLoudnessSong),
                .init(.off, PreferencesStrings.replayGainOff),
            ], identifier: "sound.evenLoudness")
                .onChange(of: settings.replayGainMode) { _, mode in environment.equalizer.setReplayGainMode(mode) }
        }
        SoundControl(title: SoundStrings.noGaps, detail: SoundStrings.noGapsDetail) {
            Toggle(isOn: $settings.gaplessEnabled) { Text(SoundStrings.noGaps) }
                .toggleStyle(HiFiSwitchStyle())
                .accessibilityIdentifier("sound.noGaps")
        }
        SoundControl(title: Setting.crossfeed.title, detail: SoundStrings.crossfeedDetail) {
            Toggle(isOn: $crossfeed.preferences.isEnabled) { Text(Setting.crossfeed.title) }
                .toggleStyle(HiFiSwitchStyle())
                .accessibilityIdentifier("sound.crossfeed")
        }
    }
}

/// Side by side, each as wide as its words need; what is left over is shared out evenly.
/// Without the room for that, in columns of the same width.
///
/// An `HStack` would share out the whole width instead, and break the longest words. And with
/// a `ViewThatFits` around two arrangements, every menu and switch would be made twice.
private struct SpreadOut: Layout {
    let spacing: CGFloat
    /// The least a column is wide.
    let narrowest: CGFloat
    let rowSpacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
        let rows = rows(in: proposal.width, subviews)
        return CGSize(
            width: rows.map { $0.widths.reduce(0, +) + spacing * CGFloat($0.widths.count - 1) }.max() ?? 0,
            height: rows.map(\.height).reduce(0, +) + rowSpacing * CGFloat(max(0, rows.count - 1))
        )
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        var top = bounds.minY
        for row in rows(in: bounds.width, subviews) {
            var left = bounds.minX
            for (index, width) in zip(row.first..., row.widths) {
                subviews[index].place(
                    at: CGPoint(x: left, y: top + row.height / 2),
                    anchor: .leading,
                    proposal: ProposedViewSize(width: width, height: row.height)
                )
                left += width + spacing
            }
            top += row.height + rowSpacing
        }
    }

    private struct Row {
        let first: Int
        let widths: [CGFloat]
        let height: CGFloat
    }

    private func rows(in room: CGFloat?, _ subviews: Subviews) -> [Row] {
        guard !subviews.isEmpty else { return [] }
        let needed = subviews.map { $0.sizeThatFits(.unspecified).width.rounded(.up) }
        guard let room, room.isFinite else { return [row(from: 0, needed, subviews)] }
        let spare = room - needed.reduce(0, +) - spacing * CGFloat(needed.count - 1)
        guard spare < 0 else { return [row(from: 0, needed.map { $0 + spare / CGFloat(needed.count) }, subviews)] }
        let columns = max(1, Int((room + spacing) / (narrowest + spacing)))
        let width = (room - spacing * CGFloat(columns - 1)) / CGFloat(columns)
        return stride(from: 0, to: subviews.count, by: columns).map { first in
            row(from: first, Array(repeating: width, count: min(columns, subviews.count - first)), subviews)
        }
    }

    private func row(from first: Int, _ widths: [CGFloat], _ subviews: Subviews) -> Row {
        // One by one: subviews trap when a part of them is cut out.
        let heights = zip(first..., widths).map { index, width in
            subviews[index].sizeThatFits(ProposedViewSize(width: width, height: nil)).height
        }
        return Row(first: first, widths: widths, height: heights.max() ?? 0)
    }
}

/// Two lines of words and what they are about.
private struct SoundControl<Control: View>: View {
    let title: LocalizedStringResource
    let detail: LocalizedStringResource
    @ViewBuilder var control: Control

    var body: some View {
        HStack(spacing: 10) {
            SettingWords(title: title, detail: Text(detail))
            Spacer(minLength: 0)
            control.layoutPriority(1)
        }
    }
}

/// Everything to one side with a click on its letter, back to the middle with a double click
/// on the slider or with the arrow.
private struct BalanceControl: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(DesignSystemStrings.balanceLabel)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(tokens.hifi.text.resolve(scheme))
                HStack(spacing: 6) {
                    SettingDetail(detail)
                    if environment.player.balance != 0 { resetButton }
                }
            }
            .fixedSize()
            Spacer(minLength: 0)
            HStack(spacing: 5) {
                side("L", SoundStrings.toLeft, balance: -1)
                HiFiFader(
                    value: Binding(
                        get: { Double(environment.player.balance) },
                        set: { environment.player.setBalance(Float($0)) }
                    ),
                    in: -1 ... 1,
                    light: .cover,
                    restsInMiddle: true,
                    label: DesignSystemStrings.balanceLabel,
                    valueText: Text(detail)
                )
                .frame(width: 128)
                .pointingHandCursor()
                .simultaneousGesture(TapGesture(count: 2).onEnded { environment.player.setBalance(0) })
                .accessibilityIdentifier("player.balance")
                side("R", SoundStrings.toRight, balance: 1)
            }
        }
    }

    private var detail: LocalizedStringResource {
        let balance = Double(environment.player.balance)
        guard balance != 0 else { return SoundStrings.balanceDetail }
        let percent = abs(balance).formatted(.percent.precision(.fractionLength(0)))
        return balance < 0 ? SoundStrings.balanceLeft(percent) : SoundStrings.balanceRight(percent)
    }

    private var resetButton: some View {
        Button { environment.player.setBalance(0) } label: {
            Image(systemName: "arrow.counterclockwise")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(tokens.hifi.gold.resolve(scheme))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
        .help(Text(MacAMPStrings.resetBalance))
        .accessibilityLabel(Text(MacAMPStrings.resetBalance))
        .accessibilityIdentifier("player.balanceReset")
    }

    private func side(_ letter: String, _ name: LocalizedStringResource, balance: Float) -> some View {
        Button { environment.player.setBalance(balance) } label: {
            Text(verbatim: letter)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                .frame(width: 18, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
        .help(Text(name))
        .accessibilityLabel(Text(name))
    }
}
