// SearchPanel — a sheet of metal over the window with one field that finds everything:
// songs, artists, albums, playlists, lines of lyrics, and things MacAMP can do.
//
// Worked from the keyboard without looking for the pointer: ↑ and ↓ move the picked row,
// Return does what the row says, Esc puts the panel away. The songs themselves come from
// the shared song search, which the list of found songs reads as well.
import DesignSystem
import Lyrics
import Persistence
import Services
import SwiftUI
import ViewModels

struct SearchPanel: View {
    let onNewPlaylist: @MainActor () -> Void

    @Environment(AppEnvironment.self) private var environment
    @Environment(AppSettings.self) private var settings
    @Environment(NavigationModel.self) private var nav
    @Environment(\.colorScheme) private var scheme

    @State private var answers = SearchAnswers()
    /// The words `answers` belong to.
    @State private var answered = ""
    @State private var picked: String?
    @State private var sheets = SongSheets()
    @State private var commands: SearchCommandList?

    private static let width: CGFloat = 680
    private static let margin: CGFloat = 16
    private static let top: CGFloat = 54

    var body: some View {
        ZStack(alignment: .top) {
            Color.black.opacity(scheme == .dark ? 0.55 : 0.35)
                .contentShape(Rectangle())
                .onTapGesture(perform: nav.closeSearch)
                .accessibilityHidden(true)
            panel
                .frame(maxWidth: Self.width)
                .padding(.top, Self.top)
                .padding([.horizontal, .bottom], Self.margin)
        }
        .task(id: nav.searchText) { await look() }
        .onAppear {
            commands = SearchCommandList(SearchCommands(
                environment: environment,
                settings: settings,
                nav: nav,
                newPlaylist: onNewPlaylist
            ))
        }
        .songSheets(sheets) {}
    }

    private var panel: some View {
        let groups = groups
        return VStack(alignment: .leading, spacing: 0) {
            SearchField(onMove: move, onSubmit: chooseCurrent)
            if groups.isEmpty {
                if !isLooking, commands != nil { nothing }
            } else {
                list(groups)
            }
        }
        .padding(14)
        .metalCase(cornerRadius: 14)
        .contentShape(Rectangle())
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityIdentifier("search.panel")
    }

    private func list(_ groups: [SearchGroup]) -> some View {
        let current = current(in: groups)
        return ScrollViewReader { proxy in
            NoTallerThanContent {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(groups) { group in
                            heading(group.kind)
                            ForEach(group.choices) { choice in
                                SearchRow(
                                    choice: choice,
                                    isPicked: choice.id == current,
                                    sheets: sheets,
                                    onPick: { picked = choice.id },
                                    onChoose: { choose(choice) }
                                )
                                .id(choice.id)
                            }
                        }
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            .onChange(of: picked) { _, id in
                if let id { proxy.scrollTo(id) }
            }
        }
    }

    private func heading(_ kind: SearchGroup.Kind) -> some View {
        SearchHeading(kind: kind) {
            if kind == .songs {
                SearchListLink(
                    hasMore: environment.search.results.count > SearchGroups.songs,
                    action: nav.listFoundSongs
                )
            }
        }
    }

    private var nothing: some View {
        HiFiNote(title: SearchStrings.nothingFound, message: SearchStrings.nothingFoundHint)
            .padding(.horizontal, 12)
            .padding(.top, 18)
            .padding(.bottom, 8)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("search.nothing")
    }

    // MARK: What is found

    private var groups: [SearchGroup] {
        let text = nav.searchText
        return SearchGroups.make(
            songs: nav.hasSearchText ? environment.search.results : [],
            answers: nav.hasSearchText ? answers : SearchAnswers(),
            commands: commands?.matching(text) ?? []
        )
    }

    private var isLooking: Bool {
        environment.search.isSearching || answered != nav.searchText
    }

    /// What was found stays until the next answer is there, so the panel does not flicker
    /// with every letter.
    private func look() async {
        let text = nav.searchText
        guard nav.hasSearchText else {
            environment.search.clear()
            answers = SearchAnswers()
            answered = text
            return
        }
        if environment.search.query != text { environment.search.search(text) }
        try? await Task.sleep(for: .milliseconds(200))
        guard !Task.isCancelled else { return }
        let found = await SearchLookup(
            database: environment.database,
            profileId: environment.profileService.activeProfile.id ?? ProfileRecord.guestID,
            playlists: environment.playlists.playlists.map(\.playlist)
        ).answers(for: text)
        guard !Task.isCancelled else { return }
        answers = found
        answered = text
    }

    /// The row Return acts on: the one last pointed at or moved to, or else the first.
    private func current(in groups: [SearchGroup]) -> String? {
        choice(picked, in: groups)?.id ?? groups.first?.choices.first?.id
    }

    private func choice(_ id: String?, in groups: [SearchGroup]) -> SearchChoice? {
        groups.lazy.flatMap(\.choices).first { $0.id == id }
    }

    // MARK: Doing it

    /// Both look at what is found now. The field may still hold on to the actions it was
    /// given with an earlier letter, before there were any songs.
    private func move(by step: Int) {
        let groups = groups
        picked = SearchGroups.neighbour(of: current(in: groups), by: step, in: groups)
    }

    private func chooseCurrent() {
        let groups = groups
        choose(choice(current(in: groups), in: groups))
    }

    private func choose(_ choice: SearchChoice?) {
        guard let choice else { return }
        nav.closeSearch()
        switch choice.kind {
        case let .song(track): play(track, among: environment.search.results)
        case let .artist(artist): open { nav.openArtist($0) }(artist.id)
        case let .album(album, _): open { nav.openAlbum($0) }(album.id)
        case let .playlist(playlist): open { nav.sidebar = .playlist(id: $0) }(playlist.id)
        case let .line(hit): play(hit)
        case let .command(command): command.run()
        }
    }

    /// Another screen takes the place of a list of found songs too.
    private func open(_ screen: @escaping (Int64) -> Void) -> (Int64?) -> Void {
        { id in
            guard let id else { return }
            nav.endSearch()
            nav.closeNowPlaying()
            screen(id)
        }
    }

    /// The songs found, from this one on, just as the list of them would play.
    private func play(_ track: TrackRecord, among found: [TrackRecord]) {
        TrackRowActions(environment: environment)
            .play(found.map { TrackRef(record: $0) }, startingAt: track.id, source: .search)
    }

    private func play(_ hit: LyricsHit) {
        guard let time = hit.time else { return play(hit.track, among: [hit.track]) }
        environment.coordinator.play(TrackRef(record: hit.track), from: time, source: .search)
        environment.queue.refresh()
    }
}

/// A scroll view takes all the height it is offered. In here it takes only what it holds,
/// and scrolls once that is more than there is room for.
private struct NoTallerThanContent: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
        let whole = subviews.first?.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil)) ?? .zero
        return CGSize(width: proposal.width ?? whole.width, height: min(whole.height, proposal.height ?? .infinity))
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}
