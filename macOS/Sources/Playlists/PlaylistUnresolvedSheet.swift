// PlaylistUnresolvedSheet — the post-import summary of playlist entries that
// matched no library track, so an import never silently drops anything.
//
// When some of those entries name audio files that are on this Mac but were never
// added to the library, the sheet offers to add them: the files alone, or the
// folders they are in as library folders. Either way the import pipeline a
// drag-and-drop uses does the work (`LibraryFolderCoordinator.importDrop`), and
// ``PlaylistImportExportViewModel`` then puts each new track where the playlist
// file lists it. Everything shown comes from that model, so the sheet updates in
// place and dismisses itself (via `PlaylistsView`'s binding) once nothing is left.
import DesignSystem
import os
import Persistence
import SwiftUI
import ViewModels

struct PlaylistUnresolvedSheet: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dismiss) private var dismiss

    @State private var isAdding = false
    @State private var addFailed = false

    private var model: PlaylistImportExportViewModel {
        environment.playlistImportExport
    }

    var body: some View {
        VStack(alignment: .leading, spacing: tokens.spacing.medium) {
            Text(MacAMPStrings.playlistUnresolvedTitle)
                .font(tokens.typography.headline.font)
                .foregroundStyle(tokens.colors.textPrimary.resolve(scheme))
            Text(MacAMPStrings.playlistUnresolvedMessage)
                .font(tokens.typography.callout.font)
                .foregroundStyle(tokens.colors.textSecondary.resolve(scheme))
            List(model.unresolved, id: \.lineNumber, rowContent: row)
                .frame(minHeight: 180)
            addSection
            if addFailed || !model.failedAdditions.isEmpty {
                Text(MacAMPStrings.playlistUnresolvedAddFailed)
                    .font(tokens.typography.callout.font)
                    .foregroundStyle(tokens.colors.textSecondary.resolve(scheme))
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Spacer()
                Button { dismiss() } label: {
                    Text(MacAMPStrings.playlistImportDone)
                }
                .keyboardShortcut(.defaultAction)
                .disabled(isAdding)
                .pointingHandCursor()
            }
        }
        .padding(tokens.spacing.large)
        .frame(width: 440)
        // Dismissing forgets the import, which an add still in flight would then
        // write back (and so raise the sheet again): finish the add first.
        .interactiveDismissDisabled(isAdding)
    }

    private func row(_ entry: UnresolvedPlaylistEntry) -> some View {
        HStack(spacing: tokens.spacing.small) {
            Text(verbatim: "\(entry.lineNumber)")
                .font(tokens.typography.timecode.font)
                .monospacedDigit()
                .foregroundStyle(tokens.colors.textTertiary.resolve(scheme))
            Text(verbatim: entry.rawPath)
                .lineLimit(1)
                .truncationMode(.middle)
                .foregroundStyle(tokens.colors.textSecondary.resolve(scheme))
        }
    }

    /// The offer to add the files that are on this Mac, while there are any.
    @ViewBuilder
    private var addSection: some View {
        let fileCount = model.addableFiles.count
        if fileCount > 0 {
            VStack(alignment: .leading, spacing: tokens.spacing.small) {
                Text(MacAMPStrings.playlistUnresolvedAddable(count: fileCount))
                    .font(tokens.typography.callout.font)
                    .foregroundStyle(tokens.colors.textPrimary.resolve(scheme))
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: tokens.spacing.small) {
                    if isAdding {
                        ProgressView().controlSize(.small)
                        Text(MacAMPStrings.playlistUnresolvedAdding)
                            .font(tokens.typography.callout.font)
                            .foregroundStyle(tokens.colors.textSecondary.resolve(scheme))
                    }
                    Spacer()
                    Button { add(.folders) } label: {
                        Text(MacAMPStrings.playlistUnresolvedAddFolders(count: model.addableFolders.count))
                    }
                    .help(Text(MacAMPStrings.playlistUnresolvedAddFoldersHelp))
                    .pointingHandCursor()
                    Button { add(.files) } label: {
                        Text(MacAMPStrings.playlistUnresolvedAddFiles)
                    }
                    .pointingHandCursor()
                }
                .disabled(isAdding)
            }
        }
    }

    private func add(_ addition: LibraryAddition) {
        isAdding = true
        addFailed = false
        let library = environment.libraryFolders
        Task {
            defer { isAdding = false }
            do {
                let outcome = try await model.addUnresolvedToLibrary(addition) { plan in
                    await library.importDrop(plan)
                }
                try? await environment.playlists.loadInitialPlaylists()
                if let outcome, outcome.unresolved.isEmpty {
                    environment.toast.show(text: String(localized: MacAMPStrings.playlistAddedToLibrary))
                }
            } catch {
                Self.log.error("adding playlist files to the library failed: \(error, privacy: .public)")
                addFailed = true
            }
        }
    }

    private static let log = Logger(subsystem: "si.macamp.MacAMP", category: "playlist-import")
}
