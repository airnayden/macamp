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
        MetalSheet(
            title: MacAMPStrings.playlistUnresolvedTitle,
            message: MacAMPStrings.playlistUnresolvedMessage,
            width: 480
        ) {
            VStack(alignment: .leading, spacing: 16) {
                entries
                addSection
                if addFailed || !model.failedAdditions.isEmpty {
                    HiFiNotice(text: Text(MacAMPStrings.playlistUnresolvedAddFailed), kind: .problem)
                }
            }
        } keys: {
            MetalButton(MacAMPStrings.playlistImportDone, isMain: model.addableFiles.isEmpty) { dismiss() }
                .keyboardShortcut(.defaultAction)
                .disabled(isAdding)
        }
        // Dismissing forgets the import, which an add still in flight would then
        // write back (and so raise the sheet again): finish the add first.
        .interactiveDismissDisabled(isAdding)
    }

    private var entries: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 7) {
                ForEach(model.unresolved, id: \.lineNumber) { entry in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(verbatim: "\(entry.lineNumber)")
                            .monospacedDigit()
                            .foregroundStyle(tokens.hifi.gold.dark.color)
                            .frame(minWidth: 28, alignment: .trailing)
                        Text(verbatim: entry.rawPath)
                            .foregroundStyle(tokens.hifi.text.dark.color)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .help(Text(verbatim: entry.rawPath))
                    }
                }
            }
            .font(.system(size: 13, weight: .medium))
            .padding(12)
        }
        .frame(height: 190)
        .onGlass()
    }

    /// The offer to add the files that are on this Mac, while there are any.
    @ViewBuilder
    private var addSection: some View {
        let fileCount = model.addableFiles.count
        if fileCount > 0 {
            VStack(alignment: .leading, spacing: 11) {
                Text(MacAMPStrings.playlistUnresolvedAddable(count: fileCount))
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(tokens.hifi.text.resolve(scheme))
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) {
                    MetalButton(MacAMPStrings.playlistUnresolvedAddFiles, isMain: true) { add(.files) }
                    MetalButton(MacAMPStrings.playlistUnresolvedAddFolders(count: model.addableFolders.count)) {
                        add(.folders)
                    }
                    .help(Text(MacAMPStrings.playlistUnresolvedAddFoldersHelp))
                    if isAdding {
                        ProgressView().controlSize(.small)
                        SettingDetail(MacAMPStrings.playlistUnresolvedAdding)
                    }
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
                environment.playlists.noteChange()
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
