// ListenerSettings — the people who use this MacAMP, and taking one of them to another Mac.
//
// Choosing or changing somebody happens on the "Who's listening?" screen, which also asks
// for their PIN; the cards here only lead there.
import DesignSystem
import Persistence
import Services
import SwiftUI

struct ListenerSettings: View {
    @Environment(AppSettings.self) private var settings
    @Environment(AppEnvironment.self) private var environment
    @Environment(NavigationModel.self) private var nav

    var body: some View {
        @Bindable var settings = settings
        SettingSwitch(
            .separateListeners,
            isOn: $settings.profilesEnabled,
            identifier: "preferences.profiles.toggle"
        )
        .onChange(of: settings.profilesEnabled) { _, isOn in
            environment.profileService.setEnabled(isOn)
            // With nobody but the guest there is only one thing to do next.
            if isOn, environment.profileService.profiles.allSatisfy(\.isGuest) { nav.askWhoIsListening(.add) }
        }
        if settings.profilesEnabled {
            PeopleSetting()
        } else {
            SettingRow(.people, state: Text(SettingsStrings.peopleOff)) { EmptyView() }
        }
        MoveListenerSetting()
    }
}

private struct PeopleSetting: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(NavigationModel.self) private var nav

    var body: some View {
        let service = environment.profileService
        SettingRow(.people) {
            EmptyView()
        } below: {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 200), spacing: 9)], spacing: 9) {
                ForEach(service.profiles, id: \.id) { profile in
                    PersonCard(
                        profile: profile,
                        isActive: profile.id == (service.activeProfile.id ?? ProfileRecord.guestID),
                        onChoose: { nav.askWhoIsListening(.choose(profile)) },
                        onEdit: { nav.askWhoIsListening(.edit(profile)) }
                    )
                }
                Button { nav.askWhoIsListening(.add) } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "plus").font(.system(size: 12, weight: .semibold))
                        Text(ProfileStrings.overlayCreate)
                    }
                    .font(.system(size: 13, weight: .semibold))
                }
                .buttonStyle(HiFiKeyStyle(height: 48))
                .pointingHandCursor()
                .accessibilityIdentifier("preferences.profiles.add")
            }
        }
    }
}

private struct PersonCard: View {
    let profile: ProfileRecord
    let isActive: Bool
    let onChoose: () -> Void
    let onEdit: () -> Void

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 0) {
            Button(action: onChoose) {
                HStack(spacing: 10) {
                    ProfileAvatarView(
                        preset: ProfileAvatarPreset(id: profile.avatarId), imagePath: profile.avatarImagePath, size: 32
                    )
                    .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(verbatim: profile.shownName)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(tokens.hifi.text.resolve(scheme))
                        if let state {
                            Text(state)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle((isActive ? tokens.hifi.gold : tokens.hifi.textSoft).resolve(scheme))
                        }
                    }
                    .lineLimit(1)
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .accessibilityIdentifier("preferences.profiles.person.\(profile.id ?? 0)")
            Button(action: onEdit) {
                Image(systemName: "pencil")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .help(Text(ProfileStrings.overlayEditLabel(profileName: profile.shownName)))
            .accessibilityLabel(Text(ProfileStrings.overlayEditLabel(profileName: profile.shownName)))
            .accessibilityIdentifier("preferences.profiles.edit.\(profile.id ?? 0)")
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
        .padding(.leading, 9)
        .padding(.trailing, 6)
        .frame(height: 48)
        .hiFiCard(cornerRadius: 8)
    }

    private var state: LocalizedStringResource? {
        if isActive { return SettingsStrings.listeningNow }
        return profile.asksForPIN ? SettingsStrings.asksForPIN : nil
    }
}

extension ProfileRecord {
    var isGuest: Bool {
        id == Self.guestID
    }

    /// The guest is called what a guest is called in the listener's language.
    var shownName: String {
        isGuest ? String(localized: ProfileStrings.guestName) : name
    }

    var asksForPIN: Bool {
        pinHash != nil && !isGuest
    }
}

// MARK: - To another Mac

/// Saves whoever is listening to a file, and reads somebody from one.
///
/// Reading takes two steps: the plays always go to a new listener, but settings and equalizer
/// presets belong to everybody on this Mac, so taking those over as well is asked for.
private struct MoveListenerSetting: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings

    @State private var pendingImportURL: URL?
    @State private var isArchiveBusy = false

    var body: some View {
        SettingRow(.moveListener) {
            HStack(spacing: 8) {
                MetalButton(SettingsStrings.exportListener, action: exportActiveProfile)
                    .accessibilityIdentifier("preferences.profiles.exportButton")
                MetalButton(SettingsStrings.importListener) {
                    pendingImportURL = ProfileArchivePanels.chooseImportFile()
                }
                .accessibilityIdentifier("preferences.profiles.importButton")
            }
            .disabled(isArchiveBusy)
        }
        .confirmationDialog(
            Text(ProfileArchiveStrings.importOptInTitle),
            isPresented: Binding(get: { pendingImportURL != nil }, set: { if !$0 { pendingImportURL = nil } }),
            titleVisibility: .visible
        ) {
            Button { performImport(applyingGlobals: true) } label: { Text(ProfileArchiveStrings.importEverything) }
            Button { performImport(applyingGlobals: false) } label: { Text(ProfileArchiveStrings.importStatsOnly) }
            Button(role: .cancel) { pendingImportURL = nil } label: { Text(ProfileArchiveStrings.importCancel) }
        } message: {
            Text(ProfileArchiveStrings.importOptInMessage)
        }
    }

    private func fullName(_ profile: ProfileRecord) -> String {
        [profile.shownName, profile.lastName ?? ""].filter { !$0.isEmpty }.joined(separator: " ")
    }
}

// MARK: - Export

private extension MoveListenerSetting {
    func exportActiveProfile() {
        let profile = environment.profileService.activeProfile
        guard let profileId = profile.id else { return }
        let suggested = ProfileArchiveExporter.suggestedFileName(for: fullName(profile))
        guard let destination = ProfileArchivePanels.chooseExportDestination(suggestedFileName: suggested) else {
            return
        }
        let exporter = ProfileArchiveExporter(environment.database)
        let snapshot = PortableSettings(settings)
        let toast = environment.toast
        isArchiveBusy = true
        Task {
            defer { isArchiveBusy = false }
            do {
                try await exporter.export(profileId: profileId, settings: snapshot, to: destination)
                toast.show(
                    text: String(localized: ProfileArchiveStrings.exportSucceeded),
                    icon: "checkmark.circle.fill"
                )
            } catch {
                toast.show(
                    text: String(localized: ProfileArchiveStrings.exportFailed),
                    icon: "exclamationmark.triangle"
                )
            }
        }
    }
}

// MARK: - Import

private extension MoveListenerSetting {
    func performImport(applyingGlobals: Bool) {
        guard let source = pendingImportURL else { return }
        pendingImportURL = nil
        let importer = ProfileArchiveImporter(environment.database)
        let suffix = String(localized: ProfileArchiveStrings.importedPresetSuffix)
        let profileService = environment.profileService
        let toast = environment.toast
        isArchiveBusy = true
        Task {
            defer { isArchiveBusy = false }
            do {
                let summary = try await importer.importArchive(
                    at: source,
                    applyingSettingsAndEQPresets: applyingGlobals,
                    importedPresetSuffix: suffix
                )
                profileService.reload()
                summary.settings?.apply(to: settings)
                toast.show(text: Self.importOutcomeText(summary), icon: "checkmark.circle.fill")
            } catch {
                toast.show(
                    text: String(localized: ProfileArchiveStrings.importFailed),
                    icon: "exclamationmark.triangle"
                )
            }
        }
    }

    /// Reports the unmatched-counter drop count when there is one, so a partially
    /// matched import never looks like a complete one.
    static func importOutcomeText(_ summary: ProfileArchiveImportSummary) -> String {
        guard summary.droppedTrackStates > 0 else {
            return String(localized: ProfileArchiveStrings.importSucceeded)
        }
        let resource = ProfileArchiveStrings.importSucceededWithDrops(count: summary.droppedTrackStates)
        return String(AttributedString(localized: resource).characters)
    }
}
