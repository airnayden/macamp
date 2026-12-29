import DesignSystem
import SwiftUI
import ViewModels

/// One subfolder row: a disclosure chevron, a folder glyph, the name, and the
/// RECURSIVE track count beneath it.
///
/// The chevron is unconditional, unlike the sidebar tree's: the sidebar shows only
/// folders, so a folder with no subfolder can never open, while the outline also
/// shows FILES — and every folder `childFolders` reports holds at least one.
///
/// Deliberately NO context menu: Remove / Export JSON are library-root affordances
/// that the sidebar owns, and a subfolder is not a root.
struct FolderOutlineFolderRow: View {
    let folder: FolderOutlineFolder
    let onToggle: () -> Void
    let onOpen: () -> Void
    var endsList = false

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 0) {
            chevron
                .frame(width: SongColumns.checkWidth, alignment: .leading)
            Image(systemName: "folder.fill")
                .font(.system(size: 18))
                .foregroundStyle(tokens.hifi.gold.resolve(scheme))
                .frame(width: SongColumns.coverSize)
                .padding(.trailing, SongColumns.coverGap)
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(verbatim: folder.name)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(tokens.hifi.text.resolve(scheme))
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(verbatim: SongListStrings.count(folder.trackCount))
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
            }
            .rowShade(fade: endsList ? .below : .never)
            Spacer(minLength: SongColumns.edge)
        }
        .padding(.horizontal, SongColumns.edge)
        .frame(height: SongColumns.rowHeight)
        .background {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(tokens.hifi.veil.resolve(scheme).opacity(isHovered ? 0.07 : 0))
        }
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
        .onTapGesture(count: 2, perform: onOpen)
        .pointingHandCursor()
        .help(Text(FolderOutlineStrings.openFolder))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(verbatim: folder.name))
        .accessibilityIdentifier("library.folder.\(FolderSidebarViewModel.stableRootId(forPath: folder.path))")
    }

    private var disclosureLabel: LocalizedStringResource {
        folder.isExpanded ? FolderOutlineStrings.collapseFolder : FolderOutlineStrings.expandFolder
    }

    private var chevron: some View {
        Button(action: onToggle) {
            Image(systemName: folder.isExpanded ? "chevron.down" : "chevron.right")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                .frame(width: SongColumns.checkWidth, height: SongColumns.rowHeight, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
        .help(Text(disclosureLabel))
        .accessibilityLabel(Text(disclosureLabel))
    }
}
