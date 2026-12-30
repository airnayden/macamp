// IntegrityReportSheet — the file-verification report.
//
// Read-only end to end: it decodes the selected files and says what it found.
// Nothing is written — not a tag, not a database row, not a settings key — so
// unlike ``ReplayGainWriteSheet`` there is no confirm step to stand between the
// listener and their files, and the pass starts as soon as the sheet appears.
//
// The pass is driven by this sheet's own `.task`, which is also what bounds it:
// dismissing the sheet cancels that task, the run loop stops at the next file,
// and every row already produced is simply discarded with the view. The awaits
// inside ``IntegrityReportViewModel/run()`` never occupy the main actor, so the
// progress bar below keeps moving while a 40-minute FLAC decodes.
import DesignSystem
import SwiftUI
import ViewModels

/// A pending verification, shaped for `.sheet(item:)`.
struct IntegrityReportRequest: Identifiable {
    let id = UUID()
    let targets: [IntegrityCheckTarget]
}

/// Verifies a selection and reports what each file's checksum and spectrum show.
struct IntegrityReportSheet: View {
    let targets: [IntegrityCheckTarget]

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dismiss) private var dismiss

    @State private var model: IntegrityReportViewModel?

    var body: some View {
        MetalSheet(title: IntegrityStrings.sheetTitle, width: 560, identifier: "integrity.reportSheet") {
            VStack(alignment: .leading, spacing: 14) {
                status
                reportList
                SettingDetail(IntegrityStrings.caveat)
            }
        } keys: {
            if let model, model.isRunning {
                MetalButton(IntegrityStrings.stop) { model.cancel() }
                    .help(Text(IntegrityStrings.stopHelp))
                    .accessibilityIdentifier("integrity.report.stop")
            }
            MetalButton(IntegrityStrings.done, isMain: true) { dismiss() }
                .keyboardShortcut(.defaultAction)
                .accessibilityIdentifier("integrity.report.done")
        }
        .task { await verify() }
    }
}

// MARK: - Progress and summary

private extension IntegrityReportSheet {
    @ViewBuilder
    var status: some View {
        if let model {
            VStack(alignment: .leading, spacing: 7) {
                if model.isRunning {
                    HStack(spacing: 12) {
                        SegmentBar(fraction: model.progressFraction, height: 8)
                            .accessibilityElement()
                            .accessibilityLabel(Text(IntegrityStrings.progress(
                                completed: model.completedCount, total: model.totalCount
                            )))
                            .accessibilityIdentifier("integrity.report.progress")
                        Text(IntegrityStrings.progress(completed: model.completedCount, total: model.totalCount))
                            .font(.system(size: 12.5, weight: .medium).monospacedDigit())
                            .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                            .fixedSize()
                    }
                    currentTitle(model)
                } else {
                    Text(Self.summary(checked: model.rows.count, concerns: model.concernCount))
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(tokens.hifi.text.resolve(scheme))
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("integrity.report.summary")
                }
            }
        }
    }

    /// The file being decoded right now. Selected as a `Text` value rather than
    /// behind an `if` so the row keeps its identity — and its height — for the
    /// whole pass, instead of the layout jumping on every file boundary.
    func currentTitle(_ model: IntegrityReportViewModel) -> some View {
        SettingDetail(Text(verbatim: model.currentTitle ?? " ")).lineLimit(1)
    }

    static func summary(checked: Int, concerns: Int) -> LocalizedStringResource {
        concerns == 0
            ? IntegrityStrings.summaryClean(checked)
            : IntegrityStrings.summaryConcerns(checked: checked, concerns: concerns)
    }
}

// MARK: - Rows

private extension IntegrityReportSheet {
    var reportList: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                let rows = model?.rows ?? []
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                    if index > 0 {
                        Rectangle().fill(tokens.hifi.veil.dark.color.opacity(0.1)).frame(height: 1)
                    }
                    IntegrityReportRowView(row: row)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 4)
        }
        .frame(height: 300)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .onGlass()
        .accessibilityIdentifier("integrity.report.list")
    }
}

// MARK: - The run

private extension IntegrityReportSheet {
    /// Builds the run on first appearance and drives it.
    ///
    /// `run()` refuses re-entry, so a second `.task` firing (a re-appearance that
    /// keeps the same view identity) resumes nothing and repeats nothing.
    func verify() async {
        let report = model ?? IntegrityReportViewModel(
            targets: targets,
            verifier: environment.integrity.verifier,
            spectral: environment.integrity.spectral
        )
        model = report
        await report.run()
    }
}
