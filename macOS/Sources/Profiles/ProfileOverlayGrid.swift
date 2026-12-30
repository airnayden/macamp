// ProfileOverlayGrid — everybody who listens here, each in a dial of their own.
import DesignSystem
import Persistence
import SwiftUI

struct ProfileOverlayGrid: View {
    let profiles: [ProfileRecord]
    let activeProfileId: Int64
    let onSelect: (ProfileRecord) -> Void
    let onEdit: (ProfileRecord) -> Void
    let onCreate: () -> Void

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    private static let tileWidth: CGFloat = 148
    private static let inOneRow = 5

    var body: some View {
        let inRow = min(Self.inOneRow, profiles.count + 1)
        VStack(spacing: 22) {
            Text(ProfileStrings.overlayTitle)
                .font(.system(size: 30, weight: .semibold))
                .tracking(-0.5)
                .foregroundStyle(tokens.hifi.text.resolve(scheme))
                .accessibilityAddTraits(.isHeader)
            ScrollView {
                LazyVGrid(
                    columns: Array(repeating: GridItem(.fixed(Self.tileWidth), spacing: 0), count: inRow),
                    spacing: 22
                ) {
                    ForEach(profiles, id: \.id) { profile in
                        ListenerTile(
                            profile: profile,
                            isActive: profile.id == activeProfileId,
                            onSelect: { onSelect(profile) },
                            onEdit: { onEdit(profile) }
                        )
                    }
                    AddListenerTile(action: onCreate)
                }
                .padding(.top, 4)
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxHeight: 400)
            .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 15) {
                SettingLine()
                SettingDetail(ListenerStrings.footnote).multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, 26)
        .padding(.top, 24)
        .padding(.bottom, 18)
        // Never narrower than its line of words, however few people there are.
        .frame(width: max(CGFloat(inRow) * Self.tileWidth, 440) + 52)
        .metalCase()
    }
}

private struct ListenerTile: View {
    let profile: ProfileRecord
    let isActive: Bool
    let onSelect: () -> Void
    let onEdit: () -> Void

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @State private var isHovered = false

    var body: some View {
        VStack(spacing: 5) {
            Button(action: onSelect) {
                VStack(spacing: 9) {
                    AvatarDial(profile: profile, size: 116, isLit: isActive, isHovered: isHovered)
                        .overlay(alignment: .bottomTrailing) {
                            if profile.asksForPIN { lock }
                        }
                    Text(verbatim: profile.shownName)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(tokens.hifi.text.resolve(scheme))
                        .lineLimit(1)
                        .padding(.horizontal, 6)
                }
                .contentShape(Rectangle())
            }
            .onHover { isHovered = $0 }
            .accessibilityIdentifier("profiles.tile.\(profile.id ?? -1)")
            .accessibilityLabel(Text(verbatim: profile.shownName))
            .accessibilityValue(state.map { Text($0) } ?? Text(verbatim: ""))
            .accessibilityAddTraits(isActive ? .isSelected : [])
            HStack(spacing: 5) {
                if let state {
                    Text(state)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle((isActive ? tokens.hifi.gold : tokens.hifi.textSoft).resolve(scheme))
                        .lineLimit(1)
                        .accessibilityHidden(true)
                }
                editKey
            }
            .frame(height: 24)
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
    }

    private var editKey: some View {
        let name = ProfileStrings.overlayEditLabel(profileName: profile.shownName)
        return Button(action: onEdit) {
            Image(systemName: "pencil")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                .frame(width: 24, height: 24)
                .contentShape(Rectangle())
        }
        .help(Text(name))
        .accessibilityLabel(Text(name))
        .accessibilityIdentifier("profiles.tile.\(profile.id ?? -1).edit")
    }

    private var lock: some View {
        Image(systemName: "lock.fill")
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(tokens.hifi.gold.dark.color)
            .frame(width: 26, height: 26)
            .background(tokens.hifi.glass.color, in: Circle())
            .overlay { Circle().strokeBorder(.white.opacity(0.16), lineWidth: 1) }
            .padding(11)
            .accessibilityHidden(true)
    }

    private var state: LocalizedStringResource? {
        if isActive { return SettingsStrings.listeningNow }
        return profile.asksForPIN ? SettingsStrings.asksForPIN : nil
    }
}

private struct AddListenerTile: View {
    let action: () -> Void

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 9) {
                AvatarDial(size: 116, isHovered: isHovered) {
                    Image(systemName: "plus")
                        .font(.system(size: 21, weight: .medium))
                        .foregroundStyle(tokens.hifi.gold.dark.color)
                }
                Text(ProfileStrings.overlayCreate)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(tokens.hifi.text.resolve(scheme))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .padding(.horizontal, 6)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .pointingHandCursor()
        .frame(maxHeight: .infinity, alignment: .top)
        .accessibilityIdentifier("profiles.createTile")
        .accessibilityLabel(Text(ProfileStrings.overlayCreate))
    }
}
