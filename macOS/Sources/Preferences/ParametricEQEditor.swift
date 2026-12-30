// ParametricEQEditor — the filters of the parametric equalizer, one row each.
//
// It holds NO equalizer logic. Every control writes through `ParametricEQViewModel`
// (add/remove/replace a band, set the trim, import a profile), which is the one
// thing that talks to the engine. The pre-amp in particular is pushed as part of
// the configuration and routed to the gain composer by the engine seam, so nothing
// here ever writes a gain.
//
// The graphic equalizer is not referenced anywhere in this file.
import AudioEngine
import DesignSystem
import SwiftUI
import UniformTypeIdentifiers
import ViewModels

struct ParametricEQEditor: View {
    let model: ParametricEQViewModel

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    @State private var isImporting = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            actionRow
            bandList
            preampRow
            if model.hasApproximatedShelfSlope {
                SettingDetail(ParametricEQStrings.shelfApproximated)
            }
            SettingLine()
            ParametricEQPresetList(model: model)
        }
        .fileImporter(
            isPresented: $isImporting,
            allowedContentTypes: [.plainText],
            allowsMultipleSelection: false
        ) { result in
            handleImport(result)
        }
        .alert(Text(ParametricEQStrings.importFailedTitle), isPresented: failureBinding) {
            Button { model.clearFailure() } label: {
                Text(ParametricEQStrings.dismissButton)
            }
        } message: {
            if let failure = model.lastFailure {
                Text(ParametricEQFailureCopy.message(for: failure))
            }
        }
        .task { model.loadPresets() }
    }
}

// MARK: - Rows

private extension ParametricEQEditor {
    var actionRow: some View {
        HStack(spacing: 8) {
            MetalButton(ParametricEQStrings.importProfile) { isImporting = true }
                .help(Text(ParametricEQStrings.importCaption))
                .accessibilityIdentifier("eq.parametric.import")
            MetalButton(ParametricEQStrings.addBand) { model.addFilter() }
                .disabled(!model.canAddFilter)
                .help(Text(ParametricEQStrings.capacityCaption))
                .accessibilityIdentifier("eq.parametric.addBand")
            Spacer(minLength: 0)
            MetalButton(ParametricEQStrings.reset) { model.reset() }
                .disabled(model.filters.isEmpty && model.preampDB == 0)
                .accessibilityIdentifier("eq.parametric.reset")
        }
    }

    @ViewBuilder
    var bandList: some View {
        if model.filters.isEmpty {
            SettingDetail(ParametricEQStrings.noBands)
        } else {
            VStack(alignment: .leading, spacing: 7) {
                columnHeader
                ForEach(Array(model.filters.enumerated()), id: \.offset) { index, filter in
                    ParametricBandRow(index: index, filter: filter, model: model)
                }
            }
            .accessibilityIdentifier("eq.parametric.bands")
        }
    }

    var columnHeader: some View {
        HStack(spacing: 8) {
            caption(ParametricEQStrings.bandType, width: ParametricBandMetrics.type)
            caption(ParametricEQStrings.frequency, width: ParametricBandMetrics.frequency)
            caption(ParametricEQStrings.gain, width: ParametricBandMetrics.gain)
            caption(ParametricEQStrings.qFactor, width: ParametricBandMetrics.qFactor)
            Spacer(minLength: 0)
        }
    }

    func caption(_ text: LocalizedStringResource, width: CGFloat) -> some View {
        Text(text)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
            .frame(width: width, alignment: .leading)
    }

    var preampRow: some View {
        HStack(spacing: 12) {
            SettingWords(title: ParametricEQStrings.preamp, detail: Text(ParametricEQStrings.preampCaption))
            Spacer(minLength: 0)
            NumberField(
                name: ParametricEQStrings.preamp,
                value: preampBinding,
                width: ParametricBandMetrics.gain,
                identifier: "eq.parametric.preamp"
            )
        }
    }
}

// MARK: - Bindings + actions

private extension ParametricEQEditor {
    var preampBinding: Binding<Double> {
        Binding(get: { model.preampDB }, set: { model.setPreamp($0) })
    }

    var failureBinding: Binding<Bool> {
        Binding(
            get: { model.lastFailure != nil },
            set: { if !$0 { model.clearFailure() } }
        )
    }

    /// A file chosen through the picker arrives security-scoped, so the read has to
    /// be bracketed — the same shape `ProfileEditorAvatarSection` uses.
    func handleImport(_ result: Result<[URL], Error>) {
        guard case let .success(urls) = result, let url = urls.first else { return }
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        model.importProfile(from: url)
    }
}

// MARK: - One band

enum ParametricBandMetrics {
    static let type: CGFloat = 132
    static let frequency: CGFloat = 104
    static let gain: CGFloat = 84
    static let qFactor: CGFloat = 78
}

/// A number to type, on black glass.
private struct NumberField: View {
    let name: LocalizedStringResource
    @Binding var value: Double
    let width: CGFloat
    let identifier: String

    @FocusState private var isFocused: Bool

    var body: some View {
        TextField(value: $value, format: .number) { Text(name) }
            .labelsHidden()
            .monospacedDigit()
            .focused($isFocused)
            .accessibilityIdentifier(identifier)
            .hiFiField(isFocused: isFocused, height: 34)
            .frame(width: width)
    }
}

private struct ParametricBandRow: View {
    let index: Int
    let filter: ParametricFilter
    let model: ParametricEQViewModel

    var body: some View {
        HStack(spacing: 8) {
            SettingMenu(label: ParametricEQStrings.bandType, selection: field(\.type), choices: [
                .init(.peaking, ParametricEQStrings.typePeaking),
                .init(.lowShelf, ParametricEQStrings.typeLowShelf),
                .init(.highShelf, ParametricEQStrings.typeHighShelf),
            ], identifier: "eq.parametric.band.\(index).type")
                .frame(width: ParametricBandMetrics.type, alignment: .leading)
            number(\.frequency, ParametricEQStrings.frequency, width: ParametricBandMetrics.frequency, "frequency")
            number(\.gainDB, ParametricEQStrings.gain, width: ParametricBandMetrics.gain, "gain")
            number(\.qFactor, ParametricEQStrings.qFactor, width: ParametricBandMetrics.qFactor, "q")
            Spacer(minLength: 0)
            GlyphButton("trash", ParametricEQStrings.removeBand) { model.removeFilter(at: index) }
                .accessibilityIdentifier("eq.parametric.band.\(index).remove")
        }
    }

    private func number(
        _ keyPath: WritableKeyPath<ParametricFilter, Double>,
        _ name: LocalizedStringResource,
        width: CGFloat,
        _ part: String
    ) -> some View {
        NumberField(
            name: name,
            value: field(keyPath),
            width: width,
            identifier: "eq.parametric.band.\(index).\(part)"
        )
    }

    /// Writes go through ``ParametricEQViewModel/setFilter(_:at:)`` rather than
    /// mutating an element in place, so every edit takes the one commit path that
    /// validates and pushes.
    private func field<Value>(_ keyPath: WritableKeyPath<ParametricFilter, Value>) -> Binding<Value> {
        Binding(
            get: { filter[keyPath: keyPath] },
            set: { newValue in
                var edited = filter
                edited[keyPath: keyPath] = newValue
                model.setFilter(edited, at: index)
            }
        )
    }
}
