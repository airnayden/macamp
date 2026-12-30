// AppEnvironment+ParametricEqualizer — keeps the filters for headphones from one launch to
// the next.
//
// Whoever imported a profile for their headphones expects to hear it until they switch it
// off. The filters go through the model at launch, so the engine, the Sound screen and the
// signal path all learn of them the usual way.
import Foundation
import ViewModels

extension AppEnvironment {
    /// Puts back the filters that were in use last, then keeps every change to them.
    func connectParametricEqualizer(defaults: UserDefaults = .standard) {
        parametricEqualizer.remember(in: defaults)
    }
}

extension ParametricEQViewModel {
    /// Restores before it listens, so that a launch writes nothing back. A stored value that
    /// cannot be read counts as none.
    func remember(in defaults: UserDefaults) {
        let key = AppSettingsKeys.parametricEqualizer
        if let stored = defaults.data(forKey: key),
           let state = try? JSONDecoder().decode(ParametricEQState.self, from: stored)
        {
            restore(state)
        }
        stateDidChange = { state in
            guard let data = try? JSONEncoder().encode(state) else { return }
            defaults.set(data, forKey: key)
        }
    }
}
