// ProfileEditorView — a new listener, or changes to one: picture on the left, words and PIN
// on the right.
//
// Every mutation funnels through ``ProfileManaging`` (`environment.profileService`)
// — create/update/delete/setPIN/removePIN — never the repository directly. The
// optional profile lock is a PIN only: this file names no other credential in any
// identifier, string, or comment. Guest (id 1) is PIN-ineligible and undeletable,
// so its PIN section and delete control are absent (not merely disabled).
import DesignSystem
import Persistence
import Services
import SwiftUI

struct ProfileEditorView: View {
    /// `nil` for somebody new.
    let profile: ProfileRecord?

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dismiss) private var dismiss

    @State private var name: String
    @State private var lastName: String
    @State private var bio: String
    @State private var selectedPreset: ProfileAvatarPreset
    @State private var avatarImagePath: String?
    @State private var newPIN = ""
    @State private var removePINRequested = false
    @State private var nameError = false
    @State private var pinError: ProfilePINError?
    @State private var showDeleteConfirm = false

    init(profile: ProfileRecord? = nil) {
        self.profile = profile
        _name = State(initialValue: profile?.name ?? "")
        _lastName = State(initialValue: profile?.lastName ?? "")
        _bio = State(initialValue: profile?.bio ?? "")
        _selectedPreset = State(
            initialValue: ProfileAvatarPreset(id: profile?.avatarId ?? ProfileRecord.defaultAvatarID)
        )
        _avatarImagePath = State(initialValue: profile?.avatarImagePath)
    }

    var body: some View {
        MetalSheet(title: title, width: 600, identifier: "profiles.editor") {
            HStack(alignment: .top, spacing: 28) {
                ProfileEditorAvatarSection(
                    selectedPreset: $selectedPreset,
                    avatarImagePath: $avatarImagePath,
                    originalAvatarImagePath: profile?.avatarImagePath
                )
                VStack(alignment: .leading, spacing: 14) {
                    identity
                    if !isGuest {
                        SettingLine()
                        ProfileEditorPINSection(
                            newPIN: $newPIN,
                            removeRequested: $removePINRequested,
                            hasExistingPIN: hasExistingPIN,
                            pinError: pinError
                        )
                    }
                }
            }
        } keys: {
            keys
        }
        .onChange(of: name) { _, _ in nameError = false }
        .onChange(of: newPIN) { _, _ in pinError = nil }
        .alert(Text(ProfileStrings.editorDeleteConfirmTitle), isPresented: $showDeleteConfirm) {
            Button(String(localized: ProfileStrings.editorDeleteConfirmButton), role: .destructive) {
                performDelete()
            }
            Button(String(localized: ProfileStrings.editorCancel), role: .cancel) {}
        } message: {
            if let profile {
                Text(ProfileStrings.editorDeleteConfirmMessage(name: profile.name))
            }
        }
    }
}

// MARK: - Derived state

private extension ProfileEditorView {
    var isEditing: Bool {
        profile != nil
    }

    var isGuest: Bool {
        profile?.id == ProfileRecord.guestID
    }

    var hasExistingPIN: Bool {
        profile?.pinHash != nil
    }

    var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var canDelete: Bool {
        isEditing && !isGuest
    }
}

// MARK: - Parts

private extension ProfileEditorView {
    var title: LocalizedStringResource {
        guard let profile else { return ProfileStrings.editorCreateTitle }
        return ProfileStrings.overlayEditLabel(profileName: profile.shownName)
    }

    @ViewBuilder
    var identity: some View {
        HStack(alignment: .top, spacing: 12) {
            NamedField(name: ProfileStrings.editorNameLabel) {
                GlassField(
                    name: Text(ProfileStrings.editorNameLabel),
                    text: $name,
                    isFirst: true,
                    identifier: "profiles.editor.nameField"
                )
                if nameError {
                    SettingNotice(kind: .warning, text: Text(ProfileStrings.editorNameRequiredError))
                }
            }
            NamedField(name: ProfileStrings.editorLastNameLabel) {
                GlassField(
                    name: Text(ProfileStrings.editorLastNameLabel),
                    text: $lastName,
                    prompt: Text(ProfileStrings.editorLastNamePrompt),
                    identifier: "profiles.editor.lastNameField"
                )
            }
        }
        NamedField(name: ProfileStrings.editorBioLabel) {
            GlassField(
                name: Text(ProfileStrings.editorBioLabel),
                text: $bio,
                prompt: Text(ProfileStrings.editorLastNamePrompt),
                lines: 2,
                identifier: "profiles.editor.bioField"
            )
        }
    }

    @ViewBuilder
    var keys: some View {
        if canDelete {
            MetalButton(ProfileStrings.editorDelete) { showDeleteConfirm = true }
                .accessibilityIdentifier("profiles.editor.deleteButton")
            Spacer()
        }
        MetalButton(ProfileStrings.editorCancel, action: cancel)
            .keyboardShortcut(.cancelAction)
            .accessibilityIdentifier("profiles.editor.cancelButton")
        MetalButton(isEditing ? ProfileStrings.editorSave : ProfileStrings.editorCreate, isMain: true, action: save)
            .keyboardShortcut(.defaultAction)
            .accessibilityIdentifier("profiles.editor.saveButton")
    }
}

// MARK: - Mutations

private extension ProfileEditorView {
    func cancel() {
        dismiss()
    }

    func save() {
        let trimmed = trimmedName
        guard !trimmed.isEmpty else {
            nameError = true
            return
        }
        do {
            let id = try persistProfile(named: trimmed)
            try applyPINChange(profileId: id)
            cleanupReplacedAvatar()
            dismiss()
        } catch let ProfileServiceError.invalidPIN(error) {
            pinError = error
        } catch {}
    }

    func persistProfile(named trimmed: String) throws -> Int64? {
        if let profile {
            var target = profile
            target.name = trimmed
            target.lastName = normalized(lastName)
            target.bio = normalized(bio)
            target.avatarId = selectedPreset.rawValue
            target.avatarImagePath = avatarImagePath
            try environment.profileService.update(target)
            return target.id
        }
        let created = try environment.profileService.create(
            ProfileRecord(
                name: trimmed,
                lastName: normalized(lastName),
                bio: normalized(bio),
                avatarId: selectedPreset.rawValue,
                avatarImagePath: avatarImagePath
            )
        )
        return created.id
    }

    func applyPINChange(profileId: Int64?) throws {
        guard !isGuest, let profileId else { return }
        if removePINRequested {
            try environment.profileService.removePIN(profileId: profileId)
        } else if !newPIN.isEmpty {
            try environment.profileService.setPIN(profileId: profileId, pin: newPIN)
        }
    }

    func performDelete() {
        guard let id = profile?.id, id != ProfileRecord.guestID else { return }
        let removedAvatarPath = profile?.avatarImagePath
        try? environment.profileService.delete(id: id)
        if let removedAvatarPath {
            ProfileAvatarImageStore().remove(at: removedAvatarPath)
        }
        dismiss()
    }

    func cleanupReplacedAvatar() {
        guard let original = profile?.avatarImagePath, original != avatarImagePath else { return }
        ProfileAvatarImageStore().remove(at: original)
    }

    func normalized(_ value: String) -> String? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

#Preview("Create profile") {
    ProfileEditorView()
        .environment(AppEnvironment.preview())
        .designTokens(.standard)
}
