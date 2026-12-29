// FolderReorderPolicy — the rule that makes a folder selection behave differently
// from every other library-browse mode.
//
// It is asked by the shell's browser view and lives here where `ViewModelTests` can
// pin it.
import Foundation
import Models

/// How the library browser treats a folder selection.
///
/// A folder is the only browse mode whose row order is *user-owned*: it comes from
/// the profile's `folderTrackOrder` rows rather than from a query's sort. That one
/// fact drives the rule below.
public enum FolderReorderPolicy {
    /// Whether a drag may reorder the current list.
    ///
    /// All-Tracks and genre-filtered windows are query-ordered and, in the genre
    /// case, show only a subset of the root — a drag there would persist positions
    /// that describe no folder's real order, so those drags must write nothing.
    /// A Name or Date-added sort closes the gate too: under those the row order
    /// comes from the query, so a drag would persist positions the next reload
    /// discards.
    public static func allowsReorder(
        filterRootPath: String?,
        isGenreFilterAll: Bool,
        filesSort: FolderFilesSort
    ) -> Bool {
        filterRootPath != nil && isGenreFilterAll && filesSort == .manual
    }

    /// The gate for a surface that has no sort control — manual order throughout.
    public static func allowsReorder(filterRootPath: String?, isGenreFilterAll: Bool) -> Bool {
        allowsReorder(filterRootPath: filterRootPath, isGenreFilterAll: isGenreFilterAll, filesSort: .manual)
    }
}
