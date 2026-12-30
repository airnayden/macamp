// ParametricEQPresetList — the saved parametric presets, with save and delete.
//
// A row whose stored filter bank could not be decoded is rendered with an
// "Unreadable" badge and KEEPS its delete button, rather than being hidden. That
// is a deliberate mirror of the store's shape: `ParametricEQPresetStoring.loadAll()`
// never decodes, so one corrupt row cannot empty the list — and a row the listener
// can see but not remove would be worse than one that simply vanished.
import DesignSystem
import SwiftUI
import ViewModels

struct ParametricEQPresetList: View {
    let model: ParametricEQViewModel

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    @State private var isNaming = false
    @State private var draftName = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            if isNaming { nameRow }
            if model.presets.isEmpty {
                SettingDetail(ParametricEQStrings.noPresets)
            } else {
                ForEach(model.presets) { row in
                    presetRow(row)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("eq.parametric.presets")
    }
}

private extension ParametricEQPresetList {
    var header: some View {
        HStack(spacing: 8) {
            Text(ParametricEQStrings.presets)
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(tokens.hifi.text.resolve(scheme))
            Spacer(minLength: 0)
            MetalButton(ParametricEQStrings.savePreset) {
                draftName = model.selectedPresetName ?? model.lastImportedProfileName ?? ""
                isNaming = true
            }
            .disabled(model.filters.isEmpty || isNaming)
            .accessibilityIdentifier("eq.parametric.savePreset")
        }
    }

    var nameRow: some View {
        HStack(spacing: 8) {
            GlassField(
                name: Text(ParametricEQStrings.savePresetPrompt),
                text: $draftName,
                prompt: Text(ParametricEQStrings.savePresetPrompt),
                isFirst: true,
                identifier: "eq.parametric.presetNameField",
                onSubmit: save
            )
            MetalButton(ParametricEQStrings.cancelButton) { isNaming = false }
            MetalButton(ParametricEQStrings.saveButton, isMain: true, action: save)
                .disabled(trimmedName.isEmpty)
        }
    }

    func presetRow(_ row: ParametricPresetRow) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: row.name)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(tokens.hifi.text.resolve(scheme))
                    .lineLimit(1)
                subtitle(row)
            }
            Spacer(minLength: 8)
            MetalButton(ParametricEQStrings.applyPreset) { model.applyPreset(named: row.name) }
                .disabled(!row.isReadable)
                .accessibilityIdentifier("eq.parametric.preset.apply.\(row.name)")
            GlyphButton("trash", ParametricEQStrings.deletePreset) { model.deletePreset(named: row.name) }
                .accessibilityIdentifier("eq.parametric.preset.delete.\(row.name)")
        }
    }

    @ViewBuilder
    func subtitle(_ row: ParametricPresetRow) -> some View {
        if row.isReadable {
            SettingDetail(ParametricEQStrings.presetSummary(
                filters: row.filterCount,
                preamp: row.preampDB.formatted(.number.precision(.fractionLength(0 ... 1)))
            ))
        } else {
            SettingNotice(kind: .warning, text: Text(ParametricEQStrings.presetUnreadableBadge))
                .accessibilityIdentifier("eq.parametric.preset.unreadable.\(row.name)")
        }
    }

    var trimmedName: String {
        draftName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func save() {
        let name = trimmedName
        guard !name.isEmpty else { return }
        model.savePreset(named: name)
        isNaming = false
    }
}
