import Foundation
@testable import MacAMP
import Observation
import os
import Persistence
import Testing

/// Paging and filtering behind the Albums and Artists grids, over a five-row library
/// read two rows at a time.
@MainActor
@Suite("LibraryGridModelTests")
struct LibraryGridModelTests {
    @Test("the filter finds a row that was never loaded")
    func filterReachesPastTheLoadedPage() async {
        let model = makeModel()
        await model.loadInitial()
        #expect(model.items.map(\.name) == ["a1", "b2"])

        model.setFilter("d")
        #expect(model.items.count == 2, "tiles stay up until the answer lands")
        await settle { model.items.map(\.name) == ["d4"] }

        #expect(model.items.map(\.name) == ["d4"])
    }

    @Test("no match is an answer, and clearing brings the first page back")
    func noMatchThenClear() async {
        let model = makeModel()
        await model.loadInitial()

        model.setFilter("zzz")
        await settle { model.items.isEmpty }
        #expect(model.items.isEmpty)
        #expect(model.isFiltering)

        model.setFilter("")
        #expect(model.isFiltering, "still showing the unmatched term's answer")
        await settle { !model.isFiltering }
        #expect(model.items.map(\.name) == ["a1", "b2"])
    }

    @Test("a filtered list pages on, and so does the full one after clearing")
    func pagingFollowsTheFilter() async {
        let model = makeModel()
        await model.loadInitial()
        model.setFilter("a")
        await settle { model.items.map(\.name) == ["a1", "a3"] }
        await model.loadMore()
        #expect(model.items.map(\.name) == ["a1", "a3", "a5"])

        model.setFilter("")
        await settle { !model.isFiltering }
        await model.loadMore()
        await model.loadMore()
        #expect(model.items.map(\.name) == ["a1", "b2", "a3", "d4", "a5"])
    }

    @Test("a new order starts over from the top and pages on in that order")
    func orderReachesPastTheLoadedPage() async {
        let model = makeModel()
        await model.loadInitial()

        model.setOrder(.descending)
        #expect(model.items.map(\.name) == ["a1", "b2"], "tiles stay up until the answer lands")
        #expect(model.appliedOrder == .ascending)
        await settle { model.appliedOrder == .descending }
        #expect(model.items.map(\.name) == ["a5", "d4"])
        await model.loadMore()
        #expect(model.items.map(\.name) == ["a5", "d4", "a3", "b2"])
    }

    @Test("an order change while typing keeps the typed filter")
    func orderChangeKeepsAPendingFilter() async {
        let model = makeModel()
        await model.loadInitial()
        model.setFilter("a")
        model.setOrder(.descending)
        await settle { model.appliedOrder == .descending }
        #expect(model.items.map(\.name) == ["a5", "a3"])
    }

    @Test("a page still in flight when the filter changes is dropped")
    func stalePageIsDropped() async {
        let source = GridSource()
        let model = makeModel(source)
        await model.loadInitial()

        source.holdNextPages()
        let paging = Task { await model.loadMore() }
        await settle { source.heldCount == 1 }
        model.setFilter("d")
        await settle { model.items.map(\.name) == ["d4"] }
        source.release()
        await paging.value

        #expect(model.items.map(\.name) == ["d4"])
        #expect(!model.isLoading)
    }

    // MARK: - Refreshing

    @Test("a refresh fills an empty grid without going back to loading")
    func refreshShowsNewRows() async {
        let source = GridSource(rows: [])
        let model = makeModel(source)
        await model.loadInitial()
        #expect(model.items.isEmpty)

        source.append("a1")
        let sawLoading = OSAllocatedUnfairLock(initialState: false)
        withObservationTracking { _ = model.isLoading } onChange: {
            sawLoading.withLock { $0 = true }
        }
        source.holdFirstPages()
        let refresh = Task { await model.refresh() }
        await settle { source.heldCount == 1 }
        #expect(!model.isLoading)
        #expect(!sawLoading.withLock { $0 })
        source.release()
        await refresh.value

        #expect(model.items.map(\.name) == ["a1"])
    }

    @Test("a refresh keeps every loaded page, the filter and the order")
    func refreshKeepsThePlace() async {
        let source = GridSource()
        let model = makeModel(source)
        await model.loadInitial()
        await model.loadMore()
        #expect(model.items.map(\.name) == ["a1", "b2", "a3", "d4"])
        await model.refresh()
        #expect(model.items.map(\.name) == ["a1", "b2", "a3", "d4"])
        await model.loadMore()
        #expect(model.items.map(\.name) == ["a1", "b2", "a3", "d4", "a5"])

        model.setFilter("a")
        model.setOrder(.descending)
        await settle { model.appliedOrder == .descending }
        source.append("a6")
        await model.refresh()
        #expect(model.items.map(\.name) == ["a6", "a5"])
        #expect(model.isFiltering)
    }

    @Test("rows added below a last tile already on screen are paged in")
    func refreshPagesOnFromTheVisibleEnd() async throws {
        let source = GridSource(rows: ["a1", "b2"])
        let model = makeModel(source)
        await model.loadInitial()
        try model.loadMoreIfLast(#require(model.items.last))

        source.append("a3")
        await model.refresh()
        #expect(model.items.map(\.name) == ["a1", "b2", "a3"])
    }

    @Test("a page in flight when the library changes is not lost")
    func refreshIncludesThePageInFlight() async {
        let source = GridSource()
        let model = makeModel(source)
        await model.loadInitial()

        source.holdNextPages()
        let paging = Task { await model.loadMore() }
        await settle { source.heldCount == 1 }
        await model.refresh()
        source.release()
        await paging.value

        #expect(model.items.map(\.name) == ["a1", "b2", "a3", "d4"])
        #expect(!model.isLoading)
    }

    @Test("refreshes that arrive during one become a single further pass")
    func refreshesCoalesce() async {
        let source = GridSource(rows: ["a1"])
        let model = makeModel(source)
        await model.loadInitial()

        source.holdFirstPages()
        let refresh = Task { await model.refresh() }
        await settle { source.heldCount == 1 }
        await model.refresh()
        await model.refresh()
        source.append("b2")
        source.release()
        await refresh.value

        #expect(model.items.map(\.name) == ["a1", "b2"])
        #expect(source.firstPageCount == 3, "the initial load, the held refresh and one more")
    }

    // MARK: - Fixtures

    private func makeModel(_ source: GridSource = GridSource()) -> LibraryGridModel<GridRow, SortDirection> {
        LibraryGridModel(order: .ascending, pageSize: 2, debounce: .milliseconds(20)) { query, cursor, limit in
            source.page(filter: query.filter, order: query.order, after: cursor, limit: limit)
        }
    }

    private func settle(_ condition: () -> Bool) async {
        let deadline = ContinuousClock.now + .seconds(5)
        while !condition(), ContinuousClock.now < deadline {
            try? await Task.sleep(for: .milliseconds(5))
        }
    }
}

private struct GridRow: Identifiable {
    let id: Int64?
    let name: String
}

/// Rows behind the grid's paging contract. Either first pages or later ones can be held in
/// flight.
private final class GridSource: @unchecked Sendable {
    private enum Held { case none, firstPages, nextPages }

    private let condition = NSCondition()
    private var rows: [GridRow] = []
    private var holding = Held.none
    private var held = 0
    private var firstPages = 0

    init(rows names: [String] = ["a1", "b2", "a3", "d4", "a5"]) {
        names.forEach(append)
    }

    /// Pages held so far.
    var heldCount: Int {
        condition.withLock { held }
    }

    var firstPageCount: Int {
        condition.withLock { firstPages }
    }

    func append(_ name: String) {
        condition.withLock { rows.append(GridRow(id: Int64(rows.count + 1), name: name)) }
    }

    func holdFirstPages() {
        condition.withLock { holding = .firstPages }
    }

    func holdNextPages() {
        condition.withLock { holding = .nextPages }
    }

    func release() {
        condition.withLock {
            holding = .none
            condition.broadcast()
        }
    }

    func page(
        filter: String,
        order: SortDirection,
        after cursor: PageCursor<String>?,
        limit: Int
    ) -> Page<GridRow, String> {
        condition.lock()
        defer { condition.unlock() }
        // Read before waiting: what a held page answers is already out of date.
        let ordered = order == .ascending ? rows : rows.reversed()
        let kind = cursor == nil ? Held.firstPages : .nextPages
        if kind == .firstPages { firstPages += 1 }
        if holding == kind {
            held += 1
            while holding == kind {
                condition.wait()
            }
        }
        let start = cursor.flatMap { cursor in ordered.firstIndex { $0.id == cursor.id } }.map { $0 + 1 } ?? 0
        let rest = ordered.dropFirst(start).filter { filter.isEmpty || $0.name.contains(filter) }
        let items = Array(rest.prefix(limit))
        guard rest.count > limit, let last = items.last else { return Page(items: items, nextCursor: nil) }
        return Page(items: items, nextCursor: PageCursor(key: last.name, id: last.id ?? 0))
    }
}
