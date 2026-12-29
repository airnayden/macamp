import Foundation

/// Reads a shipped source file so a converted call site cannot silently revert to
/// the stale computed chain while the behavioural fixtures still pass.
enum Source {
    static func text(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }
}
