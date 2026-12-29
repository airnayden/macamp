// SongListPane — the frame every song list sits in: headings, the rows, and the bar that
// acts on the selected ones.
//
// It is a `List` underneath, not a stack of rows, because a list brings what a listener
// expects of one: arrow keys, shift- and command-click, type-to-select, VoiceOver, and
// dragging several songs at once. The system's own look is switched off so the artwork
// shows through.
import AppKit
import DesignSystem
import Persistence
import SwiftUI

struct SongListPane<Rows: View, MenuItems: View, Bar: View>: View {
    @Binding var selection: Set<Int64>
    /// Whether every row shows its checkbox.
    let showsSelectionBar: Bool
    let order: SongOrder?
    /// See ``albumsAreRare(among:)``.
    var albumsAreRare = false
    var onSort: (SongOrder.Key) -> Void = { _ in }
    let onOpen: (Set<Int64>) -> Void
    @ViewBuilder let menu: (Set<Int64>) -> MenuItems
    @ViewBuilder let bar: () -> Bar
    @ViewBuilder let rows: (SongColumns) -> Rows

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let columns = SongColumns(width: proxy.size.width)
            VStack(spacing: 0) {
                SongListHeadings(columns: columns, order: order, onSort: onSort)
                List(selection: $selection) {
                    rows(columns)
                        .listRowInsets(EdgeInsets())
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                }
                .listStyle(.plain)
                .environment(\.defaultMinListRowHeight, SongColumns.rowHeight)
                .scrollContentBackground(.hidden)
                .environment(\.albumsAreRare, albumsAreRare)
                .background { BareListStyle() }
                .accessibilityIdentifier("songs.list")
                .contextMenu(forSelectionType: Int64.self, menu: menu, primaryAction: onOpen)
                if showsSelectionBar {
                    bar().transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.easeOut(duration: 0.18), value: showsSelectionBar)
        }
        .padding(.horizontal, ScreenMetrics.inset)
    }
}

/// Whether fewer than half of the first songs of a list have an album. Loose files and
/// downloads often come without one.
func albumsAreRare(among songs: some Sequence<TrackRecord>) -> Bool {
    var seen = 0
    var named = 0
    for song in songs.prefix(200) {
        seen += 1
        if song.albumTitle?.isEmpty == false { named += 1 }
    }
    return named * 2 < seen
}

/// Takes the system's selection colour and row gaps away from the list it stands behind.
///
/// SwiftUI has no word for either. The rows draw their own selection instead, in colours
/// that let the artwork through.
struct BareListStyle: NSViewRepresentable {
    final class Finder: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            apply()
        }

        func apply() {
            DispatchQueue.main.async { [weak self] in
                guard let self, let table = nearestTable() else { return }
                if table.selectionHighlightStyle != .none { table.selectionHighlightStyle = .none }
                if table.intercellSpacing != .zero { table.intercellSpacing = .zero }
                table.focusRingType = .none
            }
        }

        /// The list is a sibling somewhere above: climb until a branch holds a table.
        private func nearestTable() -> NSTableView? {
            var ancestor = superview
            while let current = ancestor {
                if let table = Self.table(in: current) { return table }
                ancestor = current.superview
            }
            return nil
        }

        private static func table(in view: NSView) -> NSTableView? {
            if let table = view as? NSTableView { return table }
            for child in view.subviews {
                if let table = table(in: child) { return table }
            }
            return nil
        }
    }

    func makeNSView(context _: Context) -> Finder {
        Finder()
    }

    func updateNSView(_ view: Finder, context _: Context) {
        view.apply()
    }
}
