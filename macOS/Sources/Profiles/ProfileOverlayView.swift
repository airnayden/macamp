// ProfileOverlayView — "Who's listening?": the whole window shows the picture, and in front
// of it a metal case with everybody in it, or with the pad for somebody's PIN.
import DesignSystem
import Foundation
import Persistence
import Services
import SwiftUI

struct ProfileOverlayView: View {
    @Binding var isPresented: Bool

    @Environment(AppEnvironment.self) private var environment
    @Environment(NavigationModel.self) private var nav
    @Environment(\.designTokens) private var tokens
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var stage: ProfileOverlayStage = .grid
    @State private var editorRequest: EditorRequest?
    /// Settings asked for one person: once that is done, there is nothing left to choose.
    @State private var isErrand = false

    var body: some View {
        ZStack {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture(perform: stepBack)
            content
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .topTrailing) { closeButton }
        .overlay(alignment: .top) { WindowHandle().frame(height: 28).padding(.trailing, 120) }
        .followsCoverColours()
        .onExitCommand(perform: stepBack)
        .onAppear(perform: takeRequest)
        .sheet(item: $editorRequest, onDismiss: endErrand) { request in
            ProfileEditorView(profile: request.profile)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("profiles.overlay")
    }

    @ViewBuilder
    private var content: some View {
        switch stage {
        case .grid:
            ProfileOverlayGrid(
                profiles: environment.profileService.profiles,
                activeProfileId: environment.profileService.activeProfile.id ?? ProfileRecord.guestID,
                onSelect: select,
                onEdit: edit,
                onCreate: { editorRequest = EditorRequest(profile: nil) }
            )
            .transition(.opacity)
        case let .pinPrompt(profile, purpose):
            PINPromptView(
                profile: profile,
                onCancel: stepBack,
                onSubmit: { pin in handlePINSubmit(pin: pin, profile: profile, purpose: purpose) }
            )
            .transition(.opacity)
        }
    }

    private var closeButton: some View {
        HeaderButton(icon: "xmark", title: ProfileStrings.overlayClose, action: dismissOverlay)
            .padding(.top, 18)
            .padding(.trailing, 22)
            .accessibilityIdentifier("profiles.close")
    }
}

// MARK: - Actions

private extension ProfileOverlayView {
    func takeRequest() {
        guard let request = nav.listenerRequest else { return }
        nav.listenerRequest = nil
        isErrand = true
        switch request {
        case let .choose(profile): select(profile)
        case let .edit(profile): edit(profile)
        case .add: editorRequest = EditorRequest(profile: nil)
        }
    }

    func endErrand() {
        if isErrand { dismissOverlay() }
    }

    func select(_ profile: ProfileRecord) {
        guard let id = profile.id else { return }
        if profile.asksForPIN {
            show(.pinPrompt(profile: profile, purpose: .switchTo))
        } else {
            try? environment.profileService.switchTo(profileId: id, pin: nil)
            dismissOverlay()
        }
    }

    func edit(_ profile: ProfileRecord) {
        if profile.asksForPIN {
            show(.pinPrompt(profile: profile, purpose: .edit))
        } else {
            editorRequest = EditorRequest(profile: profile)
        }
    }

    func handlePINSubmit(pin: String, profile: ProfileRecord, purpose: PINPurpose) -> Bool {
        switch purpose {
        case .switchTo:
            do {
                try environment.profileService.switchTo(profileId: profile.id ?? 0, pin: pin)
                dismissOverlay()
                return true
            } catch {
                return false
            }
        case .edit:
            guard verifyPIN(pin, for: profile) else { return false }
            show(.grid)
            editorRequest = EditorRequest(profile: profile)
            return true
        }
    }

    func verifyPIN(_ pin: String, for profile: ProfileRecord) -> Bool {
        guard let hash = profile.pinHash,
              let saltString = profile.pinSalt,
              let salt = Data(base64Encoded: saltString)
        else { return false }
        return ProfilePIN.verify(pin: pin, hash: hash, salt: salt)
    }

    func stepBack() {
        if stage.isGrid || isErrand {
            dismissOverlay()
        } else {
            show(.grid)
        }
    }

    func show(_ next: ProfileOverlayStage) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: tokens.motion.quick)) { stage = next }
    }

    func dismissOverlay() {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: tokens.motion.standard)) {
            isPresented = false
        }
    }
}

// MARK: - Stage + editor request

private enum ProfileOverlayStage {
    case grid
    case pinPrompt(profile: ProfileRecord, purpose: PINPurpose)

    var isGrid: Bool {
        if case .grid = self { return true }
        return false
    }
}

private enum PINPurpose {
    case switchTo
    case edit
}

private struct EditorRequest: Identifiable {
    let id = UUID()
    let profile: ProfileRecord?
}
