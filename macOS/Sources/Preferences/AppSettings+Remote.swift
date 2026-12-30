// AppSettings+Remote — the phone remote. It ships off, and the ways out of the house with it.
import Foundation

extension AppSettings {
    var remoteEnabled: Bool {
        get { stored(\.remoteEnabled, AppSettingsKeys.remoteEnabled, shipped: false) }
        set { store(newValue, \.remoteEnabled, AppSettingsKeys.remoteEnabled) }
    }

    /// The Mac doesn't go to sleep by itself while music plays or a phone has the page open.
    var remoteKeepsAwake: Bool {
        get { stored(\.remoteKeepsAwake, AppSettingsKeys.remoteKeepsAwake, shipped: true) }
        set { store(newValue, \.remoteKeepsAwake, AppSettingsKeys.remoteKeepsAwake) }
    }

    /// Phones may come in through Tailscale, too.
    var remoteUsesTailscale: Bool {
        get { stored(\.remoteUsesTailscale, AppSettingsKeys.remoteUsesTailscale, shipped: false) }
        set { store(newValue, \.remoteUsesTailscale, AppSettingsKeys.remoteUsesTailscale) }
    }

    /// Not on the settings page: phones remember it, so changing it locks them all out. It is
    /// for a Mac on which another app insists on ours.
    var remotePort: Int {
        let port = defaults.integer(forKey: AppSettingsKeys.remotePort)
        return (1024 ... 65535).contains(port) ? port : RemoteServer.defaultPort
    }
}
