// SettingsScreen — every setting, on a screen of the main window.
//
// The kinds of settings stand on the left, those of the chosen kind in a metal case beside
// them. "Find a setting" looks through all kinds at once and shows the rows it found
// together, each still under the name of its kind and working as it does there.
import DesignSystem
import SwiftUI

struct SettingsScreen: View {
    let section: SettingsSection

    @Environment(NavigationModel.self) private var nav
    @Environment(\.windowTier) private var tier

    @State private var text = ""

    private static let widest: CGFloat = 600

    var body: some View {
        let found = Setting.matching(text)
        VStack(spacing: 0) {
            ScreenHeader(title: String(localized: SidebarStrings.settings)) {
                HeaderFilterField(prompt: SettingsStrings.find, identifier: "settings.find", text: $text)
            } buttons: {
                DetourCloseButton()
            }
            HStack(alignment: .top, spacing: 16) {
                SettingsSectionList(chosen: found == nil ? section : nil) { section in
                    text = ""
                    nav.detour = .settings(section)
                }
                page(found)
            }
            .padding(.horizontal, ScreenMetrics.inset + (tier == .small ? 0 : 8))
        }
        .followsCoverColours()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("preferences.window")
    }

    private func page(_ found: Set<Setting>?) -> some View {
        ScrollViewReader { proxy in
            pageScroll(found)
                .task(id: nav.soughtSetting) {
                    guard let sought = nav.soughtSetting else { return }
                    text = ""
                    // The page has to be there before it can be scrolled.
                    await Task.yield()
                    proxy.scrollTo(sought, anchor: .center)
                    nav.soughtSetting = nil
                }
        }
    }

    private func pageScroll(_ found: Set<Setting>?) -> some View {
        ScrollView {
            Group {
                if let found, found.isEmpty {
                    HiFiNote(title: SettingsStrings.nothingFound, message: SettingsStrings.nothingFoundHint)
                        .padding(22)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .metalCase()
                        .accessibilityIdentifier("settings.nothingFound")
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(shown(found)) { section in
                            SettingsPage(section: section)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 16)
                    .padding(.bottom, 8)
                    .metalCase()
                }
            }
            .frame(maxWidth: Self.widest)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity, alignment: .leading)
            // Room for the shadow of the case, which the scroll view would cut off.
            .padding(.horizontal, 12)
            .padding(.top, 2)
        }
        .padding(.leading, -12)
        .scrollBounceBehavior(.basedOnSize)
        .environment(\.foundSettings, found)
        // Another kind starts at its top.
        .id(found == nil ? section.rawValue : "found")
        .accessibilityIdentifier("preferences.form")
    }

    private func shown(_ found: Set<Setting>?) -> [SettingsSection] {
        guard let found else { return [section] }
        let kinds = Set(found.map(\.section))
        return SettingsSection.allCases.filter(kinds.contains)
    }
}

/// The kinds of settings, on a card of dark glass.
private struct SettingsSectionList: View {
    /// `nil` while something is looked for, since what is found comes from all of them.
    let chosen: SettingsSection?
    let onChoose: (SettingsSection) -> Void

    @FocusState private var hasFocus: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(SettingsSection.allCases) { section in
                SectionButton(section: section, isChosen: section == chosen) { onChoose(section) }
            }
        }
        .padding(7)
        .frame(width: 142)
        .hiFiCard()
        .focusable()
        .focusEffectDisabled()
        .focused($hasFocus)
        .onKeyPress(.upArrow) { move(by: -1) }
        .onKeyPress(.downArrow) { move(by: 1) }
        .onAppear { DispatchQueue.main.async { hasFocus = true } }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(SettingsStrings.sections))
        .accessibilityIdentifier("preferences.sidebar")
    }

    private func move(by step: Int) -> KeyPress.Result {
        let all = SettingsSection.allCases
        guard let chosen, let index = all.firstIndex(of: chosen), all.indices.contains(index + step) else {
            return .handled
        }
        onChoose(all[index + step])
        return .handled
    }
}

private struct SectionButton: View {
    let section: SettingsSection
    let isChosen: Bool
    let action: () -> Void

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @State private var isHovered = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        Button(action: action) {
            Text(section.title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle((isChosen || isHovered ? tokens.hifi.text : tokens.hifi.textSoft).resolve(scheme))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .padding(.horizontal, 9)
                .frame(maxWidth: .infinity, minHeight: 27, alignment: .leading)
                .background(tokens.hifi.veil.resolve(scheme).opacity(isChosen ? 0.16 : isHovered ? 0.07 : 0), in: shape)
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .pointingHandCursor()
        .accessibilityAddTraits(isChosen ? .isSelected : [])
        .accessibilityIdentifier("preferences.section.\(section.rawValue)")
    }
}

/// The name of a kind and its settings.
private struct SettingsPage: View {
    let section: SettingsSection

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Text(section.title)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(tokens.hifi.text.resolve(scheme))
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("preferences.title")
        VStack(alignment: .leading, spacing: 0) { settings }
            // The line above the first row is there for no row at all.
            .mask { Rectangle().padding(.top, 1) }
            .padding(.bottom, 8)
    }

    @ViewBuilder
    private var settings: some View {
        switch section {
        case .general: GeneralSettings()
        case .look: LookSettings()
        case .library: LibrarySettings()
        case .playback: PlaybackSettings()
        case .downloads: DownloadsSettings()
        case .karaoke: KaraokeSettings()
        case .profiles: ListenerSettings()
        case .remote: PhoneRemoteSettings()
        case .intelligence: AssistantSettings()
        }
    }
}
