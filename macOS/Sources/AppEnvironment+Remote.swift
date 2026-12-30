import Foundation

extension AppEnvironment {
    /// Opens the door for phones if the settings say so, and keeps it as they say.
    func connectRemote(settings: AppSettings) {
        let remote = RemoteAccessModel(settings: settings, environment: { [weak self] in self })
        self.remote = remote
        remote.connect()
    }
}
