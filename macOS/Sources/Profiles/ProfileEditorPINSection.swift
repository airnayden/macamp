// ProfileEditorPINSection — the optional profile-lock PIN controls in the editor.
//
// Pure UI over three bindings the parent owns: the draft `newPIN`, a
// `removeRequested` flag, and the current `hasExistingPIN` state. It never touches
// ``ProfileManaging`` itself — the parent's Save applies set/change/remove through
// the service, which is the sole PIN validator (this view only surfaces the
// resulting ``ProfilePINError`` inline). The parent omits this section entirely for
// Guest, so no PIN control ever renders for the PIN-ineligible built-in profile.
import DesignSystem
import Services
import SwiftUI

struct ProfileEditorPINSection: View {
    @Binding var newPIN: String
    @Binding var removeRequested: Bool
    let hasExistingPIN: Bool
    let pinError: ProfilePINError?

    var body: some View {
        NamedField(name: hasExistingPIN ? ProfileStrings.editorChangePIN : ProfileStrings.editorSectionPIN) {
            VStack(alignment: .leading, spacing: 9) {
                if hasExistingPIN { status }
                if !removeRequested {
                    GlassField(
                        name: Text(hasExistingPIN ? ProfileStrings.editorChangePIN : ProfileStrings.editorSetPIN),
                        text: $newPIN,
                        prompt: Text(hasExistingPIN ? ProfileStrings.editorPINStatusSet : ListenerStrings.noPIN),
                        isSecret: true,
                        identifier: "profiles.editor.pinField"
                    )
                    if let pinError {
                        SettingNotice(kind: .warning, text: Text(ProfileStrings.pinErrorMessage(for: pinError)))
                    } else {
                        SettingDetail(ProfileStrings.editorPINPrompt)
                    }
                }
            }
        }
    }

    private var status: some View {
        HStack(spacing: 10) {
            SettingDetail(removeRequested ? ProfileStrings.editorPINWillRemove : ProfileStrings.editorPINStatusSet)
            Spacer(minLength: 0)
            if removeRequested {
                MetalButton(ProfileStrings.editorKeepPIN) { removeRequested = false }
            } else {
                MetalButton(ProfileStrings.editorRemovePIN) {
                    removeRequested = true
                    newPIN = ""
                }
                .accessibilityIdentifier("profiles.editor.removePINButton")
            }
        }
    }
}
