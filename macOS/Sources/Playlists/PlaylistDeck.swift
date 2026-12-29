// PlaylistDeck — the left side of a playlist's page: the tape in its deck, the name, the keys
// that play it, and how long a cassette it is on. The same things in one row for a narrow
// window.
import DesignSystem
import SwiftUI
import ViewModels

struct PlaylistDeckContent {
    let content: DeckModel.Content
    /// Whether this playlist is the one that is playing.
    let isLive: Bool
    let name: String
    let summary: String
    let minutes: Int?
    let hasLeftOvers: Bool
}

struct PlaylistDeckActions {
    let play: () -> Void
    let shuffle: () -> Void
    /// Handed the song the other side starts with.
    let turnOver: (Int) -> Void
    let rename: (String) -> Void
    let setMinutes: (Int?) -> Void
}

struct PlaylistDeckColumn: View {
    let deck: PlaylistDeckContent
    let isEmpty: Bool
    let actions: PlaylistDeckActions

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    private static let width: CGFloat = 300

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                VStack(spacing: 12) {
                    DeckTape(content: deck.content, isLive: deck.isLive, identifier: "playlist.cassette")
                        .frame(width: 238, height: 149)
                        .frame(height: 178)
                        .behindDeckGlass()
                    DeckLip(content: deck.content, isNarrow: true, isLive: deck.isLive, onTurnOver: actions.turnOver)
                        .frame(height: 34)
                }
                .padding(14)
                .deckCase()
                // A black machine by day too.
                .environment(\.colorScheme, .dark)

                PlaylistName(name: deck.name, size: 30, onRename: actions.rename)
                    .padding(.top, 20)
                Text(verbatim: deck.summary)
                    .font(.system(size: 14.5, weight: .medium))
                    .foregroundStyle(tokens.hifi.label.resolve(scheme))
                    .onArtwork(scheme)
                    .wordShade(height: 32, fade: .around)
                    .padding(.top, 2)
                PlaylistKeys(deck: deck, actions: actions)
                    .disabled(isEmpty)
                    .padding(.top, 12)
                CassetteBox(minutes: deck.minutes, hasLeftOvers: deck.hasLeftOvers, onChoose: actions.setMinutes)
                    .padding(.top, 22)
            }
            .frame(width: Self.width)
            .padding(.top, 18)
            .padding(.bottom, 28)
            // Room for the shadow of the deck, which the scrolling would cut off.
            .padding(.horizontal, 24)
        }
        .scrollIndicators(.never)
        .scrollBounceBehavior(.basedOnSize)
        .frame(width: Self.width + 48)
        .padding(.horizontal, -24)
    }
}

struct PlaylistDeckRow: View {
    let deck: PlaylistDeckContent
    let isEmpty: Bool
    let actions: PlaylistDeckActions

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 20) {
            DeckTape(content: deck.content, isLive: deck.isLive, identifier: "playlist.cassette")
                .frame(width: 152, height: 95)
                .shadow(color: .black.opacity(0.5), radius: 9, y: 5)
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 14) {
                    PlaylistName(name: deck.name, size: 26, onRename: actions.rename)
                        .layoutPriority(1)
                    Text(verbatim: deck.summary)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(tokens.hifi.label.resolve(scheme))
                        .lineLimit(1)
                        .onArtwork(scheme)
                        .wordShade(height: 30, fade: .around)
                }
                HStack(spacing: 10) {
                    PlaylistKeys(deck: deck, actions: actions)
                    ViewThatFits(in: .horizontal) {
                        CassetteChoice(minutes: deck.minutes, onChoose: actions.setMinutes)
                        CassetteMenu(minutes: deck.minutes, onChoose: actions.setMinutes)
                    }
                    if let next = deck.content.tape?.firstSong(afterTurningFrom: deck.content.side) {
                        HeaderButton(
                            icon: "arrow.triangle.2.circlepath",
                            title: NowPlayingStrings.turnOver,
                            isIconOnly: true
                        ) { actions.turnOver(next) }
                    }
                }
                .disabled(isEmpty)
                .padding(.top, 14)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.leading, 6)
    }
}

/// Play and shuffle.
private struct PlaylistKeys: View {
    let deck: PlaylistDeckContent
    let actions: PlaylistDeckActions

    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        let isPlaying = deck.isLive && environment.player.isPlaying
        HStack(spacing: 10) {
            HeaderButton(
                icon: isPlaying ? "pause.fill" : "play.fill",
                title: isPlaying ? MacAMPStrings.helpPause : MacAMPStrings.menuPlay,
                tone: .primary,
                action: actions.play
            )
            .accessibilityIdentifier("playlist.play")
            HeaderButton(icon: "shuffle", title: MacAMPStrings.playlistShuffle, action: actions.shuffle)
                .accessibilityIdentifier("playlist.shuffle")
        }
        .fixedSize()
    }
}

// MARK: - Cassette length

/// Asks how long the drive is, and says what the answer does.
private struct CassetteBox: View {
    let minutes: Int?
    let hasLeftOvers: Bool
    let onChoose: (Int?) -> Void

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            Text(PlaylistPageStrings.cassetteQuestion)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(tokens.hifi.text.resolve(scheme))
            CassetteChoice(minutes: minutes, onChoose: onChoose)
            Text(hint)
                .font(.system(size: 13.5))
                .lineSpacing(2.5)
                .foregroundStyle(tokens.hifi.textSoft.resolve(scheme))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .metalCase()
    }

    private var hint: LocalizedStringResource {
        guard minutes != nil else { return PlaylistPageStrings.wholeHint }
        return hasLeftOvers ? PlaylistPageStrings.leftOverHint : PlaylistPageStrings.cassetteHint
    }
}

private struct CassetteChoice: View {
    let minutes: Int?
    let onChoose: (Int?) -> Void

    var body: some View {
        HiFiSegments(
            PlaylistPageStrings.cassetteQuestion,
            selection: Binding(get: { minutes }, set: { onChoose($0) }),
            choices: [.init(nil, PlaylistPageStrings.wholePlaylist, identifier: "playlist.cassette.all")]
                + PlaylistTapeModel.cassettes.map {
                    .init($0, PlaylistPageStrings.minutes($0), identifier: "playlist.cassette.\($0)")
                },
            inset: 11
        )
    }
}

/// The same choice where there is no room for all of it.
private struct CassetteMenu: View {
    let minutes: Int?
    let onChoose: (Int?) -> Void

    var body: some View {
        Menu {
            Picker(selection: Binding(get: { minutes }, set: { onChoose($0) })) {
                Text(PlaylistPageStrings.wholePlaylist).tag(Int?.none)
                ForEach(PlaylistTapeModel.cassettes, id: \.self) { length in
                    Text(PlaylistPageStrings.minutes(length)).tag(Int?.some(length))
                }
            } label: {
                EmptyView()
            }
            .pickerStyle(.inline)
        } label: {
            Text(minutes.map(PlaylistPageStrings.minutes) ?? PlaylistPageStrings.wholePlaylist)
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(HiFiControlStyle())
        .fixedSize()
        .pointingHandCursor()
        .help(Text(PlaylistPageStrings.cassetteQuestion))
        .accessibilityLabel(Text(PlaylistPageStrings.cassetteQuestion))
        .accessibilityIdentifier("playlist.cassette.menu")
    }
}

// MARK: - Name

/// The playlist's name, which a click turns into a field.
struct PlaylistName: View {
    let name: String
    let size: CGFloat
    let onRename: (String) -> Void

    @Environment(\.designTokens) private var tokens
    @Environment(\.colorScheme) private var scheme
    @State private var draft: String?
    @State private var isHovered = false
    @FocusState private var isFocused: Bool

    var body: some View {
        Group {
            if draft == nil {
                Button { draft = name } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(verbatim: name)
                            .tracking(-0.5)
                            .lineLimit(2)
                            .minimumScaleFactor(0.7)
                            .multilineTextAlignment(.leading)
                        Image(systemName: "pencil")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(tokens.hifi.gold.resolve(scheme))
                            .opacity(isHovered ? 1 : 0)
                            .accessibilityHidden(true)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .onHover { isHovered = $0 }
                .help(Text(PlaylistPageStrings.rename))
                .accessibilityLabel(Text(verbatim: name))
                .accessibilityHint(Text(PlaylistPageStrings.rename))
                .accessibilityAddTraits(.isHeader)
            } else {
                TextField(text: Binding(get: { draft ?? "" }, set: { draft = $0 })) {
                    Text(MacAMPStrings.playlistsNamePlaceholder)
                }
                .textFieldStyle(.plain)
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .background(
                    tokens.hifi.panel.resolve(scheme).opacity(0.9),
                    in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(tokens.hifi.gold.resolve(scheme), lineWidth: 1.5)
                }
                .padding(.horizontal, -8)
                .focused($isFocused)
                // At once would do nothing: the field is not in the window yet.
                .onAppear { DispatchQueue.main.async { isFocused = true } }
                .onSubmit(commit)
                .onExitCommand { draft = nil }
                .onChange(of: isFocused) { _, isFocused in if !isFocused { commit() } }
            }
        }
        .font(.system(size: size, weight: .semibold))
        .foregroundStyle(tokens.hifi.text.resolve(scheme))
        .onArtwork(scheme)
        .accessibilityIdentifier("playlist.name")
    }

    private func commit() {
        guard let typed = draft?.trimmingCharacters(in: .whitespacesAndNewlines) else { return }
        draft = nil
        if !typed.isEmpty, typed != name { onRename(typed) }
    }
}

extension View {
    /// Words that stand on the open artwork bring their own edge at night.
    func onArtwork(_ scheme: ColorScheme) -> some View {
        shadow(color: scheme == .dark ? .black.opacity(0.85) : .clear, radius: 2, y: 1)
    }
}
