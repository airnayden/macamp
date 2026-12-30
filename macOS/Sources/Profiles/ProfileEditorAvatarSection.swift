// ProfileEditorAvatarSection — a listener's picture: the chosen one in a dial, the twelve
// that come with MacAMP, and a photo of one's own.
//
// `avatarImagePath == nil` renders the selected `avatarId` preset; a non-nil path
// renders the custom image the shell copied into Application Support. Picking any
// preset CLEARS the custom image; importing a photo OVERRIDES the preset. This view
// owns the this-session file churn (deleting an orphaned re-import); the parent's
// Save cleans up the profile's ORIGINAL image when it changes. All image work goes
// through DesignSystem's AppKit-free ``ProfileAvatarImage`` / ``ProfileAvatarImageStore``.
import DesignSystem
import Persistence
import SwiftUI
import UniformTypeIdentifiers

struct ProfileEditorAvatarSection: View {
    @Binding var selectedPreset: ProfileAvatarPreset
    @Binding var avatarImagePath: String?
    /// The profile's image path when the editor opened — the ONE path this view must
    /// never delete (the parent's Save owns replacing it). `nil` in create mode.
    let originalAvatarImagePath: String?

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    @State private var isImportingPhoto = false

    private let store = ProfileAvatarImageStore()

    var body: some View {
        VStack(spacing: 18) {
            AvatarDial(size: 122, isLit: true) {
                ProfileAvatarView(preset: selectedPreset, imagePath: avatarImagePath, size: 122 * 0.7)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(
                avatarImagePath == nil ? selectedPreset.accessibilityLabel : ProfileStrings.editorCustomPhotoTile
            ))
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(36), spacing: 8), count: 4), spacing: 8) {
                ForEach(ProfileAvatarPreset.allCases, content: tile)
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text(ProfileStrings.editorAvatarPickerLabel))
            MetalButton(ListenerStrings.photo, icon: "photo") { isImportingPhoto = true }
                .accessibilityIdentifier("profiles.editor.choosePhotoButton")
                .fileImporter(
                    isPresented: $isImportingPhoto,
                    allowedContentTypes: [.image],
                    allowsMultipleSelection: false
                ) { result in
                    handleImport(result)
                }
        }
        .frame(width: 176)
    }

    private func tile(_ preset: ProfileAvatarPreset) -> some View {
        let isSelected = avatarImagePath == nil && preset == selectedPreset
        return Button {
            selectedPreset = preset
            setAvatarImagePath(nil)
        } label: {
            ProfileAvatarView(preset: preset, size: 28)
                .padding(4)
                .overlay {
                    if isSelected { Circle().strokeBorder(tokens.hifi.gold.resolve(scheme), lineWidth: 2) }
                }
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
        .accessibilityIdentifier("profiles.editor.avatarTile.\(preset.rawValue)")
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

// MARK: - Import + this-session cleanup

private extension ProfileEditorAvatarSection {
    func handleImport(_ result: Result<[URL], Error>) {
        guard case let .success(urls) = result, let url = urls.first else { return }
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        do {
            let path = try store.importImage(from: url)
            setAvatarImagePath(path)
        } catch {
            environment.toast.show(
                text: String(localized: ProfileStrings.editorPhotoImportFailed),
                icon: "exclamationmark.triangle"
            )
        }
    }

    /// Sets the custom-image path, deleting a now-orphaned THIS-SESSION import first
    /// (never the profile's original — the parent's Save handles replacing that).
    func setAvatarImagePath(_ newValue: String?) {
        if let current = avatarImagePath,
           current != originalAvatarImagePath,
           current != newValue
        {
            store.remove(at: current)
        }
        avatarImagePath = newValue
    }
}
