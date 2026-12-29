import DesignSystem
import Persistence
import Services
import SwiftUI
import ViewModels

/// The songs a search found, best match first, as a list to pick, drag and play from.
struct SearchResultsView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(NavigationModel.self) private var nav

    var body: some View {
        let search = environment.search
        let results = search.results
        VStack(spacing: 0) {
            ScreenHeader(
                title: String(localized: MacAMPStrings.searchResultsTitle),
                detail: results.isEmpty ? nil : SongListStrings.count(results.count)
            ) {
                EmptyView()
            } buttons: {
                if !results.isEmpty {
                    HeaderButton(icon: "play.fill", title: SongListStrings.playAll, tone: .primary) {
                        TrackRowActions(environment: environment)
                            .play(results.map { TrackRef(record: $0) }, startingAt: nil, source: .search)
                    }
                }
                HeaderButton(icon: "xmark", title: MacAMPStrings.searchClear, isIconOnly: true, action: nav.endSearch)
                    .accessibilityIdentifier("searchResults.close")
                RightPanelButton()
            }
            Group {
                if !results.isEmpty {
                    SongTable(songs: results, source: .search, identifier: "searchResults.row") {
                        search.search(search.query)
                    }
                } else if search.isSearching {
                    ProgressView()
                } else {
                    NoMatchesView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onAppear { search.listsEverything = true }
        .onDisappear { search.listsEverything = false }
    }
}

#Preview {
    SearchResultsView()
        .environment(AppEnvironment.preview())
        .environment(AppSettings.preview)
        .environment(NavigationModel())
        .environment(PlayIntent())
        .designTokens(.standard)
        .frame(width: 640, height: 400)
}
