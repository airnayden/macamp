// NightScene — the three times of night the MacAMP street is painted in.
import Foundation

/// The light in the MacAMP picture.
enum NightScene: String, CaseIterable {
    case dawn, sunset, night
}

/// What the listener picked for it: one of the three, or whatever the clock says.
enum TimeOfNight: String, CaseIterable {
    case dawn, sunset, night, clock

    /// - Parameter hour: `0...23`, only looked at when following the clock.
    func scene(hour: Int) -> NightScene {
        switch self {
        case .dawn: .dawn
        case .sunset: .sunset
        case .night: .night
        case .clock:
            switch hour {
            case 5 ..< 9: .dawn
            case 17 ..< 21: .sunset
            default: .night
            }
        }
    }
}
