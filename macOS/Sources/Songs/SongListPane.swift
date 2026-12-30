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
    var order: SongOrder?
    /// See ``albumsAreRare(among:)``.
    var albumsAreRare = false
    /// See ``SongListHeadings``.
    var onSort: ((SongOrder?) -> Void)?
    var hasOwnOrder = false
    /// The songs behind the given rows, in the order on screen.
    let songs: (Set<Int64>) -> [TrackRecord]
    let onOpen: (Set<Int64>) -> Void
    @ViewBuilder let menu: (Set<Int64>) -> MenuItems
    @ViewBuilder let bar: () -> Bar
    @ViewBuilder let rows: (SongColumns) -> Rows

    @Environment(AppSettings.self) private var settings
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var scrollBar = ScrollBar.width

    var body: some View {
        GeometryReader { proxy in
            let columns = SongColumns(width: proxy.size.width - scrollBar, choice: settings.songColumns)
            VStack(spacing: 0) {
                SongListHeadings(columns: columns, order: order, onSort: onSort, hasOwnOrder: hasOwnOrder)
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
                .copiesSongs { songs(selection) }
                if showsSelectionBar {
                    bar().transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.easeOut(duration: 0.18), value: showsSelectionBar)
        }
        .padding(.horizontal, ScreenMetrics.inset)
        .onReceive(NotificationCenter.default.publisher(for: ScrollBar.styleChange)) { _ in
            scrollBar = ScrollBar.width
        }
    }
}

@MainActor
enum ScrollBar {
    static let styleChange = NSScroller.preferredScrollerStyleDidChangeNotification

    /// What scroll bars take away from a list: nothing while they float above it, but their
    /// whole width where they always show, as they do once a mouse is connected.
    static var width: CGFloat {
        guard NSScroller.preferredScrollerStyle == .legacy else { return 0 }
        return NSScroller.scrollerWidth(for: .regular, scrollerStyle: .legacy)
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

/// Takes the system's selection colour and row gaps away from the list it stands behind, and
/// keeps its rows as wide as the list.
///
/// SwiftUI has no word for any of it. The rows draw their own selection instead, in colours
/// that let the artwork through. And where scroll bars always show, the system may take
/// their width from the rows twice, once before and once after the first rows arrive.
struct BareListStyle: NSViewRepresentable {
    final class Finder: NSView {
        private weak var table: NSTableView?
        private var triesLeft = 0

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            apply()
        }

        override func setFrameSize(_ newSize: NSSize) {
            super.setFrameSize(newSize)
            if table == nil { apply() }
        }

        /// The list may come a little later than this view, so it is looked for again for a
        /// second or so.
        func apply() {
            triesLeft = 20
            DispatchQueue.main.async { [weak self] in self?.find() }
        }

        private func find() {
            guard window != nil else { return }
            guard let table = nearestTable() else {
                triesLeft -= 1
                if triesLeft > 0 {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in self?.find() }
                }
                return
            }
            if table.selectionHighlightStyle != .none { table.selectionHighlightStyle = .none }
            if table.intercellSpacing != .zero { table.intercellSpacing = .zero }
            table.focusRingType = .none
            watchWidth(of: table)
        }

        private func watchWidth(of table: NSTableView) {
            guard self.table !== table, let frame = table.enclosingScrollView?.contentView else { return }
            NotificationCenter.default.removeObserver(self, name: NSView.frameDidChangeNotification, object: nil)
            self.table = table
            fillWidth()
            frame.postsFrameChangedNotifications = true
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(fillWidth),
                name: NSView.frameDidChangeNotification,
                object: frame
            )
        }

        @objc private func fillWidth() {
            // The sidebar's own style leaves room beside its rows.
            guard let table, table.effectiveStyle == .plain,
                  table.tableColumns.count == 1, let column = table.tableColumns.first,
                  let width = table.enclosingScrollView?.contentView.frame.width,
                  abs(column.width - width) > 0.5
            else { return }
            column.width = width
        }

        /// The list is a sibling somewhere above, and lies exactly over this view. Other
        /// lists in the window do not: the sidebar's, or that of the screen before.
        private func nearestTable() -> NSTableView? {
            var ancestor = superview
            while let current = ancestor {
                if let table = table(in: current) { return table }
                ancestor = current.superview
            }
            return nil
        }

        private func table(in view: NSView) -> NSTableView? {
            if let table = view as? NSTableView {
                return isBehind(table) ? table : nil
            }
            for child in view.subviews {
                if let table = table(in: child) { return table }
            }
            return nil
        }

        private func isBehind(_ table: NSTableView) -> Bool {
            guard let list = table.enclosingScrollView else { return false }
            let place = list.convert(list.bounds, to: nil)
            let own = convert(bounds, to: nil)
            return abs(place.minX - own.minX) < 2 && abs(place.width - own.width) < 2
                && place.minY < own.maxY && place.maxY > own.minY
        }
    }

    func makeNSView(context _: Context) -> Finder {
        Finder()
    }

    func updateNSView(_ view: Finder, context _: Context) {
        view.apply()
    }
}
