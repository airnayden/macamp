// KaraokeButtonSpec — what each karaoke state says and does.
//
// The app has two karaoke buttons of different shapes: the round one in the full player
// and the square key in the player bar. This is the ONLY exhaustive switch over
// ``KaraokeButtonState``, so the two can never disagree about an icon, a tooltip or what
// a press does.
import Foundation
import SwiftUI
import ViewModels

struct KaraokeButtonSpec {
    /// - `ready`: the instrumental is cached, a press engages it at once.
    /// - `preparing`: it is being made; show how far that is.
    enum Lamp { case off, preparing, ready, active }

    let icon: String
    let lamp: Lamp
    var isEnabled = true
    let help: LocalizedStringResource
    let hint: LocalizedStringResource
    /// Asserted by the UI tests, one per state.
    let identifier: String
    let action: () -> Void

    /// Tells VoiceOver what the lamp tells the eye.
    var readyValue: Text {
        lamp == .ready ? Text(MacAMPStrings.karaokeReadyIndicatorAccessibilityLabel) : Text(verbatim: "")
    }
}

extension KaraokeButtonSpec {
    /// `nil` while karaoke is off in Settings, when there is no button at all.
    ///
    /// - Parameters:
    ///   - onToggle: turns the cached instrumental on or off.
    ///   - onRender: makes the instrumental for a song that has none yet.
    init?(state: KaraokeButtonState, onToggle: @escaping () -> Void, onRender: @escaping () -> Void) {
        switch state {
        case .hidden:
            return nil
        case let .disabled(reason):
            self.init(
                icon: "microphone",
                lamp: .off,
                isEnabled: false,
                help: reason.message,
                hint: reason.message,
                identifier: "player.karaokeButton.disabled",
                action: onToggle
            )
        case .preparing:
            self.init(
                icon: "microphone",
                lamp: .preparing,
                help: MacAMPStrings.karaokeHelp,
                hint: MacAMPStrings.karaokePreparingAccessibilityHint,
                identifier: "player.karaokeButton.preparing",
                action: onToggle
            )
        case .renderable:
            self.init(
                icon: "mic.badge.plus",
                lamp: .off,
                help: MacAMPStrings.karaokeRenderableHelp,
                hint: MacAMPStrings.karaokeRenderableAccessibilityHint,
                identifier: "player.karaokeButton.renderable",
                action: onRender
            )
        case .ready:
            self.init(
                icon: "microphone",
                lamp: .ready,
                help: MacAMPStrings.karaokeHelp,
                hint: MacAMPStrings.karaokeAccessibilityHint,
                identifier: "player.karaokeButton.ready",
                action: onToggle
            )
        case .active:
            self.init(
                icon: "microphone.slash",
                lamp: .active,
                help: MacAMPStrings.karaokeHelp,
                hint: MacAMPStrings.karaokeAccessibilityHint,
                identifier: "player.karaokeButton.active",
                action: onToggle
            )
        }
    }
}
