// IntelligenceConsentFrame — what every "is this all right?" sheet of the assistant is
// made of: who it is about, exactly what is handed over, what stays, and two keys.
//
// IT DISCLOSES; IT DOES NOT DECIDE. The sheets write nothing themselves. Accepting calls
// back into the model that owns the record, which checks it again at its own commit point.
import DesignSystem
import SwiftUI

/// One line of what is handed over, or of what can go wrong.
struct ConsentItem: Identifiable {
    enum Kind { case sent, risk }

    let text: LocalizedStringResource
    var kind = Kind.sent
    /// What the UI tests find the line by.
    var element: String?

    var id: String {
        text.key
    }
}

/// The words and the consequence of one of the two answers.
struct ConsentAnswer {
    let title: LocalizedStringResource
    let help: LocalizedStringResource
    let action: @MainActor () -> Void
}

struct IntelligenceConsentFrame<Extra: View>: View {
    let icon: String
    let title: LocalizedStringResource
    let lead: LocalizedStringResource
    let heading: LocalizedStringResource
    let items: [ConsentItem]
    let notes: [LocalizedStringResource]
    /// The start of every accessibility identifier in the sheet.
    let prefix: String
    let decline: ConsentAnswer
    let accept: ConsentAnswer
    /// A second matter that must not be read past as one more line of the list.
    @ViewBuilder var extra: Extra

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        MetalSheet(title: title, message: lead, width: 480, identifier: "\(prefix).sheet") {
            VStack(alignment: .leading, spacing: 14) {
                payload
                extra
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(notes, id: \.key) { SettingDetail($0) }
                }
            }
        } keys: {
            MetalButton(decline.title, action: decline.action)
                .keyboardShortcut(.cancelAction)
                .help(Text(decline.help))
                .accessibilityIdentifier("\(prefix).cancelButton")
            MetalButton(accept.title, isMain: true, action: accept.action)
                .keyboardShortcut(.defaultAction)
                .help(Text(accept.help))
                .accessibilityIdentifier("\(prefix).acceptButton")
        }
    }

    private var payload: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: icon)
                    .foregroundStyle(tokens.hifi.gold.resolve(scheme))
                    .accessibilityHidden(true)
                Text(heading)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(tokens.hifi.text.resolve(scheme))
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(items) { line($0) }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .hiFiCard(cornerRadius: 8)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("\(prefix).payload")
    }

    private func line(_ item: ConsentItem) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: item.kind == .sent ? "arrow.up.right" : "exclamationmark.triangle")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle((item.kind == .sent ? tokens.hifi.textSoft : tokens.hifi.gold).resolve(scheme))
                .frame(width: 14)
                .accessibilityHidden(true)
            Text(item.text)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(tokens.hifi.text.resolve(scheme))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("\(prefix).\(item.element ?? item.text.key)")
        }
    }
}

extension IntelligenceConsentFrame where Extra == EmptyView {
    init(
        icon: String,
        title: LocalizedStringResource,
        lead: LocalizedStringResource,
        heading: LocalizedStringResource,
        items: [ConsentItem],
        notes: [LocalizedStringResource],
        prefix: String,
        decline: ConsentAnswer,
        accept: ConsentAnswer
    ) {
        self.init(
            icon: icon, title: title, lead: lead, heading: heading, items: items, notes: notes,
            prefix: prefix, decline: decline, accept: accept
        ) { EmptyView() }
    }
}
