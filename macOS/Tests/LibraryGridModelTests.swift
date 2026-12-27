import Foundation
@testable import MacAMP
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
        source.releaseNextPages()
        await paging.value

        #expect(model.items.map(\.name) == ["d4"])
        #expect(!model.isLoading)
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

/// Five rows behind the grid's paging contract. Pages after the first can be held in
/// flight; first pages always answer.
private final class GridSource: @unchecked Sendable {
    private let rows = ["a1", "b2", "a3", "d4", "a5"].enumerated().map {
        GridRow(id: Int64($0.offset + 1), name: $0.element)
    }

    private let lock = NSLock()
    private var held = 0
    private let gate = DispatchSemaphore(value: 1)

    var heldCount: Int {
        lock.withLock { held }
    }

    func holdNextPages() {
        gate.wait()
    }

    func releaseNextPages() {
        gate.signal()
    }

    func page(
        filter: String,
        order: SortDirection,
        after cursor: PageCursor<String>?,
        limit: Int
    ) -> Page<GridRow, String> {
        if cursor != nil {
            lock.withLock { held += 1 }
            gate.wait()
            gate.signal()
        }
        let ordered = order == .ascending ? rows : rows.reversed()
        let start = cursor.flatMap { cursor in ordered.firstIndex { $0.id == cursor.id } }.map { $0 + 1 } ?? 0
        let rest = ordered.dropFirst(start).filter { filter.isEmpty || $0.name.contains(filter) }
        let items = Array(rest.prefix(limit))
        guard rest.count > limit, let last = items.last else { return Page(items: items, nextCursor: nil) }
        return Page(items: items, nextCursor: PageCursor(key: last.name, id: last.id ?? 0))
    }
}
