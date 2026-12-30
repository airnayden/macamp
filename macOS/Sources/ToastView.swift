import DesignSystem
import Observation
import SwiftUI

@MainActor
@Observable
public final class ToastManager {
    public private(set) var activeToast: ToastMessage?
    private var dismissTask: Task<Void, Never>?

    public struct ToastMessage: Equatable {
        public let text: String
        public let icon: String
    }

    public init() {}

    public func show(text: String, icon: String = "checkmark.circle.fill") {
        dismissTask?.cancel()
        activeToast = ToastMessage(text: text, icon: icon)
        dismissTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2.5))
            if !Task.isCancelled { activeToast = nil }
        }
    }
}

/// A small plate of metal at the top of the window that says what just happened, and goes
/// again by itself.
struct ToastOverlay: View {
    @Environment(ToastManager.self) private var toastManager
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack {
            if let toast = toastManager.activeToast {
                plate(toast)
                    .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
            }
            Spacer()
        }
        .animation(.spring(duration: 0.3), value: toastManager.activeToast)
        .allowsHitTesting(false)
    }

    private func plate(_ toast: ToastManager.ToastMessage) -> some View {
        HStack(spacing: 10) {
            Image(systemName: toast.icon)
                .foregroundStyle(tokens.hifi.gold.resolve(scheme))
            Text(verbatim: toast.text)
                .foregroundStyle(tokens.hifi.text.resolve(scheme))
                .lineLimit(2)
        }
        .font(.system(size: 13.5, weight: .semibold))
        .padding(.horizontal, 18)
        .padding(.vertical, 11)
        .metalCase(cornerRadius: 9)
        .frame(maxWidth: 560)
        .padding(.top, 14)
        // Combined first: an identifier on a container holding an SF Symbol is
        // shadowed by its children, and `.combine` leaves none to shadow it.
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("toast")
    }
}
