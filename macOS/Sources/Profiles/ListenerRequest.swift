// ListenerRequest — asking the "Who's listening?" screen for something other than a choice.
//
// Settings leads to one person: to switch to them or to change them. The screen does that
// itself, as it is the one place that asks for a PIN.
import Persistence

enum ListenerRequest {
    case choose(ProfileRecord)
    case edit(ProfileRecord)
    case add
}

extension NavigationModel {
    func askWhoIsListening(_ request: ListenerRequest? = nil) {
        listenerRequest = request
        showProfileOverlay = true
    }
}
