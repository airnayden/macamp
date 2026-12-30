// RootTabView — the frame around every screen: the song that plays in a strip along the foot,
// and the four places to go, below it on a phone and in a panel on the left on an iPad.
//
// The screens are not in the system's `TabView`: its bar cannot stand below the strip, and it
// lays an opaque ground behind each screen where the artwork should be. A screen is built the
// first time it is opened and then kept, so its list stays where it was.
import DesignSystem
import Persistence
import SwiftUI

enum AppTab: String, CaseIterable, Identifiable, Hashable {
    case library, playlists, search, settings

    var id: String {
        rawValue
    }

    var label: LocalizedStringResource {
        switch self {
        case .library: MacAMPStrings.tabLibrary
        case .playlists: MacAMPStrings.tabPlaylists
        case .search: MacAMPStrings.tabSearch
        case .settings: MacAMPStrings.tabSettings
        }
    }

    var systemImage: String {
        switch self {
        case .library: "music.note"
        case .playlists: "recordingtape"
        case .search: "magnifyingglass"
        case .settings: "gearshape"
        }
    }
}

struct RootTabView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.horizontalSizeClass) private var width
    @Environment(\.verticalSizeClass) private var height

    @State private var tab = AppTab.library
    @State private var opened: Set<AppTab> = [.library]
    @State private var popSignals: [AppTab: Int] = [:]
    @State private var showsPlayer = false
    @State private var isTyping = false
    @State private var wantedAlbum: AlbumRecord?

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                if isWide { SidePanel(tab: tab, onPick: pick) }
                screens
            }
            if !isTyping { foot }
        }
        .task { await environment.favourites.load() }
        .fullScreenCover(isPresented: $showsPlayer) {
            PlayerScreen { album in
                showsPlayer = false
                wantedAlbum = album
                opened.insert(.library)
                tab = .library
            }
            .followsCoverColours()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            isTyping = true
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            isTyping = false
        }
    }

    private var isWide: Bool {
        width == .regular && height == .regular
    }

    private var screens: some View {
        ZStack {
            ForEach(AppTab.allCases) { place in
                if opened.contains(place) {
                    screen(place)
                        .opacity(place == tab ? 1 : 0)
                        .allowsHitTesting(place == tab)
                        .accessibilityHidden(place != tab)
                }
            }
        }
    }

    @ViewBuilder
    private func screen(_ place: AppTab) -> some View {
        let signal = popSignals[place, default: 0]
        switch place {
        case .library: LibraryScreen(popSignal: signal, wanted: $wantedAlbum)
        case .playlists: PlaylistsScreen(popSignal: signal)
        case .search: SearchScreen(popSignal: signal)
        case .settings: SettingsScreen(popSignal: signal)
        }
    }

    /// Lying on its side a phone has no height to spare: strip and tabs share one row.
    @ViewBuilder
    private var foot: some View {
        let isLow = height == .compact
        let layout = isLow ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
        layout {
            if environment.player.currentTrack != nil {
                SongStrip(isWide: isWide, isCovered: showsPlayer) { showsPlayer = true }
            }
            if !isWide { TabRow(tab: tab, isLow: isLow, onPick: pick) }
        }
        .background { MetalSurface().ignoresSafeArea() }
    }

    private func pick(_ place: AppTab) {
        if place == tab { popSignals[place, default: 0] += 1 }
        opened.insert(place)
        tab = place
    }
}

// MARK: - The four places

private struct TabRow: View {
    let tab: AppTab
    let isLow: Bool
    let onPick: (AppTab) -> Void

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases) { place in
                TabKey(place: place, isOn: place == tab) { onPick(place) }
            }
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: isLow ? 340 : .infinity)
        .frame(height: 54)
        .overlay(alignment: .top) {
            tokens.hifi.veil.resolve(scheme).opacity(0.1).frame(height: 1)
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isTabBar)
    }
}

private struct TabKey: View {
    let place: AppTab
    let isOn: Bool
    let action: () -> Void

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @Environment(\.coverGlow) private var glow

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: place.systemImage)
                    .font(.system(size: 20, weight: .medium))
                    .frame(height: 22)
                Text(place.label)
                    .font(.system(size: 11.5, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .foregroundStyle((isOn ? tokens.hifi.gold : tokens.hifi.textSoft).resolve(scheme))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(alignment: .bottom) {
                Capsule()
                    .fill(glow.tube(for: scheme).color)
                    .shadow(color: glow.high.color, radius: scheme == .dark ? 4 : 0)
                    .frame(width: 18, height: 2.5)
                    .opacity(isOn ? 1 : 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityIdentifier("tab.\(place.rawValue)")
    }
}

/// The same four on an iPad, under the name of the app.
private struct SidePanel: View {
    let tab: AppTab
    let onPick: (AppTab) -> Void

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(verbatim: "MacAMP")
                .headingWords(24)
                .foregroundStyle(tokens.hifi.gold.resolve(scheme))
                .padding(.horizontal, 12)
                .padding(.top, 14)
                .padding(.bottom, 18)
                .accessibilityAddTraits(.isHeader)
            ForEach(AppTab.allCases) { place in
                key(place)
            }
            Spacer()
        }
        .padding(.horizontal, 12)
        .frame(width: 216)
        .background { MetalSurface().ignoresSafeArea() }
        .accessibilityElement(children: .contain)
    }

    private func key(_ place: AppTab) -> some View {
        let isOn = place == tab
        return Button { onPick(place) } label: {
            HStack(spacing: 12) {
                Image(systemName: place.systemImage)
                    .font(.system(size: 18, weight: .medium))
                    .frame(width: 26)
                Text(place.label).words(16, .semibold)
                Spacer(minLength: 0)
            }
            .foregroundStyle((isOn ? tokens.hifi.gold : tokens.hifi.text).resolve(scheme))
            .padding(.horizontal, 12)
            .frame(minHeight: 48)
            .background {
                if isOn {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(tokens.hifi.veil.resolve(scheme).opacity(0.12))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityIdentifier("tab.\(place.rawValue)")
    }
}

#Preview {
    RootTabView()
        .environment(AppEnvironment.preview())
        .environment(AppSettings.preview)
}
