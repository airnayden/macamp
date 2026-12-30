// BrowsingWatch — knows when somebody is looking through a list, so the picture behind it can
// step back for as long as that takes.
import AppKit
import SwiftUI

@MainActor
final class BrowsingWatch {
    private let patience: Duration
    private var lastMove = ContinuousClock.now
    private var wait: Task<Void, Never>?
    private var scrolling: Any?

    /// - Parameter patience: how long after the last movement it still counts as looking.
    init(patience: Duration = .seconds(2.5)) {
        self.patience = patience
    }

    /// The pointer moved over the list, or the list moved under the pointer.
    func moved(in nav: NavigationModel) {
        lastMove = .now
        if !nav.isBrowsing { nav.isBrowsing = true }
        listenForScrolling(in: nav)
        guard wait == nil else { return }
        wait = Task { [weak self, weak nav] in
            while let left = self?.timeLeft, left > .zero, !Task.isCancelled {
                try? await Task.sleep(for: left)
            }
            guard !Task.isCancelled else { return }
            nav?.isBrowsing = false
            self?.wait = nil
        }
    }

    /// The pointer went somewhere else.
    func left(_ nav: NavigationModel) {
        wait?.cancel()
        wait = nil
        if let scrolling { NSEvent.removeMonitor(scrolling) }
        scrolling = nil
        if nav.isBrowsing { nav.isBrowsing = false }
    }

    private var timeLeft: Duration {
        patience - (.now - lastMove)
    }

    /// A wheel moves the list without moving the pointer.
    private func listenForScrolling(in nav: NavigationModel) {
        guard scrolling == nil else { return }
        scrolling = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self, weak nav] event in
            MainActor.assumeIsolated {
                if let nav { self?.moved(in: nav) }
            }
            return event
        }
    }
}

private struct BrowsingWatcher: ViewModifier {
    let isOn: Bool

    @Environment(NavigationModel.self) private var nav
    @State private var watch = BrowsingWatch()

    func body(content: Content) -> some View {
        content
            .background {
                PointerArea(
                    onMove: { if isOn { watch.moved(in: nav) } },
                    onLeave: { watch.left(nav) }
                )
            }
            .onChange(of: isOn) { _, isOn in
                if !isOn { watch.left(nav) }
            }
            .onDisappear { watch.left(nav) }
    }
}

/// Hears the pointer wherever it is over this view, whatever lies on top.
///
/// SwiftUI's own hover does not reach through a `List`: its rows are AppKit's.
private struct PointerArea: NSViewRepresentable {
    let onMove: () -> Void
    let onLeave: () -> Void

    func makeNSView(context _: Context) -> PointerAreaView {
        PointerAreaView()
    }

    func updateNSView(_ view: PointerAreaView, context _: Context) {
        view.onMove = onMove
        view.onLeave = onLeave
    }
}

final class PointerAreaView: NSView {
    var onMove: () -> Void = {}
    var onLeave: () -> Void = {}

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(
            rect: .zero,
            options: [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
            owner: self
        ))
    }

    override func hitTest(_: NSPoint) -> NSView? {
        nil
    }

    override func mouseEntered(with _: NSEvent) {
        onMove()
    }

    override func mouseMoved(with _: NSEvent) {
        onMove()
    }

    override func mouseExited(with _: NSEvent) {
        onLeave()
    }
}

extension View {
    /// Tells the picture in the window when this is being looked through.
    func tellsWhenBrowsed(_ isOn: Bool) -> some View {
        modifier(BrowsingWatcher(isOn: isOn))
    }
}
