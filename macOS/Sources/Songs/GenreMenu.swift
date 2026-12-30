import DesignSystem
import SwiftUI
import ViewModels

/// Shows one genre of the list. A library can have hundreds of them, so they stand below each
/// other, by name, under a field that finds one.
struct GenreMenu: View {
    let options: [GenreFilter]
    @Binding var selection: GenreFilter

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @Environment(\.showsControlWords) private var showsWords
    @State private var isOpen = false

    var body: some View {
        Button { isOpen.toggle() } label: {
            HStack(spacing: 7) {
                if showsWords {
                    selection.words
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(maxWidth: 130)
                } else {
                    Image(systemName: "guitars")
                        .foregroundStyle((selection.isAll ? tokens.hifi.text : tokens.hifi.gold).resolve(scheme))
                }
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                    .accessibilityHidden(true)
            }
        }
        .buttonStyle(HiFiControlStyle())
        .fixedSize()
        .pointingHandCursor()
        .help(Text(SongListStrings.genreMenu))
        .accessibilityLabel(Text(SongListStrings.genreMenu))
        .accessibilityValue(selection.words)
        .accessibilityIdentifier("library.genreMenu")
        .popover(isPresented: $isOpen, arrowEdge: .bottom) {
            GenreList(options: options, selection: selection) { choice in
                selection = choice
                isOpen = false
            }
            .designTokens(tokens)
            .environment(\.colorScheme, scheme)
        }
    }
}

private struct GenreList: View {
    let options: [GenreFilter]
    let selection: GenreFilter
    let onChoose: (GenreFilter) -> Void

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @State private var text = ""
    /// The row Return chooses, moved with the arrow keys.
    @State private var marked: GenreFilter?
    @FocusState private var isTyping: Bool

    private static let rowHeight: CGFloat = 30

    var body: some View {
        let found = GenreFilter.found(text, in: options)
        VStack(spacing: 8) {
            TextField(text: $text, prompt: Text(SongListStrings.findGenre)) { Text(SongListStrings.findGenre) }
                .focused($isTyping)
                .hiFiField(isFocused: isTyping, height: 32)
                .onSubmit { if let choice = marked ?? found.first { onChoose(choice) } }
                .onKeyPress(.downArrow) { mark(1, in: found) }
                .onKeyPress(.upArrow) { mark(-1, in: found) }
                .accessibilityIdentifier("library.genreMenu.find")
            if found.isEmpty {
                Text(SongListStrings.noGenre)
                    .font(.system(size: 13))
                    .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                    .frame(maxWidth: .infinity)
                    .frame(height: Self.rowHeight)
            } else {
                list(found)
            }
        }
        .padding(10)
        .frame(width: 250)
        .background(tokens.hifi.panel.resolve(scheme))
        .onAppear { isTyping = true }
        // While something is typed, Return takes the best row there is.
        .onChange(of: text) { _, now in marked = now.isEmpty ? nil : GenreFilter.found(now, in: options).first }
    }

    private func list(_ found: [GenreFilter]) -> some View {
        ScrollViewReader { scroller in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(found) { option in
                        GenreRow(
                            option: option,
                            isChosen: option == selection,
                            isMarked: option == marked,
                            height: Self.rowHeight
                        ) { onChoose(option) }
                    }
                }
            }
            .frame(height: min(CGFloat(found.count), 12) * Self.rowHeight)
            .onAppear { scroller.scrollTo(selection.id, anchor: .center) }
            .onChange(of: marked) { _, now in
                if let now { scroller.scrollTo(now.id) }
            }
        }
    }

    private func mark(_ step: Int, in found: [GenreFilter]) -> KeyPress.Result {
        guard !found.isEmpty else { return .handled }
        let start = marked ?? (text.isEmpty ? selection : nil)
        let from = start.flatMap(found.firstIndex) ?? (step > 0 ? -1 : found.count)
        marked = found[min(max(from + step, 0), found.count - 1)]
        return .handled
    }
}

private struct GenreRow: View {
    let option: GenreFilter
    let isChosen: Bool
    let isMarked: Bool
    let height: CGFloat
    let action: () -> Void

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: "checkmark")
                    .font(.system(size: 10, weight: .bold))
                    .opacity(isChosen ? 1 : 0)
                    .accessibilityHidden(true)
                option.words
                    .font(.system(size: 13.5, weight: isChosen ? .semibold : .medium))
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .foregroundStyle((isChosen ? tokens.hifi.gold : tokens.hifi.text).resolve(scheme))
            .padding(.horizontal, 8)
            .frame(height: height)
            .background {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(tokens.hifi.veil.resolve(scheme).opacity(isMarked ? 0.16 : isHovered ? 0.09 : 0))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .pointingHandCursor()
        .accessibilityAddTraits(isChosen ? .isSelected : [])
        .accessibilityIdentifier("library.genre.\(option.id)")
    }
}

extension GenreFilter {
    /// The genres whose name holds what was typed: first those that begin with it.
    static func found(_ text: String, in options: [GenreFilter]) -> [GenreFilter] {
        let wanted = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !wanted.isEmpty else { return options }
        let holding = options.filter { $0.name.localizedStandardContains(wanted) }
        let isStart = { (option: GenreFilter) in
            option.name.range(of: wanted, options: [.anchored, .caseInsensitive, .diacriticInsensitive]) != nil
        }
        return holding.filter(isStart) + holding.filter { !isStart($0) }
    }

    private var name: String {
        switch self {
        case .all: String(localized: MacAMPStrings.genreFilterAll)
        case .untagged: String(localized: MacAMPStrings.genreFilterUntagged)
        case let .genre(name): name
        }
    }

    fileprivate var words: Text {
        Text(verbatim: name)
    }
}
