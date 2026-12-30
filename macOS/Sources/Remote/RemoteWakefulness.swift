// RemoteWakefulness — keeps MacAMP, and when asked the whole Mac, from dozing off while
// somebody in another room relies on it.
import Foundation

@MainActor
final class RemoteWakefulness {
    /// Keeps macOS from slowing MacAMP down when its window is out of sight, so a phone gets
    /// its answer at once.
    private var app: (any NSObjectProtocol)?
    /// Keeps the Mac from going to sleep by itself. Closing the lid still sends it there, and
    /// so does the Apple menu.
    private var mac: (any NSObjectProtocol)?

    private(set) var keepsMacAwake = false

    func update(isServing: Bool, keepsMacAwake: Bool) {
        self.keepsMacAwake = keepsMacAwake
        set(&app, isServing, [.userInitiatedAllowingIdleSystemSleep], "The phone remote is on")
        set(&mac, keepsMacAwake, [.idleSystemSleepDisabled], "A phone uses MacAMP on this Mac")
    }

    private func set(
        _ activity: inout (any NSObjectProtocol)?,
        _ isOn: Bool,
        _ options: ProcessInfo.ActivityOptions,
        _ reason: String
    ) {
        if isOn {
            if activity == nil { activity = ProcessInfo.processInfo.beginActivity(options: options, reason: reason) }
        } else if let current = activity {
            ProcessInfo.processInfo.endActivity(current)
            activity = nil
        }
    }
}
