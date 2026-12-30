// TagEditorSheet — editing what is written in the files of one song or of several.
//
// Cover on the left, words on the right. It edits the nine scalar tag fields plus embedded
// artwork, says so where the selected songs disagree, and writes only the fields that were
// changed; those carry a golden dot. When NONE of the files can be written the sheet says so
// and everything in it is switched off.
//
// DATA the listener owns (the field text) uses `Text(verbatim:)` only where rendered as a
// label. Artwork is decoded to a `CGImage` via ImageIO (``AlbumArtImage``, no `NSImage`);
// a new one comes from an AppKit open panel (``TagArtworkPanel``) or is dropped on the old.
import CoreGraphics
import DesignSystem
import Persistence
import SwiftUI
import ViewModels

/// The tag-editor sheet for one or more tracks.
struct TagEditorSheet: View {
    let records: [TrackRecord]

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dismiss) private var dismiss
    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    @State private var model: TagEditorViewModel?
    @State private var showsResultAlert = false

    private static let coverSide: CGFloat = 148

    var body: some View {
        MetalSheet(
            title: Text(records.count > 1
                ? MacAMPStrings.tagsEditorTitleMulti(records.count)
                : MacAMPStrings.tagsEditorTitleSingle),
            message: records.count == 1 ? Text(verbatim: records[0].displayTitle) : nil,
            width: 640,
            identifier: "tags.title"
        ) {
            if let model {
                form(model)
            } else {
                ProgressView().controlSize(.small).frame(maxWidth: .infinity, minHeight: 300)
            }
        } keys: {
            keys
        }
        .task { await start() }
        .alert(Text(MacAMPStrings.tagsResultTitle), isPresented: $showsResultAlert) {
            Button { dismiss() } label: { Text(MacAMPStrings.tagsResultDismiss) }
        } message: {
            resultSummary
        }
    }

    private var resultSummary: Text {
        guard let model else { return Text(verbatim: "") }
        let failed = model.results.filter(\.isFailure).count
        let succeeded = model.results.count - failed
        return Text(MacAMPStrings.tagsResultMessage(succeeded: succeeded, failed: failed))
    }
}

// MARK: - Keys

private extension TagEditorSheet {
    @ViewBuilder
    var keys: some View {
        if records.count == 1, let model {
            MetalButton(MacAMPStrings.tagsAutoFill, icon: "magnifyingglass") { Task { await performAutoFill() } }
                .disabled(model.isReadOnly || model.isAutoFilling)
                .help(Text(MacAMPStrings.tagsAutoFillHelp))
                .accessibilityIdentifier("tags.autoFill")
            if model.isAutoFilling { ProgressView().controlSize(.small) }
        }
        Spacer(minLength: 0)
        if model?.phase == .saving { ProgressView().controlSize(.small) }
        MetalButton(MacAMPStrings.tagsCancel) { dismiss() }
            .keyboardShortcut(.cancelAction)
            .accessibilityIdentifier("tags.cancel")
        MetalButton(saveTitle, isMain: true) { Task { await performSave() } }
            .keyboardShortcut(.defaultAction)
            .disabled(model?.canSave != true)
            .accessibilityIdentifier("tags.save")
    }

    /// Says how much would be written, and only "Save" while that is nothing.
    var saveTitle: LocalizedStringResource {
        let count = model?.form.changeCount ?? 0
        return count == 0 ? MacAMPStrings.tagsSave : MacAMPStrings.tagsSaveChanges(count)
    }
}

// MARK: - Fields

private extension TagEditorSheet {
    func form(_ model: TagEditorViewModel) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            if model.isReadOnly {
                HiFiNotice(text: Text(MacAMPStrings.tagsReadOnlyMessage), kind: .problem)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("tags.readOnly")
            }
            HStack(alignment: .top, spacing: 32) {
                cover(model)
                fields(model)
            }
            .disabled(model.isReadOnly || model.phase == .saving)
        }
    }

    func fields(_ model: TagEditorViewModel) -> some View {
        VStack(spacing: 13) {
            field(model, .title, MacAMPStrings.tagsFieldTitle)
            HStack(spacing: 12) {
                field(model, .artist, MacAMPStrings.tagsFieldArtist)
                field(model, .album, MacAMPStrings.tagsFieldAlbum)
            }
            HStack(spacing: 12) {
                field(model, .albumArtist, MacAMPStrings.tagsFieldAlbumArtist)
                field(model, .genre, MacAMPStrings.tagsFieldGenre)
            }
            field(model, .composer, MacAMPStrings.tagsFieldComposer)
            HStack(spacing: 12) {
                field(model, .year, MacAMPStrings.tagsFieldYear)
                field(model, .trackNumber, MacAMPStrings.tagsFieldTrackNumber)
                field(model, .discNumber, MacAMPStrings.tagsFieldDiscNumber)
            }
        }
    }

    func field(_ model: TagEditorViewModel, _ field: TagField, _ name: LocalizedStringResource) -> some View {
        let state = model.form.fields[field]
        return NamedField(name: name, isMarked: state?.isDirty == true) {
            GlassField(
                name: Text(name),
                text: Binding(
                    get: { model.form.fields[field]?.text ?? "" },
                    set: { if $0 != model.form.fields[field]?.text ?? "" { model.setField(field, to: $0) } }
                ),
                prompt: state?.isMixed == true ? Text(MacAMPStrings.tagsMultipleValues) : nil,
                isFirst: field == .title && records.count == 1,
                identifier: "tags.field.\(field)"
            )
        }
    }
}

// MARK: - Cover

private extension TagEditorSheet {
    func cover(_ model: TagEditorViewModel) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            picture(model)
                .dropDestination(for: URL.self) { urls, _ in handleArtworkDrop(urls, model: model) }
            MetalButton(MacAMPStrings.tagsArtworkReplace) { replaceFromPanel(model) }
                .accessibilityIdentifier("tags.artwork.choose")
            if model.artworkPreview != nil || model.isBatch {
                LinkButton(title: MacAMPStrings.tagsArtworkRemove) { model.removeArtwork() }
                    .accessibilityIdentifier("tags.artwork.remove")
            }
            SettingDetail(Text(model.isBatch ? MacAMPStrings.tagsArtworkBatchNote : MacAMPStrings.tagsArtworkDropHint))
        }
        .frame(width: Self.coverSide, alignment: .leading)
    }

    @ViewBuilder
    func picture(_ model: TagEditorViewModel) -> some View {
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        Group {
            if let image = model.artworkPreview {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                Image(systemName: "music.note")
                    .font(.system(size: 34, weight: .medium))
                    .foregroundStyle(tokens.hifi.textSoft.dark.color.opacity(0.7))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .onGlass()
                    .accessibilityLabel(Text(MacAMPStrings.tagsArtworkNone))
            }
        }
        .frame(width: Self.coverSide, height: Self.coverSide)
        .clipShape(shape)
        .overlay(alignment: .topTrailing) {
            if model.form.artwork != .unchanged { ChangedDot().padding(8) }
        }
        .contentShape(shape)
    }

    func replaceFromPanel(_ model: TagEditorViewModel) {
        guard let data = TagArtworkPanel.chooseImageData(), ArtworkMIME.isImage(data) else { return }
        model.replaceArtwork(data: data, mimeType: ArtworkMIME.sniff(data))
    }

    /// Reads the first dropped image file (Finder provides file URLs) and replaces
    /// the artwork. Bounded read of a small cover file on the main actor.
    func handleArtworkDrop(_ urls: [URL], model: TagEditorViewModel) -> Bool {
        guard !model.isReadOnly else { return false }
        for url in urls {
            guard let data = try? Data(contentsOf: url), ArtworkMIME.isImage(data) else { continue }
            model.replaceArtwork(data: data, mimeType: ArtworkMIME.sniff(data))
            return true
        }
        return false
    }
}

// MARK: - Lifecycle

private extension TagEditorSheet {
    func start() async {
        if model == nil {
            model = TagEditorViewModel(
                records: records,
                database: environment.database,
                metadataFetcher: environment.metadataFetcher
            )
        }
        await model?.load()
    }

    func performSave() async {
        guard let model else { return }
        await model.save()
        if model.results.contains(where: \.isFailure) {
            showsResultAlert = true
        } else {
            dismiss()
        }
    }

    func performAutoFill() async {
        guard let model else { return }
        let matched = await model.autoFill()
        if !matched {
            environment.toast.show(
                text: String(localized: MacAMPStrings.tagsAutoFillNoMatch),
                icon: "magnifyingglass"
            )
        }
    }
}

// MARK: - Previews (pure model self-check + editor)

#if DEBUG
    #Preview("Tag model self-check") {
        List(TagFormSelfCheck.run(), id: \.name) { outcome in
            HStack {
                Image(systemName: outcome.passed ? "checkmark.circle.fill" : "xmark.octagon.fill")
                    .foregroundStyle(outcome.passed ? Color.green : Color.red)
                Text(verbatim: outcome.name)
                Spacer()
                Text(verbatim: outcome.passed ? "PASS" : "FAIL")
                    .fontWeight(.semibold)
            }
        }
        .frame(width: 420, height: 260)
    }

    #Preview("Tag editor") {
        TagEditorSheet(records: [TrackRecord(filePath: "/music/song.flac")])
            .environment(AppEnvironment.preview())
            .designTokens(.standard)
    }
#endif
