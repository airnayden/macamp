// PINPromptView — the pad for somebody's PIN: six cells on black glass and keys for the
// numbers. A PIN may have letters too, so whatever is typed goes in as well.
import DesignSystem
import Persistence
import Services
import SwiftUI

struct PINPromptView: View {
    let profile: ProfileRecord
    let onCancel: () -> Void
    /// Whether it was the right one.
    let onSubmit: (String) -> Bool

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @Environment(\.coverGlow) private var glow
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var pin = ""
    @State private var showError = false
    @State private var shakeAmount: CGFloat = 0
    @FocusState private var fieldFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                ProfileAvatarView(
                    preset: ProfileAvatarPreset(id: profile.avatarId), imagePath: profile.avatarImagePath, size: 50
                )
                .accessibilityHidden(true)
                Text(ProfileStrings.pinTitle(profileName: profile.shownName))
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(tokens.hifi.text.resolve(scheme))
                    .lineLimit(2)
                    .accessibilityAddTraits(.isHeader)
            }
            cells
            hint
            numbers
            keys
        }
        .padding(20)
        .frame(width: 368)
        .metalCase()
        .onAppear { DispatchQueue.main.async { fieldFocused = true } }
    }

    // MARK: Cells

    private var cells: some View {
        ZStack {
            // It is typed into, but only the cells are seen.
            SecureField("", text: $pin)
                .textFieldStyle(.plain)
                .focused($fieldFocused)
                .opacity(0.02)
                .accessibilityIdentifier("profiles.pinField")
                .accessibilityLabel(Text(ProfileStrings.pinFieldLabel))
                .onChange(of: pin) { _, newValue in sanitize(newValue) }
                .onSubmit(submit)
            HStack(spacing: 7) {
                ForEach(0 ..< ProfilePIN.maxLength, id: \.self, content: cell)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .padding(13)
        .onGlass()
        .contentShape(Rectangle())
        .onTapGesture { fieldFocused = true }
        .modifier(ShakeEffect(animatableData: shakeAmount))
    }

    private func cell(_ index: Int) -> some View {
        let isFilled = index < pin.count
        return RoundedRectangle(cornerRadius: 5, style: .continuous)
            .fill(isFilled ? glow.high.color.opacity(0.13) : .white.opacity(0.045))
            .frame(height: 40)
            .overlay {
                Circle()
                    .fill(isFilled ? Color.white : .white.opacity(0.1))
                    .frame(width: 8, height: 8)
                    .background { if isFilled { Circle().fill(glow.high.color).padding(-3.5) } }
                    .shadow(color: isFilled ? glow.high.color : .clear, radius: 7)
            }
            .overlay(alignment: .bottom) {
                if index == pin.count, fieldFocused {
                    Capsule().fill(tokens.hifi.gold.dark.color).frame(height: 2)
                }
            }
    }

    @ViewBuilder
    private var hint: some View {
        if showError {
            SettingNotice(kind: .warning, text: Text(ProfileStrings.pinError))
                .accessibilityIdentifier("profiles.pinError")
        } else {
            SettingDetail(ProfileStrings.editorPINPrompt)
        }
    }

    // MARK: Keys

    private var numbers: some View {
        Grid(horizontalSpacing: 8, verticalSpacing: 8) {
            ForEach([1 ... 5, 6 ... 10], id: \.self) { row in
                GridRow {
                    ForEach(row, id: \.self) { number in numberKey(number % 10) }
                }
            }
        }
    }

    private func numberKey(_ number: Int) -> some View {
        Button {
            pin += "\(number)"
            fieldFocused = true
        } label: {
            Text(verbatim: "\(number)")
                .font(HiFiFont.display(18, bold: true))
                .foregroundStyle(tokens.hifi.gold.resolve(scheme))
        }
        .buttonStyle(HiFiKeyStyle(height: 42))
        .pointingHandCursor()
    }

    private var keys: some View {
        HStack(spacing: 8) {
            MetalButton(ProfileStrings.pinCancel, action: onCancel)
            Button { pin = String(pin.dropLast()) } label: {
                Image(systemName: "delete.left").font(.system(size: 13, weight: .semibold))
            }
            .buttonStyle(HiFiKeyStyle(width: 40, height: 32))
            .pointingHandCursor()
            .disabled(pin.isEmpty)
            .help(Text(ListenerStrings.erase))
            .accessibilityLabel(Text(ListenerStrings.erase))
            Button(action: submit) { Text(ProfileStrings.pinUnlock) }
                .buttonStyle(HiFiControlStyle(tone: .primary, fillsWidth: true))
                .pointingHandCursor()
                .keyboardShortcut(.defaultAction)
                .disabled(pin.count < ProfilePIN.minLength)
        }
    }

    // MARK: Checking

    private func sanitize(_ newValue: String) {
        let filtered = String(newValue.filter { $0.isLetter || $0.isNumber }.prefix(ProfilePIN.maxLength))
        if filtered != pin { pin = filtered }
        // A failed attempt empties the field itself; only the next keystroke
        // dismisses the message, or it would vanish before it could be read.
        if showError, !filtered.isEmpty { showError = false }
    }

    private func submit() {
        guard pin.count >= ProfilePIN.minLength else { return }
        if onSubmit(pin) { return }
        failAttempt()
    }

    private func failAttempt() {
        showError = true
        if reduceMotion {
            pin = ""
        } else {
            withAnimation(.linear(duration: tokens.motion.standard)) { shakeAmount += 1 }
            DispatchQueue.main.asyncAfter(deadline: .now() + tokens.motion.standard) { pin = "" }
        }
        fieldFocused = true
    }
}

private struct ShakeEffect: GeometryEffect {
    var animatableData: CGFloat

    private let travel: CGFloat = 8
    private let cycles = 3.0

    func effectValue(size _: CGSize) -> ProjectionTransform {
        let offset = travel * CGFloat(sin(Double(animatableData) * .pi * cycles))
        return ProjectionTransform(CGAffineTransform(translationX: offset, y: 0))
    }
}
