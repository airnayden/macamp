import AppKit
@testable import MacAMP
import Testing

@MainActor
@Suite("Moving bars on the playing song")
struct PlayingBarsTests {
    @Test("the bars move only while the song plays, and only in a window")
    func movesWhilePlaying() {
        let bars = PlayingBarsNSView(frame: NSRect(x: 0, y: 0, width: 17, height: 14))
        bars.isMoving = true
        bars.layoutSubtreeIfNeeded()
        #expect(!Self.isAnyMoving(bars))

        let window = NSWindow(contentRect: bars.frame, styleMask: .borderless, backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        window.contentView?.addSubview(bars)
        bars.layoutSubtreeIfNeeded()
        #expect(Self.isAnyMoving(bars))

        bars.isMoving = false
        #expect(!Self.isAnyMoving(bars))

        bars.isMoving = true
        bars.removeFromSuperview()
        #expect(!Self.isAnyMoving(bars))
    }

    @Test("a click goes through to the play button below")
    func letsClicksThrough() {
        let bars = PlayingBarsNSView(frame: NSRect(x: 0, y: 0, width: 17, height: 14))
        #expect(bars.hitTest(NSPoint(x: 8, y: 7)) == nil)
    }

    private static func isAnyMoving(_ view: NSView) -> Bool {
        (view.layer?.sublayers ?? []).contains { !($0.animationKeys() ?? []).isEmpty }
    }
}
