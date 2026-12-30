// AppSettings+SongColumns — how the chosen columns reach and leave `UserDefaults`. Apart from
// `AppSettings.swift` because that file is at its length limit.
import Foundation

extension AppSettings {
    func persistSongColumns() {
        defaults.set(songColumns.map(\.rawValue).sorted(), forKey: AppSettingsKeys.songColumns)
    }

    /// An empty choice is a choice too; only a missing one means the standard columns.
    static func loadSongColumns(from defaults: UserDefaults) -> Set<SongColumn> {
        guard let names = defaults.stringArray(forKey: AppSettingsKeys.songColumns) else { return SongColumn.standard }
        return Set(names.compactMap(SongColumn.init))
    }
}
