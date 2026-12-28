import DesignSystem
import SwiftUI

/// Left / right balance, at the foot of the equalizer where the rest of the sound lives.
struct BalanceRow: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: tokens.spacing.small) {
            Text(DesignSystemStrings.balanceLabel)
                .font(tokens.typography.caption.font)
                .foregroundStyle(tokens.colors.textSecondary.resolve(scheme))
            end("L", balance: -1)
            BalanceSlider(value: balance)
                .frame(maxWidth: 260)
            end("R", balance: 1)
            Button { environment.player.setBalance(0) } label: {
                Image(systemName: "arrow.counterclockwise")
                    .foregroundStyle(tokens.colors.textTertiary.resolve(scheme))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
            .help(Text(MacAMPStrings.resetBalance))
            .accessibilityLabel(Text(MacAMPStrings.resetBalance))
            .accessibilityIdentifier("player.balanceReset")
            Spacer(minLength: 0)
        }
    }

    /// Clicking a letter sends everything to that side.
    private func end(_ letter: String, balance: Float) -> some View {
        Button { environment.player.setBalance(balance) } label: {
            Text(verbatim: letter)
                .font(tokens.typography.caption.font)
                .foregroundStyle(tokens.colors.textTertiary.resolve(scheme))
                .frame(width: 14)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
    }

    /// The slider runs `0...1`, the engine `-1...1`.
    private var balance: Binding<Double> {
        Binding(
            get: { Double((environment.player.balance + 1) / 2) },
            set: { environment.player.setBalance(Float($0 * 2 - 1)) }
        )
    }
}
