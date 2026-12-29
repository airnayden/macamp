// DownloadsQueueRows — the cards of downloads that are running, waiting, or failed.
//
// Each running download has a model object of its own (`DownloadRowLeaf`), and only the
// small views that read its progress are drawn again when that moves: not the card around
// them, and no other card. `DownloadsRowInvalidationTests` counts it.
import DesignSystem
import Foundation
import Persistence
import Services
import SwiftUI
import ViewModels

enum DownloadCard {
    static let height: CGFloat = 62
    static let edge: CGFloat = 16
}

/// One running download.
struct DownloadsActiveRow: View {
    let leaf: DownloadRowLeaf
    /// Counted from 0 among the running ones; the waiting ones are counted by themselves.
    let position: Int
    let isPaused: Bool
    let onCancel: () -> Void

    static let height: CGFloat = 88

    @Environment(\.downloadsRowBodyProbe) private var bodyProbe

    var body: some View {
        // Does nothing in the app; a test counts through it how often a card is drawn.
        _ = bodyProbe?(.row, leaf.id)
        return VStack(spacing: 11) {
            HStack(spacing: 14) {
                DownloadsRowLabel(
                    title: leaf.title,
                    uploader: leaf.uploader,
                    thumbnailURL: leaf.thumbnailURL,
                    accessibilityID: "downloads.queue.activeRow.\(position)"
                )
                DownloadPhase(leaf: leaf, isPaused: isPaused)
                CardButton(
                    icon: "xmark",
                    label: MacAMPStrings.downloadsQueueCancel,
                    identifier: "downloads.queue.activeRow.\(position).cancelButton",
                    action: onCancel
                )
            }
            DownloadsProgressBar(leaf: leaf, position: position)
        }
        .padding(.leading, DownloadCard.edge)
        .padding(.trailing, DownloadCard.edge - 8)
        .frame(height: Self.height)
        .hiFiCard()
    }
}

/// "Downloading 62%".
private struct DownloadPhase: View {
    let leaf: DownloadRowLeaf
    let isPaused: Bool

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(DownloadStateCaption.currentText(
                for: leaf.state,
                format: leaf.resolvedFormat,
                isPaused: isPaused
            ))
            .font(.system(size: 13.5, weight: .medium))
            .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
            if let fraction = leaf.fraction {
                Text(fraction, format: .percent.precision(.fractionLength(0)))
                    .font(HiFiFont.display(15, bold: true))
                    .foregroundStyle(tokens.hifi.gold.resolve(scheme))
                    .frame(minWidth: 40, alignment: .trailing)
            }
        }
        .lineLimit(1)
        .fixedSize()
    }
}

/// The lit part of the way, or a light running along it while nobody knows how far it is.
struct DownloadsProgressBar: View {
    let leaf: DownloadRowLeaf
    let position: Int

    @Environment(\.downloadsRowBodyProbe) private var bodyProbe
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let segments = 24

    var body: some View {
        _ = bodyProbe?(.progress, leaf.id)
        return Group {
            if let fraction = leaf.fraction {
                SegmentBar(fraction: fraction, height: 11, segments: Self.segments)
            } else {
                RunningLight(segments: Self.segments, isMoving: !reduceMotion)
            }
        }
        .padding(.trailing, 8)
        .accessibilityIdentifier("downloads.queue.activeRow.\(position).progress")
    }
}

private struct RunningLight: View {
    let segments: Int
    let isMoving: Bool

    @Environment(\.designTokens) private var tokens
    @Environment(\.coverGlow) private var glow
    @Environment(\.colorScheme) private var scheme

    private static let tail = 6

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.07, paused: !isMoving)) { time in
            let place = Int(time.date.timeIntervalSinceReferenceDate / 0.07) % (segments + Self.tail)
            let dark = scheme == .dark ? tokens.hifi.cellOff.color : tokens.hifi.veil.light.color.opacity(0.2)
            Canvas { context, size in
                let step = size.width / CGFloat(segments)
                for index in 0 ..< segments {
                    let box = CGRect(x: CGFloat(index) * step, y: 0, width: step - 2, height: size.height)
                    let path = Path(roundedRect: box, cornerRadius: 1)
                    context.fill(path, with: .color(dark))
                    let behind = place - index
                    guard isMoving, (0 ..< Self.tail).contains(behind) else { continue }
                    let strength = 1 - Double(behind) / Double(Self.tail)
                    context.fill(path, with: .color(glow.low.color.opacity(strength)))
                }
            }
        }
        .frame(height: 11)
        .accessibilityElement()
    }
}

/// One download waiting for its turn. The first of them starts next.
struct DownloadsWaitingRow: View {
    let row: DownloadRow
    let position: Int
    let canMove: Bool
    let onRemove: () -> Void

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 14) {
            DownloadsRowLabel(
                title: row.title,
                uploader: row.uploader,
                thumbnailURL: row.thumbnailURL,
                accessibilityID: "downloads.queue.row.\(position)"
            )
            Text(DownloadStateCaption.text(for: row.state))
                .font(.system(size: 13.5, weight: .medium))
                .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                .lineLimit(1)
                .fixedSize()
            HStack(spacing: 2) {
                CardButton(
                    icon: "xmark",
                    label: MacAMPStrings.downloadsQueueRemove,
                    identifier: "downloads.queue.row.\(position).remove",
                    action: onRemove
                )
                if canMove {
                    // Says that the card can be dragged; all of it is the handle.
                    Image(systemName: "line.3.horizontal")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                        .frame(width: 22)
                        .accessibilityHidden(true)
                }
            }
        }
        .padding(.leading, DownloadCard.edge)
        .padding(.trailing, DownloadCard.edge - 8)
        .frame(height: DownloadCard.height)
        .hiFiCard()
        .contextMenu {
            Button(role: .destructive, action: onRemove) {
                Label { Text(MacAMPStrings.downloadsQueueRemove) } icon: { Image(systemName: "trash") }
            }
        }
    }
}

/// One download that did not arrive, and why.
struct DownloadsFailedRow: View {
    let entry: DownloadHistoryRecord
    let position: Int
    let onRetry: () -> Void
    let onForget: () -> Void

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 14))
                .foregroundStyle(tokens.colors.warning.resolve(scheme))
                .frame(width: DownloadsRowThumbnail.side, height: DownloadsRowThumbnail.side)
                .padding(.trailing, -2) // as far from the words as the pictures of the other cards
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: DownloadHistoryEntryFormat.displayTitle(title: entry.title, sourceURL: entry.sourceURL))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(tokens.hifi.text.resolve(scheme))
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .accessibilityIdentifier("downloads.failed.\(position)")
                Text(verbatim: entry.failureReason ?? "")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                    .lineLimit(2)
                    .accessibilityIdentifier("downloads.failed.\(position).reason")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .help(Text(verbatim: details))
            Button(action: onRetry) {
                HStack(spacing: 7) {
                    Image(systemName: "arrow.clockwise").font(.system(size: 12, weight: .semibold))
                    Text(MacAMPStrings.downloadsHistoryRetry)
                }
            }
            .buttonStyle(HiFiControlStyle())
            .pointingHandCursor()
            .accessibilityIdentifier("downloads.failed.\(position).retry")
            CardButton(
                icon: "xmark",
                label: MacAMPStrings.downloadsHistoryDelete,
                identifier: "downloads.failed.\(position).forget",
                action: onForget
            )
        }
        .padding(.leading, DownloadCard.edge)
        .padding(.trailing, DownloadCard.edge - 8)
        .frame(height: DownloadCard.height)
        .hiFiCard()
    }
}

private extension DownloadsFailedRow {
    /// All of the reason, and when it happened.
    var details: String {
        let moment = DownloadHistoryEntryFormat.absoluteTimestamp(
            downloadedAt: entry.downloadedAt,
            utcOffsetSeconds: entry.utcOffsetSeconds
        )
        return [entry.failureReason, moment].compactMap(\.self).joined(separator: "\n")
    }
}

// MARK: - Parts

/// The picture, the title and the channel of a video.
struct DownloadsRowLabel: View {
    let title: String
    let uploader: String?
    let thumbnailURL: URL?
    let accessibilityID: String

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 12) {
            DownloadsRowThumbnail(url: thumbnailURL)
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(tokens.hifi.text.resolve(scheme))
                    .help(Text(verbatim: title))
                    .accessibilityIdentifier(accessibilityID)
                if let uploader {
                    Text(verbatim: uploader)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                }
            }
            .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A small sign at the end of a card or a row that does one thing to it.
struct CardButton: View {
    let icon: String
    /// Names what it does. Why it cannot do it belongs in `help`.
    let label: LocalizedStringResource
    var help: LocalizedStringResource?
    let identifier: String
    let action: () -> Void

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 11.5, weight: .bold))
                .foregroundStyle((isHovered && isEnabled ? tokens.hifi.text : tokens.hifi.textSoft).resolve(scheme))
                .frame(width: 28, height: 32)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1 : 0.4)
        .onHover { isHovered = $0 }
        .pointingHandCursor()
        .help(Text(help ?? label))
        .accessibilityLabel(Text(label))
        .accessibilityIdentifier(identifier)
    }
}
