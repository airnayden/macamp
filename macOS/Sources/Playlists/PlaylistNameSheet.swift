// PlaylistNameSheet — asks for the name of a playlist, for a new one and for one that gets
// another name.
//
// It hands back the trimmed name; while there is none the golden key is switched off, so an
// empty name can never be committed.
import DesignSystem
import SwiftUI

struct PlaylistNameSheet: View {
    let title: LocalizedStringResource
    let confirmLabel: LocalizedStringResource
    var initialName: String = ""
    let onCommit: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name = ""

    var body: some View {
        MetalSheet(title: title, width: 400) {
            GlassField(
                name: Text(MacAMPStrings.playlistsNamePlaceholder),
                text: $name,
                prompt: Text(MacAMPStrings.playlistsNamePlaceholder),
                isFirst: true,
                identifier: "playlistSheet.name",
                onSubmit: commit
            )
        } keys: {
            MetalButton(MacAMPStrings.playlistCancel) { dismiss() }
                .keyboardShortcut(.cancelAction)
            MetalButton(confirmLabel, isMain: true, action: commit)
                .keyboardShortcut(.defaultAction)
                .disabled(trimmedName.isEmpty)
                .accessibilityIdentifier("playlistSheet.commit")
        }
        .onAppear { name = initialName }
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func commit() {
        let value = trimmedName
        guard !value.isEmpty else { return }
        onCommit(value)
        dismiss()
    }
}

#Preview {
    PlaylistNameSheet(
        title: MacAMPStrings.playlistsNew,
        confirmLabel: MacAMPStrings.playlistsCreate
    ) { _ in }
        .designTokens(.standard)
}
