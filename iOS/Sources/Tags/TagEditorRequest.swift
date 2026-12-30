import Foundation
import Persistence

/// Asks for ``TagEditorSheet`` for some songs, shaped for `.sheet(item:)`.
struct TagEditorRequest: Identifiable {
    let id = UUID()
    let records: [TrackRecord]
    /// Look the missing details up online as soon as it opens ("Auto-fill Tags").
    var autoFill = false
}
