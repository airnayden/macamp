// IntelligenceExternalAccessSetting — the switch, the port, and the honest status.
//
// ── THE STATUS ROW IS THE FEATURE ────────────────────────────────────────────
//
// The port never silently moves, so the row has to be able to say "that port is
// taken". `MCPServerStatus` is that sentence as a value; every case is rendered,
// and `.failed` additionally shows the underlying reason verbatim rather than
// flattening four outcomes into "something went wrong".
import DesignSystem
import SwiftUI

/// Whether other AI apps on this Mac may ask MacAMP about the library. Everything about it
/// is in a sheet, as most people never need it.
struct IntelligenceExternalAccessSetting: View {
    let settings: AppSettings

    @Environment(AppEnvironment.self) private var environment
    @State private var isOpen = false

    var body: some View {
        let status = environment.externalAccess.status
        SettingRow(.otherApps, state: settings.externalAccessEnabled ? Text(status.message) : nil) {
            MetalButton(SettingsStrings.setUp) { isOpen = true }
                .accessibilityIdentifier("intelligence.externalAccess.setUp")
        }
        .sheet(isPresented: $isOpen) { ExternalAccessSheet(settings: settings, status: status) }
    }
}

private struct ExternalAccessSheet: View {
    @Bindable var settings: AppSettings
    let status: MCPServerStatus

    @State private var disclosure: ExternalAccessDisclosure?
    @State private var portText = ""

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        MetalSheet(
            title: SettingsStrings.otherApps,
            message: SettingsStrings.otherAppsDetail,
            width: 480,
            identifier: "intelligence.externalAccess.sheet"
        ) {
            VStack(alignment: .leading, spacing: 14) {
                grant(
                    PreferencesStrings.externalAccessToggle,
                    PreferencesStrings.externalAccessReviewCaption,
                    isOn: mayRead,
                    element: "toggle"
                )
                // Nested under the first rather than hidden: a switch that vanishes cannot be
                // found again, and somebody deciding whether to allow the first half deserves
                // to see what the second looks like.
                grant(
                    PreferencesStrings.externalAccessControlToggle,
                    settings.externalAccessEnabled
                        ? PreferencesStrings.externalAccessControlCaption
                        : PreferencesStrings.externalAccessControlNeedsAccess,
                    isOn: $settings.externalAccessControlEnabled,
                    element: "controlToggle"
                )
                .disabled(!settings.externalAccessEnabled)
                SettingLine()
                port
                address
                state
            }
        } keys: {
            MetalButton(PreferencesStrings.intelligenceConnectorSignInDone, isMain: true) {
                commitPort()
                dismiss()
            }
            .keyboardShortcut(.cancelAction)
            .accessibilityIdentifier("intelligence.externalAccess.done")
        }
        .onAppear { portText = String(settings.externalAccessPort) }
        .sheet(item: $disclosure) { disclosure in
            IntelligenceExternalAccessConsentSheet(
                disclosure: disclosure,
                onAccept: {
                    settings.recordExternalAccessConsent()
                    settings.externalAccessEnabled = true
                },
                onDecline: {}
            )
        }
    }
}

// MARK: - The two switches

private extension ExternalAccessSheet {
    func grant(
        _ title: LocalizedStringResource,
        _ detail: LocalizedStringResource,
        isOn: Binding<Bool>,
        element: String
    ) -> some View {
        BesideOrBelow {
            SettingWords(title: title, detail: Text(detail))
            Toggle(isOn: isOn) { Text(title) }
                .toggleStyle(HiFiSwitchStyle())
                .pointingHandCursor()
                .accessibilityIdentifier("intelligence.externalAccess.\(element)")
        }
    }

    /// Switching ON with no consent on file OFFERS the disclosure and writes
    /// nothing; the sheet's accept handler is the only thing that flips the stored
    /// switch. Switching OFF is unconditional and immediate.
    var mayRead: Binding<Bool> {
        Binding(
            get: { settings.externalAccessEnabled },
            set: { isOn in
                commitPort()
                guard isOn else {
                    settings.externalAccessEnabled = false
                    return
                }
                guard settings.hasExternalAccessConsent else {
                    disclosure = ExternalAccessDisclosure(port: settings.externalAccessPort)
                    return
                }
                settings.externalAccessEnabled = true
            }
        )
    }
}

// MARK: - Where it answers

private extension ExternalAccessSheet {
    var port: some View {
        BesideOrBelow {
            SettingWords(
                title: PreferencesStrings.externalAccessPortLabel,
                detail: Text(PreferencesStrings.externalAccessPortCaption)
            )
            GlassField(
                name: Text(PreferencesStrings.externalAccessPortLabel),
                text: $portText,
                identifier: "intelligence.externalAccess.port",
                onSubmit: commitPort
            )
            .monospacedDigit()
            .frame(width: 96)
        }
    }

    /// The one string a listener has to copy into a client. Rendered verbatim
    /// because it is an address, not copy — and selectable for the same reason.
    var address: some View {
        SettingFact(title: PreferencesStrings.externalAccessAddressLabel) {
            Text(verbatim: "http://127.0.0.1:\(settings.externalAccessPort)/mcp")
                .textSelection(.enabled)
                .accessibilityIdentifier("intelligence.externalAccess.address")
        }
    }

    var state: some View {
        VStack(alignment: .leading, spacing: 5) {
            ConnectorStatusLine(
                text: status.message, state: status.lineState, identifier: "intelligence.externalAccess.status"
            )
            if case let .failed(reason) = status {
                SettingDetail(Text(verbatim: reason))
                    .accessibilityIdentifier("intelligence.externalAccess.failureReason")
            }
        }
    }

    /// An out-of-range or non-numeric entry REVERTS rather than being coerced: a
    /// port the listener did not type is a port no client will be told about.
    func commitPort() {
        guard let port = Int(portText.trimmingCharacters(in: .whitespaces)), (1 ... 65535).contains(port) else {
            portText = String(settings.externalAccessPort)
            return
        }
        settings.externalAccessPort = port
    }
}

private extension MCPServerStatus {
    var message: LocalizedStringResource {
        switch self {
        case .stopped: PreferencesStrings.externalAccessStatusStopped
        case let .running(port): PreferencesStrings.externalAccessStatusRunning(port: port)
        case let .portUnavailable(port): PreferencesStrings.externalAccessStatusPortBusy(port: port)
        case .failed: PreferencesStrings.externalAccessStatusFailed
        }
    }

    var lineState: ConnectorStatusLine.State {
        switch self {
        case .running: .ready
        case .stopped: .unknown
        case .portUnavailable, .failed: .failed
        }
    }
}
