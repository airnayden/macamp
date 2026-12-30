// PhoneRemoteSettings — the page a phone controls MacAMP with: whether it is there, under
// which address, and for which phones.
import DesignSystem
import SwiftUI

struct PhoneRemoteSettings: View {
    @Environment(AppSettings.self) private var settings
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.foundSettings) private var found

    @State private var isAddingPhone = false

    var body: some View {
        @Bindable var settings = settings
        SettingSwitch(setting: .useRemote, isOn: $settings.remoteEnabled, identifier: "preferences.remote.toggle") {
            if settings.remoteEnabled, let remote = environment.remote {
                RemoteDoorSign(remote: remote)
            }
        }
        .onChange(of: settings.remoteEnabled) { _, isOn in
            // Without a phone there is only one thing to do next.
            if isOn, environment.remote?.phones.isEmpty == true { isAddingPhone = true }
        }
        .sheet(isPresented: $isAddingPhone) {
            if let remote = environment.remote {
                AddPhoneSheet(remote: remote)
                    .environment(environment)
            }
        }
        // Said here and not when the window disappears: that can come late, or after the next
        // one is open, and the code has to be worth nothing the moment the window closes.
        .onChange(of: isAddingPhone) { _, isOpen in
            if !isOpen { environment.remote?.stopAdding() }
        }
        .onChange(of: environment.remote?.newcomer) { _, phone in
            guard let phone, isAddingPhone else { return }
            environment.toast.show(text: String(localized: SettingsStrings.phoneAdded(phone.shownName)))
            isAddingPhone = false
        }
        .onDisappear { environment.remote?.stopAdding() }
        // The rest means nothing while it is off, but somebody who looks for it should find it.
        if settings.remoteEnabled || found != nil {
            PhonesSetting(isAdding: $isAddingPhone)
            SettingSwitch(.keepAwake, isOn: $settings.remoteKeepsAwake)
            SettingSwitch(setting: .awayFromHome, isOn: $settings.remoteUsesTailscale) {
                if settings.remoteEnabled, settings.remoteUsesTailscale, let remote = environment.remote {
                    TailscaleSign(remote: remote)
                }
            }
        }
    }
}

// MARK: - How it stands

/// The address on dark glass, or why there is none.
private struct RemoteDoorSign: View {
    let remote: RemoteAccessModel

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let address = isReady ? remote.addresses.typed(for: .home, port: remote.port) : nil
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 9) {
                        HiFiLamp(isOn: isReady, tint: tokens.hifi.lampReady.color)
                        Text(title)
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(tokens.hifi.text.resolve(scheme))
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("preferences.remote.status")
                    if let address {
                        Text(verbatim: address)
                            .font(tokens.display(15))
                            .foregroundStyle(tokens.hifi.gold.resolve(scheme))
                            .textSelection(.enabled)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("preferences.remote.address")
                    }
                }
                Spacer(minLength: 0)
                if let address {
                    MetalButton(SettingsStrings.copyAddress) {
                        SongCopy.put("http://\(address)")
                        environment.toast.show(text: String(localized: SettingsStrings.addressCopied))
                    }
                    .accessibilityIdentifier("preferences.remote.copy")
                }
            }
            if let detail { SettingDetail(detail) }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .hiFiCard(cornerRadius: 9)
    }

    private var isReady: Bool {
        remote.isRunning && remote.addresses.isOnNetwork
    }

    private var title: LocalizedStringResource {
        switch remote.status {
        case .stopped: SettingsStrings.remoteStarting
        case .running: remote.addresses.isOnNetwork ? SettingsStrings.remoteReady : SettingsStrings.remoteOffline
        case .portTaken: SettingsStrings.remotePortTaken
        case .failed: SettingsStrings.remoteFailed
        }
    }

    private var detail: LocalizedStringResource? {
        switch remote.status {
        case .stopped: nil
        case .running: remote.addresses.isOnNetwork ? SettingsStrings.remoteTrust : SettingsStrings.remoteOfflineDetail
        case .portTaken: SettingsStrings.remotePortTakenDetail
        case .failed: SettingsStrings.remoteFailedDetail
        }
    }
}

/// Whether the way in through Tailscale is there, too.
private struct TailscaleSign: View {
    let remote: RemoteAccessModel

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if let address = remote.addresses.typed(for: .away, port: remote.port) {
            Text(verbatim: address)
                .font(tokens.display(15))
                .foregroundStyle(tokens.hifi.gold.resolve(scheme))
                .textSelection(.enabled)
                .accessibilityIdentifier("preferences.remote.tailscale")
        } else {
            SettingNotice(kind: .warning, text: Text(SettingsStrings.awayNotRunning))
        }
    }
}

// MARK: - The phones

private struct PhonesSetting: View {
    @Binding var isAdding: Bool

    @Environment(AppSettings.self) private var settings
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        if settings.remoteEnabled, let remote = environment.remote {
            SettingRow(.phones) {
                EmptyView()
            } below: {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 9)], spacing: 9) {
                    ForEach(remote.phones) { phone in
                        PhoneCard(phone: phone, isConnected: remote.connected.contains(phone.id)) {
                            remote.remove(phone)
                            environment.toast.show(
                                text: String(localized: SettingsStrings.phoneRemoved(phone.shownName)), icon: "trash"
                            )
                        }
                    }
                    Button { isAdding = true } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "plus").font(.system(size: 12, weight: .semibold))
                            Text(SettingsStrings.addPhone)
                        }
                        .font(.system(size: 13, weight: .semibold))
                    }
                    .buttonStyle(HiFiKeyStyle(height: 48))
                    .pointingHandCursor()
                    .accessibilityIdentifier("preferences.remote.add")
                }
            }
        } else {
            SettingRow(.phones, state: Text(SettingsStrings.phonesOff)) { EmptyView() }
        }
    }
}

private struct PhoneCard: View {
    let phone: RemotePhone
    let isConnected: Bool
    let onRemove: () -> Void

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 11) {
            Image(systemName: phone.kind.symbol)
                .font(.system(size: 17))
                .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                .frame(width: 24)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: phone.shownName)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(tokens.hifi.text.resolve(scheme))
                state
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle((isConnected ? tokens.hifi.gold : tokens.hifi.textSoft).resolve(scheme))
            }
            .lineLimit(1)
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            GlyphButton("trash", SettingsStrings.removePhone(phone.shownName), action: onRemove)
                .accessibilityIdentifier("preferences.remote.remove")
        }
        .padding(.leading, 10)
        .padding(.trailing, 6)
        .frame(height: 48)
        .hiFiCard(cornerRadius: 8)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("preferences.remote.phone")
    }

    private var state: Text {
        if isConnected { return Text(SettingsStrings.phoneConnected) }
        let when = phone.lastUse.formatted(.relative(presentation: .named))
        return Text(SettingsStrings.phoneLastUsed(when))
    }
}

extension RemotePhone {
    /// `iPhone, Safari`, and `iPhone, Safari (2)` for the second one like it.
    var shownName: String {
        let name = [kind.name, browser].compactMap(\.self).joined(separator: ", ")
        return number > 1 ? "\(name) (\(number))" : name
    }
}

private extension RemotePhone.Kind {
    var name: String {
        switch self {
        case .iPhone: "iPhone"
        case .iPad: "iPad"
        case .mac: "Mac"
        case .android: String(localized: SettingsStrings.phoneAndroid)
        case .windows: String(localized: SettingsStrings.phoneWindows)
        case .linux: String(localized: SettingsStrings.phoneLinux)
        case .other: String(localized: SettingsStrings.phoneOther)
        }
    }

    var symbol: String {
        switch self {
        case .iPhone: "iphone"
        case .iPad: "ipad"
        case .android: "candybarphone"
        case .mac: "laptopcomputer"
        case .windows, .linux: "pc"
        case .other: "globe"
        }
    }
}
