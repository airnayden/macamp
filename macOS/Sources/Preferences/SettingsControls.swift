// SettingsControls — keys, menus and faders for the metal the settings and the sheets are
// made of.
import AppKit
import DesignSystem
import SwiftUI

/// A metal key with words on it, or the gold one: what most people came for.
struct MetalButton: View {
    let title: LocalizedStringResource
    let icon: String?
    let isMain: Bool
    let action: () -> Void

    init(
        _ title: LocalizedStringResource,
        icon: String? = nil,
        isMain: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.icon = icon
        self.isMain = isMain
        self.action = action
    }

    var body: some View {
        if isMain {
            key.buttonStyle(HiFiControlStyle(tone: .primary))
        } else {
            key.buttonStyle(HiFiKeyStyle(height: 32))
        }
    }

    private var key: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                if let icon { Image(systemName: icon).font(.system(size: 12, weight: .semibold)) }
                Text(title).lineLimit(1)
            }
            .font(.system(size: 13, weight: isMain ? .bold : .semibold))
            .padding(.horizontal, isMain ? 0 : 13)
        }
        .fixedSize()
        .pointingHandCursor()
    }
}

/// A small key with only a picture on it, such as the bin at the end of a row.
struct GlyphButton: View {
    let icon: String
    let name: LocalizedStringResource
    let action: () -> Void

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @State private var isHovered = false

    init(_ icon: String, _ name: LocalizedStringResource, action: @escaping () -> Void) {
        self.icon = icon
        self.name = name
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle((isHovered ? tokens.hifi.text : tokens.hifi.textSoft).resolve(scheme))
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .pointingHandCursor()
        .help(Text(name))
        .accessibilityLabel(Text(name))
    }
}

/// One of several, in a menu that shows the current one.
struct SettingMenu<Value: Hashable>: View {
    struct Choice: Identifiable {
        let value: Value
        let name: Text

        init(_ value: Value, _ name: LocalizedStringResource) {
            self.value = value
            self.name = Text(name)
        }

        init(_ value: Value, verbatim name: String) {
            self.value = value
            self.name = Text(verbatim: name)
        }

        var id: Value {
            value
        }
    }

    let label: LocalizedStringResource
    @Binding var selection: Value
    let choices: [Choice]
    let identifier: String

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let current = choices.first { $0.value == selection }?.name ?? Text(verbatim: "—")
        Menu {
            Picker(selection: $selection) {
                ForEach(choices) { choice in choice.name.tag(choice.value) }
            } label: {
                EmptyView()
            }
            .pickerStyle(.inline)
        } label: {
            HStack(spacing: 9) {
                current
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .frame(maxWidth: 210)
                    .fixedSize(horizontal: true, vertical: false)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                    .accessibilityHidden(true)
            }
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(HiFiControlStyle())
        .fixedSize()
        .pointingHandCursor()
        .accessibilityLabel(Text(label))
        .accessibilityValue(current)
        .accessibilityIdentifier(identifier)
    }
}

/// A fader with its name on the left and its value on the right.
struct SettingFader: View {
    let title: LocalizedStringResource
    let value: Binding<Double>
    let range: ClosedRange<Double>
    let step: Double
    let shown: LocalizedStringResource
    let identifier: String

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 12) {
            Text(title)
                .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                .frame(width: 130, alignment: .leading)
            HiFiFader(value: value, in: range, step: step, label: title, valueText: Text(shown))
                .accessibilityIdentifier(identifier)
            Text(shown)
                .monospacedDigit()
                .foregroundStyle(tokens.hifi.text.resolve(scheme))
                .frame(width: 64, alignment: .trailing)
                .accessibilityHidden(true)
        }
        .font(.system(size: 12.5, weight: .medium))
    }
}

// MARK: - Folders

/// Where something is on the disk.
struct SettingPath: View {
    let path: String
    let identifier: String

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "folder")
                .foregroundStyle(tokens.hifi.gold.resolve(scheme))
                .accessibilityHidden(true)
            Text(verbatim: path)
                .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                .lineLimit(1)
                .truncationMode(.middle)
                .textSelection(.enabled)
                .help(Text(verbatim: path))
                .accessibilityIdentifier(identifier)
        }
        .font(.system(size: 12.5, weight: .medium))
    }
}

@MainActor
enum FolderChooser {
    /// Asks for one folder; `nil` when the listener changed their mind.
    static func chosen() -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        return panel.runModal() == .OK ? panel.url : nil
    }
}
