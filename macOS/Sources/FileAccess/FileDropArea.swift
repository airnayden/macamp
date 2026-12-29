// FileDropArea — takes files that are dropped on the window, and nothing else.
//
// SwiftUI's `dropDestination` signs up for every kind of data, whatever type it is given,
// and only looks at what it caught afterwards. Around a list of songs it also catches a
// song on its way to another place in that list, and the song never gets there. This one
// signs up for files alone, so everything else goes to whatever is meant for it.
import AppKit
import SwiftUI

struct FileDropArea: NSViewRepresentable {
    /// Whether files are held over the area right now.
    @Binding var isTargeted: Bool
    /// Says whether there was anything to do with them.
    let onDrop: ([URL]) -> Bool

    func makeNSView(context _: Context) -> Area {
        let area = Area()
        area.registerForDraggedTypes([.fileURL])
        return area
    }

    func updateNSView(_ area: Area, context _: Context) {
        area.onTarget = { if isTargeted != $0 { isTargeted = $0 } }
        area.onDrop = onDrop
    }

    final class Area: NSView {
        var onTarget: (Bool) -> Void = { _ in }
        var onDrop: ([URL]) -> Bool = { _ in false }

        /// Clicks are for what is on screen here.
        override func hitTest(_: NSPoint) -> NSView? {
            nil
        }

        override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
            guard sender.draggingSourceOperationMask.contains(.copy) else { return [] }
            onTarget(true)
            return .copy
        }

        override func draggingExited(_: NSDraggingInfo?) {
            onTarget(false)
        }

        override func draggingEnded(_: NSDraggingInfo) {
            onTarget(false)
        }

        override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
            let files = sender.draggingPasteboard.readObjects(
                forClasses: [NSURL.self],
                options: [.urlReadingFileURLsOnly: true]
            )
            return onDrop((files as? [URL]) ?? [])
        }
    }
}
