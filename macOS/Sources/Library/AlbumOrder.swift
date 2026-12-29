// AlbumOrder — how the Albums screen is sorted, kept between launches, and the menu that
// changes it.
import DesignSystem
import Persistence
import SwiftUI

extension AlbumBrowseOrder {
    enum Key: String, CaseIterable {
        case added, title, year
    }

    /// What was just imported is what a listener looks for first.
    static let newestFirst = AlbumBrowseOrder.added(.descending)

    init(_ key: Key, _ direction: SortDirection) {
        self = switch key {
        case .added: .added(direction)
        case .title: .title(direction)
        case .year: .year(direction)
        }
    }

    var key: Key {
        switch self {
        case .added: .added
        case .title: .title
        case .year: .year
        }
    }

    var direction: SortDirection {
        switch self {
        case let .added(direction), let .title(direction), let .year(direction): direction
        }
    }

    /// Titles start at A, dates and years with the newest.
    static func start(_ key: Key) -> AlbumBrowseOrder {
        AlbumBrowseOrder(key, key == .title ? .ascending : .descending)
    }

    /// How the order is written down: `added.descending`.
    var token: String {
        "\(key.rawValue).\(direction == .ascending ? "ascending" : "descending")"
    }

    /// `nil` for nothing, and for something a newer version of MacAMP wrote.
    init?(token: String?) {
        let parts = (token ?? "").split(separator: ".").map(String.init)
        guard parts.count == 2, let key = Key(rawValue: parts[0]),
              let direction = ["ascending": SortDirection.ascending, "descending": .descending][parts[1]]
        else { return nil }
        self.init(key, direction)
    }
}

struct AlbumSortMenu: View {
    @Binding var order: AlbumBrowseOrder

    var body: some View {
        Menu {
            Picker(selection: Binding(get: { order.key }, set: { order = .start($0) })) {
                Text(LibraryGridStrings.orderAdded).tag(AlbumBrowseOrder.Key.added)
                Text(LibraryGridStrings.orderName).tag(AlbumBrowseOrder.Key.title)
                Text(LibraryGridStrings.orderYear).tag(AlbumBrowseOrder.Key.year)
            } label: {
                EmptyView()
            }
            .pickerStyle(.inline)
            Picker(selection: Binding(get: { order.direction }, set: { order = .init(order.key, $0) })) {
                if order.key == .title {
                    Text(LibraryGridStrings.fromA).tag(SortDirection.ascending)
                    Text(LibraryGridStrings.fromZ).tag(SortDirection.descending)
                } else {
                    Text(LibraryGridStrings.newestFirst).tag(SortDirection.descending)
                    Text(LibraryGridStrings.oldestFirst).tag(SortDirection.ascending)
                }
            } label: {
                EmptyView()
            }
            .pickerStyle(.inline)
        } label: {
            Image(systemName: "arrow.up.arrow.down")
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(HiFiControlStyle(isIconOnly: true))
        .fixedSize()
        .pointingHandCursor()
        .help(Text(LibraryGridStrings.sortAlbums))
        .accessibilityLabel(Text(LibraryGridStrings.sortAlbums))
        .accessibilityIdentifier("library.sortAlbums")
    }
}
