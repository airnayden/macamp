---
title: MacAMP — macOS Interface & Visual Specification
description: A recreation-grade spec of MacAMP's macOS shell — design tokens, components, every screen, and the visual language.
---

# MacAMP — macOS Interface & Visual Specification

macOS is MacAMP's **reference, release-quality surface**. This document is a
*recreation spec*: it captures the design tokens, reusable components, screen
layouts, and visual language precisely enough for a designer or engineer to
rebuild the same interface — on macOS or another platform.

The shell (`macampMac`) is a pure **SwiftUI** view layer over the shared
[`PlayerCore`](../PlayerCore/README.md) package. All state comes from PlayerCore's
`@Observable` view models; this target contributes only views, window/menu
plumbing, and macOS-specific glue (AppKit-backed media keys, folder watching,
Sparkle updates, the optional projectM visualizer).

> **Token values are authoritative** — read from
> [`PlayerCore/Sources/DesignSystem`](../PlayerCore/Sources/DesignSystem). Every
> screen composes from these; there are **no magic numbers** in the components.
> The *portable theme-extraction algorithm* lives in the
> [PlayerCore spec](../PlayerCore/README.md#11-design-system-logic-designsystem).

---

## Table of contents

1. [Design tokens](#1-design-tokens)
2. [Album theming](#2-album-theming)
3. [Reusable components](#3-reusable-components)
4. [App & window structure](#4-app--window-structure)
5. [Main window layout](#5-main-window-layout)
6. [Screen by screen](#6-screen-by-screen)
7. [Player bar](#7-player-bar)
8. [Menu bar & visualizer](#8-menu-bar--visualizer)
9. [Visual language summary](#9-visual-language-summary)
10. [Responsive behavior & interaction](#10-responsive-behavior--interaction)

---

## 1. Design tokens

The single source of truth for the look. Injected via the SwiftUI environment
(`\.designTokens`) and switched wholesale by the user's theme preset.

### Color ([`Tokens/ColorTokens.swift`](../PlayerCore/Sources/DesignSystem/Tokens/ColorTokens.swift))

Colors are stored as raw sRGB components (`ColorValue`) so they are `Sendable` and
can cross actor boundaries (e.g. out of the theme extractor). Each semantic role is
an `AdaptiveColor` with **light + dark** variants resolved against `\.colorScheme`.
`ColorValue.luminance` (WCAG) drives contrasting-foreground choices.

**Semantic roles:** `canvas`, `surface`, `surfaceRaised`, `textPrimary`,
`textSecondary`, `textTertiary`, `textDisabled`, `separator`, `accent`,
`accentMuted`, `onAccent`, `success`, `warning`, `danger`.

**`.standard` palette (exact hex):**

| Role | Light | Dark |
|---|---|---|
| canvas | `#F2F2F6` | `#08080C` |
| surface | `#FBFBFD` | `#131319` |
| surfaceRaised | `#FFFFFF` | `#1E1E28` |
| textPrimary | `#0E0E14` | `#F5F5F7` |
| textSecondary | `#55555F` | `#A8A8B3` |
| textTertiary | `#6A6A74` | `#8A8A96` |
| textDisabled | `#A0A0A8` | `#5A5A63` |
| separator | `#14141A` @10% | `#FFFFFF` @10% |
| accent | `#5B3FE0` | `#7C5CFF` |
| accentMuted | accent @14% | accent @22% |
| onAccent | `#FFFFFF` | `#FFFFFF` |
| success | `#248A3D` | `#30D158` |
| warning | `#9A6700` | `#FFD60A` |
| danger | `#D70015` | `#FF453A` |

**Built-in palettes (3):** `standard` — the neutral base `withAccent` and
`DesignTokens.standard` derive from — **`macAMP`**, the neon theme: synthwave
(dark canvas `#0D0221`, accent `#FF2975`, cyan secondary text `#4DE2F0`), and
**`tube`**, the tube theme ([`TubeColors.swift`](../PlayerCore/Sources/DesignSystem/Tokens/TubeColors.swift)).
The listener picks one in Settings ▸ Look; the parts ask `designTokens.look`
([`HiFiLook`](../PlayerCore/Sources/DesignSystem/Tokens/HiFiLook.swift)) what they are made of. The `midnight` / `red` / `orange` / `cyan` / `pink` palettes were
removed when MacAMP went from six skins to one; the four accent values that also
backed **profile avatar gradients** are frozen as literals in
[`ProfileAvatar.swift`](../PlayerCore/Sources/DesignSystem/Components/ProfileAvatar.swift)
so saved avatars render unchanged, and are pinned by `ProfileAvatarTests`.

### Spacing — 4-pt grid ([`Tokens/SpacingScale.swift`](../PlayerCore/Sources/DesignSystem/Tokens/SpacingScale.swift))

| Token | pt |
|---|---|
| hairline | 1 |
| xxSmall | 4 |
| xSmall | 8 |
| small | 12 |
| medium | 16 |
| large | 24 |
| xLarge | 32 |
| xxLarge | 48 |
| xxxLarge | 64 |

### Typography ([`Tokens/TypographyScale.swift`](../PlayerCore/Sources/DesignSystem/Tokens/TypographyScale.swift))

SF Pro throughout, **Dynamic Type** aware (built on `Font.system(_:design:)`), zero
bundled font files. Roles pick a text style + weight; time labels use monospaced
digits.

| Role | Style · Weight |
|---|---|
| displayLarge | largeTitle · bold |
| displayMedium | title · bold |
| titleLarge | title2 · semibold |
| titleMedium | title3 · semibold |
| headline | headline · semibold |
| body | body · regular |
| callout | callout · regular |
| caption | caption · medium |
| timecode | footnote · medium · **monospaced digits** |

### Corner radii ([`Tokens/CornerRadii.swift`](../PlayerCore/Sources/DesignSystem/Tokens/CornerRadii.swift))

`small 8 · medium 12 · large 16 · xLarge 24 · pill 999` — always paired with
`.continuous` rounded rectangles for soft optical curvature.

### Elevation & motion ([`Tokens/Elevation.swift`](../PlayerCore/Sources/DesignSystem/Tokens/Elevation.swift))

Shadows are black at a token opacity (never inlined):

| Level | opacity · radius · yOffset |
|---|---|
| none | 0 · 0 · 0 |
| low | 0.18 · 8 · 2 |
| medium | 0.24 · 20 · 8 |
| high | 0.34 · 40 · 16 |

Motion timings (seconds): `quick 0.18 · standard 0.30 · expressive 0.5`. All
animation collapses to `nil` under reduce-motion (`\.themePresentation`).

### Materials ([`Tokens/MaterialTokens.swift`](../PlayerCore/Sources/DesignSystem/Tokens/MaterialTokens.swift))

`chrome .ultraThin` (bars) · `popover .regular` · `hud .thick` · modal scrim @0.45.
Collapse to opaque surfaces under reduce-transparency.

---

## 2. Album theming

The now-playing artwork tints the chrome. A `ThemeExtractor` actor derives an
`accent` + gradient `background` off-main (histogram over a 48-px thumbnail, cached
by SHA-256 — full algorithm in the
[PlayerCore spec](../PlayerCore/README.md#11-design-system-logic-designsystem)).

- **`ThemedBackground`** ([`Components/ThemedBackground.swift`](../PlayerCore/Sources/DesignSystem/Components/ThemedBackground.swift)) paints the theme's solid/gradient plus a radial accent bloom (`.plusLighter`, suppressed under reduce-transparency); falls back to `canvas`.
- The [player bar](#7-player-bar) keeps its metal and takes only two lamp colours from the cover (`CoverGlow`): one for the play key, the wave's peaks and the volume, one for the clock and the wave's foot. The change is animated with `motion.expressive`.

---

## 3. Reusable components

### Shared (PlayerCore `DesignSystem`, cross-platform)

| Component | Shape & key values |
|---|---|
| [`ArtworkView`](../PlayerCore/Sources/DesignSystem/Components/ArtworkView.swift) | 1:1 image, `radii.large`, `separator` hairline border, `elevation.medium`. Placeholder: surfaceRaised→accentMuted gradient + `music.note`. |
| [`PlayerSlider`](../PlayerCore/Sources/DesignSystem/Components/PlayerSlider.swift) | Seek/volume. Track 6 pt capsule (separator), optional buffered fill, accent fill, 18 pt accent thumb w/ onAccent border. Adjustable a11y, ±5%. |
| [`TransportButton`](../PlayerCore/Sources/DesignSystem/Components/TransportButton.swift) | Kinds: play/pause/stop/next/previous/shuffle/repeat. Prominence: standard (glyph + hover fill) / prominent (filled accent disc). Sizes: small 36 / medium 52 / large 68 pt. Press scales to 0.9 (no reduce-motion). |
| [`StateView`](../PlayerCore/Sources/DesignSystem/Components/StateView.swift) | Empty/loading/offline. 96 pt accentMuted emblem, titleLarge + callout, optional prominent CTA, max width 420. |
| [`TrackRow`](../PlayerCore/Sources/DesignSystem/Components/TrackRow.swift) | 48×48 art, headline title (accent if playing), caption subtitle, timecode duration, playing = accent rail + waveform symbol effect. |

### macOS-specific

| Component | Notes |
|---|---|
| [`HiFiScreenParts`](Sources/HiFiScreenParts.swift) | What the screens are made of: `.hiFiCard()` and `.hiFiCardSlice(isFirst:isLast:)` (one card drawn over several list rows), `SectionHeading`, `CardNote`, `EmptyScreen`, `LoadingScreen`. |
| [`HeaderButton`, `HeaderFilterField`](Sources/ScreenHeader.swift) | The buttons and the filter field at the top of a screen. A button drops its word when the row gets short. |
| [`CoverTile`](Sources/Library/CoverTile.swift) | An album (square) or an artist (round) in a grid, with a play button under the pointer. |
| [`SmallCovers`](Sources/Library/SmallCovers.swift) | The picture of an artist or an album at the start of a row. |
| [`FavouriteButton`](Sources/FavouriteButton.swift) | Heart filled(accent)/hollow(textTertiary), plain style. |
| [`MetalSheet`, `GlassField`](Sources/MetalSheet.swift) | The frame of every sheet: brushed metal, a title, what it is about, and the keys at the lower right; and the line to type in, on black glass. |
| [`SettingRow`, `SettingSwitch`](Sources/Preferences/SettingsKit.swift) | A setting: words on the left, one control on the right, which moves below the words when there is no room beside them. |
| [`InlineSpectrumView`](Sources/InlineSpectrumView.swift) | 90×36 compact visualizer, 24 bars, 4 modes, neon colors. |
| [`ToastView`](Sources/ToastView.swift) | Capsule bubble, accent bg / onAccent, top slide+fade, 2.5 s auto-dismiss. |

---

## 4. App & window structure

[`MacAMPApp.swift`](Sources/MacAMPApp.swift) declares two scenes:

- **`Window("MacAMP", id: "main")`** — the primary window.
- **`MenuBarExtra`** (`.window` style) — the [menu-bar mini player](#8-menu-bar--visualizer).

Settings and Sound have no window of their own: they are screens of the main one (see
[Detours](#5-main-window-layout)), and ⌘, opens the first.

**Launch:** a **splash** ([`SplashView.swift`](Sources/SplashView.swift), 620×414)
shows the MacAMP picture with a segment bar at its foot through phases `loadingLibrary` (0.75 s) →
`startingEngine` (0.75 s) → fade (0.5 s, easeInEaseOut) before the main window
expands. Tooltip delay 500 ms; media-key monitoring installed at launch.

**Keyboard / media keys** ([`MainWindowActions.swift`](Sources/MainWindowActions.swift),
[`MediaKeyMonitor.swift`](Sources/MediaKeyMonitor.swift)): Space = play/pause,
⌘→/⌘← = next/previous, ⌘↑/⌘↓ = volume ±5%, **↑/↓ = volume ±5%** (bare, yields to
focused text fields / tables / outlines via responder-chain walk), **←/→ = seek
±5 s** (bare, same yield rule), hardware play/next/previous keys map to transport,
Esc closes overlays.

---

## 5. Main window layout

[`MainWindowView.swift`](Sources/MainWindowView.swift) — `minWidth 880`,
`minHeight 560`, tinted with `accent`. The window has no title bar of its own
(`.windowStyle(.hiddenTitleBar)`): the artwork and the panes run up under the three
round buttons, which stand on the sidebar.

```
┌──────────┬────────────────────────────────────┬───────────┐
│ ● ● ●    │ ScreenHeader: name · line · filter │  Right    │
│ Sidebar  │ · genre · buttons · panel toggle   │  panel    │
│ (224)    ├────────────────────────────────────┤  (324)    │
│          │ content pane                        │ (optional)│
│ Downloads│                                     │           │
│ Settings │                                     │           │
├──────────┴────────────────────────────────────┴───────────┤
│ Player bar                                                 │
└───────────────────────────────────────────────────────────┘
  behind it all: MacAMPBackdrop(strength: .stage)
  overlays: enrichment progress · toast · now-playing expanded · drop hint
```

- **Panes** ([`WindowPanes.swift`](Sources/WindowPanes.swift), laid out in
  [`MainWindowLayout.swift`](Sources/MainWindowLayout.swift)): below 1180 pt the right
  panel opens **over** the list, below 980 pt the sidebar becomes a 78 pt strip of icons
  ([`SidebarRail`](Sources/Sidebar/SidebarRail.swift)) and its full form opens over the
  list too. The rules are plain numbers and tested in `WindowPanesTests`. Views ask
  `NavigationModel.panes(_:)` and call `toggleSidebar(_:)` / `toggleRightPanel(_:)` /
  `revealRightPanel(_:)` with the tier from `\.windowTier`, never the stored flags.
- **Header** ([`ScreenHeader.swift`](Sources/ScreenHeader.swift)): one row at every
  width. The line beside the name shortens and goes first, then the buttons drop their
  words.
- **Detours** ([`Detour.swift`](Sources/Detour.swift)): Settings and Sound stand where the
  chosen screen was and change nothing about what was chosen, so closing one leads back to
  exactly that, or to the full player if it was opened from there.
- **Suggestions** ([`Review.swift`](Sources/Assistant/Review.swift)): whatever the assistant
  proposes opens in the right panel, from any screen, and leaves the panel as it was.
- **Backdrop** ([`MacAMPBackdrop.swift`](Sources/MacAMPBackdrop.swift)): `.stage` is the
  full artwork behind the main window (`Splash` at night, `SplashDay` by day), `.faint`
  the older tenth-strength wallpaper. Lists darken it only behind words, with
  `.wordShade(height:)`; screens still drawn for the faint wallpaper stand on
  `UnpaintedScreenShade`.
- **Navigation state** ([`NavigationModel.swift`](Sources/NavigationModel.swift)): persisted `sidebar: SidebarDestination`; transient `showRightPanel` (default true), `rightPanelTab`, `showNowPlayingOverlay`, `sidebarVisibility`, and `floatsSidebar` / `floatsRightPanel` for panes opened over the list. Going somewhere is a call, not a set of flags: `openAlbum(_:)`, `pickAlbum(_:)`, `openArtist(_:)`, `closeNowPlaying()`, and for the search `openSearch()`, `closeSearch()`, `listFoundSongs()`, `endSearch()` ([`SearchState.swift`](Sources/Search/SearchState.swift)).
- **Drag-and-drop import:** URL drop shows a gold-bordered overlay + "drop to import" hint (0.15 s easeInOut).

---

## 6. Screen by screen

### Sidebar ([`SidebarView.swift`](Sources/SidebarView.swift))

A `.sidebar` List with the system's selection and background switched off
(`BareListStyle`); the rows ([`Sidebar/SidebarRow.swift`](Sources/Sidebar/SidebarRow.swift))
draw themselves. **Search everything** ([`SearchOpener`](Sources/Search/SearchOpener.swift)), which
looks like a field and opens the [search panel](#search-search), sits above it, **Downloads** and **Settings** ([`SidebarFoot`](Sources/Sidebar/SidebarFoot.swift))
below it, and the list holds these sections in this order:

1. **Library** — Songs (`music.note`), Albums (`square.stack`), Artists (`music.mic`), Favourites (`heart`), **Lyrics** (`text.quote`), **Stats** (`chart.bar`), **Queue** (`list.bullet`). Row order is explicit (`LibrarySection.libraryRowList`), not `allCases`, so an enum declaration change can never silently reorder the sidebar. **Downloads** (`SidebarDestination.fixed(.downloads)`) is a button in the foot: it opens the queue pane and carries the pending download count, absent until the composition root has built the queue.
2. **Karaoke** (conditional — only when karaoke mode is available) — **Karaoke** (`music.mic`) and **Karaoke Queue** (`list.bullet.clipboard`).
3. **Assistant** (conditional — only when the Intelligence master toggle is on) — **Assistant** (`sparkles`).
4. **Playlists** — drag-reorderable, each with a cassette whose label colours come from its id ([`TapeIcon`](Sources/Sidebar/TapeIcon.swift)), context menu Rename / Delete, `+` in the header for a new one. Playlists sits **below** Karaoke and Assistant: the two conditional sections are short and fixed in height, while the playlist list grows without bound and would otherwise push them off screen.
5. **Folders** (library roots) — `folder`, or `externaldrive.badge.xmark` + "missing" badge when offline; context menu Remove / Export JSON, `+` in the header to add one. The section shows even without a folder, so there is always a place to add the first. Folders renders **last**, after Karaoke, Assistant, and Playlists.

**Dropping songs.** Rows of the song lists are draggable as `UTType.macAMPSong` ([`SongDrag.swift`](Sources/Songs/SongDrag.swift)). Playlists, Favourites and Queue take them (`SidebarDestination.dropTarget`, `AppEnvironment.receive(_:on:)`), in the sidebar and in the strip of icons.

Collapsible-section state is keyed by `SidebarSectionID` (`library`, `playlists`, `karaoke`, `intelligence`, `folders`) — five ids for five sections. Downloads has no id because it is a row, not a section; `SidebarSelectionStore.loadSectionExpansion()` drops any persisted key that names no live id, so a retired section cannot linger in the stored dictionary.

`LibrarySection.allCases.count` is **12**: `allTracks`, `albums`, `artists`, `favourites`, `lyrics`, `stats`, `queue`, `karaoke`, `karaokeQueue`, `playlists`, `assistant`, `downloads`. Folder rows in the sidebar are rendered from library-root records, not from this enum.

**Accessibility identifiers** (used by `macampMacUITests` XCUITest smoke suite):
`sidebar.list` (the List), `sidebar.row.<section>` (each fixed section row; `downloads` is a button),
`sidebar.rail.*` (the strip of icons), `songs.list`, `song.row`, `songs.sort.<key>`, `songs.selection`,
`player.bar` (`PlayerBarView`), `albums.view` (`AlbumsView`), `artists.view`, `artist.page`,
`playlists.view`, `playlist.page`, `sidebar.search` (opens the search panel),
`library.searchField` (the field in it).

### Library browser ([`LibraryBrowserView.swift`](Sources/LibraryBrowserView.swift))

A `ScreenHeader` (filter field, genre menu, folder sort, Surprise Me, Shuffle, Play all)
over the shared song list. **All songs, a folder and the search results draw the same
rows**, from [`Songs/`](Sources/Songs):

| Part | What it does |
|---|---|
| [`SongListPane`](Sources/Songs/SongListPane.swift) | Headings, a system `List` (arrow keys, shift- and command-click, VoiceOver, dragging) with its look switched off, and the bar for a selection. |
| [`SongColumns`](Sources/Songs/SongColumns.swift) | The width of every column as plain arithmetic, read by the headings and the rows. Below 640 pt Extras and Plays go. |
| [`SongListHeadings`](Sources/Songs/SongListHeadings.swift) | Clickable headings; `SongOrder.clicking(_:)` decides what a click means. |
| [`SongRow`](Sources/Songs/SongRow.swift) | Draws only. Selected, playing, favourite, plays, lyrics and karaoke arrive as values in `SongRowState`. 0.55 opacity when not `present`. |
| [`SongCover`](Sources/Songs/SongCover.swift) / [`SongCoverStore`](Sources/Songs/SongCoverStore.swift) | The cover, which is also the play button. The store keeps 600, shares one per album, reads at most three files at a time and serves the newest rows first. |
| [`SongMarks`](Sources/Songs/SongMarks.swift) | Hearts, plays and lyrics of the active profile, one per list. |
| [`SongSelectionBar`](Sources/Songs/SongSelectionBar.swift) | Play next, Add to playlist, Edit tags, Make karaoke, Clear. |

**Order.** The song list comes sorted from the database over the whole library
(`SongListViewModel`, `SongOrder`), so `LibraryBrowserRows.deriveRows` passes it through.
In-view search results arrive ranked and are sorted there. A folder keeps its own order
(`FolderOutlineView`) and its headings do not sort.

**Playing.** A double-click, Play all and Shuffle act on the whole list, up to
`SongListViewModel.queueLimit`, not on the loaded pages.

**The song menu** ([`SongMenu`](Sources/Songs/SongMenu.swift)) is the same on every screen: Play ·
Play Next · Add to Queue · Make karaoke version · Add to Playlist ▸ · More Like This · Show
album / Show artist · Edit Tags · Analyze Loudness · Write ReplayGain Tags · Verify Files. A
screen adds what only it can do (`extra`), and Delete is there where `canDelete` says so. The
forms it opens belong to [`SongSheets`](Sources/Songs/SongSheets.swift), one per list.

**Shorter lists.** Favourites, Lyrics, Karaoke and the songs a search found are all in memory
and use [`SongTable`](Sources/Songs/SongTable.swift): rows, picking, menu and the bar for
picked songs in one view.

### Albums and artists ([`Library/`](Sources/Library))

**Albums** ([`AlbumsView`](Sources/Library/AlbumsView.swift)): covers in an adaptive grid. A
click picks an album and shows its songs in the right panel, a double-click plays it. The
order (`AlbumBrowseOrder`: date added, name, year, each both ways) is kept between launches in
`AppSettings.albumOrder`; by date added, `ArrivalPeriod` puts headings such as "Added today"
between the covers. While an import runs, [`ImportBanner`](Sources/Library/ImportBanner.swift)
says how far it is.

**Artists** ([`ArtistsView`](Sources/Library/ArtistsView.swift)): round pictures. A click opens
the [`ArtistPage`](Sources/Library/ArtistPage.swift): their songs, the most played first, with
the albums beside them, or above them in a narrow window (names only when it is low, too).

Both read their loaded tiles again in place whenever `LibraryFolderCoordinator.contentMark`
moves, so an import shows up while it runs.

### Playlists ([`Playlists/`](Sources/Playlists))

**The shelf** ([`PlaylistsView`](Sources/Playlists/PlaylistsView.swift)): every playlist as the
cassette it also is in the player (`CassetteView`), in the colours of its id. Click opens,
double-click plays, songs can be dropped on it. Menu: Play, Shuffle, Rename, **Organize…**,
Export, Delete. New Playlist and Import stand in the header.

**A playlist** ([`PlaylistPage`](Sources/Playlists/PlaylistPage.swift)):

| Part | What it does |
|---|---|
| [`PlaylistDeck`](Sources/Playlists/PlaylistDeck.swift) | The tape in its deck, the name (a click makes it a field), Play and Shuffle, and the length of the cassette. A column beside the songs, or one row above them below 800 pt. |
| [`PlaylistSongList`](Sources/Playlists/PlaylistSongList.swift) | One system `List` with the headings "Side A", "Side B" and "Not on this tape" in it, so a song is dragged from one side to the other like anywhere else. |
| [`PlaylistSongRow`](Sources/Playlists/PlaylistSongRow.swift) | One song. Draws only. |
| [`PlaylistActions`](Sources/Playlists/PlaylistActions.swift) | Playing, from wherever a playlist is shown. |
| [`PlaylistNameSheet`](Sources/Playlists/PlaylistNameSheet.swift), [`PlaylistTransferSheets`](Sources/Playlists/PlaylistTransferSheets.swift), [`PlaylistUnresolvedSheet`](Sources/Playlists/PlaylistUnresolvedSheet.swift) | Name, export, and the songs an import could not find. |

**Cassette length.** `playlist.tapeMinutes` (migration v22) is NULL for a tape as long as the
playlist, else 46, 60 or 90 minutes. `PlaylistTapeModel` (PlayerCore) puts the songs on the
sides; none is cut in half. What does not fit stays in the playlist and is listed at the end,
but Play, Shuffle and a double-click on the shelf only play the tape. A song from the end of the
list plays the ones that did not fit. Changing the order or the length while the tape plays
goes through `PlaylistActions.refit`, which does not interrupt the song.

With a filter on, the sides and the dragging are gone: a filtered list has no order to change.

**Organize actions** ([`PlaylistOrganizeActions.swift`](Sources/Playlists/PlaylistOrganizeActions.swift)) — four AI-powered actions on a whole playlist: Suggest a Name, Reorder by Energy, Remove Duplicates, Split by Theme. Gated by `AIFeatureBundle.organization` and offered wherever the whole playlist can be clicked: the sidebar row's menu, the cassette's menu on the shelf, and the playlist's own page. The songs are read from `PlaylistRepository` off-main, so the playlist does not have to be open. Every Organize action produces a proposal reviewed in `ProposalPanel` before any write. These actions are **NOT** in the song menu — they operate on the whole playlist.

**Reorder by Energy — the gate and the reasons.** The item is the only one that can be present-but-disabled, because its precondition (an analyzed library) is something the listener can fix. The gate reads `AudioAnalysisViewModel.analyzedFraction` against `MixRanking.energyArcCoverage` (0.8), but **treats unmeasured coverage as permissive**: `analyzedFraction` is filled by an asynchronous read and is `0` until it lands, and a `.contextMenu` body evaluated in that window is not rebuilt by the later Observation change — so reading the placeholder as a measurement greys the item out permanently on a fully analyzed library. `hasMeasuredCoverage` is the discriminator, and the menu additionally refreshes coverage on appearance (`.task`, off-main, two `COUNT(*)`s — never synchronous DB I/O on the main thread). The 0.8 threshold itself is unchanged.

When a proposal cannot be produced, the reason is reported rather than collapsed: every contextual proposer sets `AssistantViewModel.lastUnavailability` (`AIProposalUnavailability`), which is orthogonal to `lastError` exactly as `lastTierDiagnostic` is. `PlaylistOrganizeMenu.message(for:fallback:)` maps each case to its own toast — "A playlist needs at least 3 tracks…", "This playlist is too long to reorder by energy (limit 100 tracks)", "Not enough of this playlist has been analyzed yet…", "This playlist is already in energy order" — because the library-wide menu gate and the mix pipeline's **per-selection** coverage check (measured after metadata resolution drops unavailable or invisible rows) answer different questions, so a passing gate does not imply a proposal.

### Downloads ([`Downloads/`](Sources/Downloads))

[`DownloadsView`](Sources/Downloads/DownloadsView.swift) is one screen without tabs: the field for links on top, below it what is on its way, and what has arrived beside that (820 pt and wider) or under it.

**The field for links** ([`DownloadLinkBar`](Sources/Downloads/DownloadLinkBar.swift)) grows with what is pasted, one link per line, up to six lines. **File ▸ Add YouTube Links…** leads to it from any screen (`NavigationModel.asksForDownloadLink`). `DownloadPasteInput.parse(_:)` normalizes each line via `YouTubeURLNormalizer` and drops links that are there twice; what became of the paste is said under the field: links added, duplicates and lines skipped, and which lines were no links. A playlist is only counted at first and asks before anything is queued; longer ones offer their first 500 videos. The menu beside the field sets the format and quality, the same setting as in **Settings ▸ Downloads**.

Accessibility identifiers: `downloads.link.field`, `.add`, `.busy` (reading a playlist), `.report`, `.known`, `.skipped`, `.playlist`, `.playlistAdd`, `.playlistSkip`, `.dismiss`; `downloads.format`.

**On its way** ([`DownloadsNow`](Sources/Downloads/DownloadsNow.swift), rows in [`DownloadsQueueRows.swift`](Sources/Downloads/DownloadsQueueRows.swift)): running downloads (as many at once as **Simultaneous downloads** allows), the ones waiting, and the ones that failed.

- A running one shows its phase, the percentage, and a bar of segments. While the file is converted the bar follows ffmpeg (`ffprogress [<videoID>].txt` in the staging directory), and a light runs along it as long as nobody knows how far it is. The caption names the format being made ("Converting to M4A…") and says "Converting audio…" until that is known.
- Waiting ones can be dragged into another order and taken out with their ✕.
- Failed ones stay, with the reason, until **Try again** or their ✕. They are rows of `downloadHistory` with a `failureReason` (v21), so they are still there after a restart.

**Pause** in the header keeps new downloads from starting; running ones finish. The queue is in memory and gone on quit; quit teardown calls `cancelAll()` synchronously so no spawned child is reparented to launchd.

Each running download has a model object of its own (`DownloadRowLeaf`), so progress redraws the small views that read it and no card. `DownloadsRowInvalidationTests` counts that.

Accessibility identifiers: `downloads.queue.activeRow.<n>` (title), `.cancelButton`, `.progress`; `downloads.queue.row.<n>` (title of a waiting one, 0 is the next to start), `.remove`; `downloads.failed.<n>` (title), `.reason`, `.retry`, `.forget`; `downloads.queue.pauseButton`, `downloads.queue.overflow`.

**What has arrived** ([`FinishedDownloads`](Sources/Downloads/FinishedDownloads.swift)): the finished downloads, newest first, from the GRDB `downloadHistory` table (v17). One whose file is in the library shows its cover, plays with a double-click, and has the whole song menu. The folder button opens Finder and goes dim when the file is gone. The menu has Reveal in Finder, **Download Again** (queues the link once more; the file is not deleted first) and **Remove from this list**. **Clear** forgets the whole list after a question, the failed ones as well. None of this ever touches a downloaded file.

Accessibility identifiers: `downloads.history.row.<n>` (title), `.revealButton`; `downloads.history.clearButton`, `.clearConfirm`, `.clearCancel`.

**Titles and pictures:** after `enqueue()` adds rows, `DownloadQueueService.decoratePendingRows` asks `YouTubeOEmbedClient` for each video (≤4 requests at a time). They fill in on the rows as they come. A lookup that fails leaves the link as the title. None of it delays the queue.

**Already downloaded:** once the paste is in the queue, the bar looks up in `DownloadHistoryRepository` how many of the links were downloaded before and says so ("You already downloaded N of these"). They are queued all the same.

Downloaded files land in the configured destination folder (default `~/Music/MacAMP Downloads`). That folder is **never** a library root and is never watched. Whether a finished file also enters the library is one switch — **Add finished downloads to my library** in **Settings ▸ Downloads** (`DownloadPreferences.autoImportEnabled`), which ships **OFF**. With it on, `DownloadLibraryImporter` runs a single `LibraryScanner.scan(.files([url]))` per finished item and ownerless-path visibility (`LibraryVisibility`) makes the result visible to every profile, since the destination belongs to no profile's roots. With it off **no scan runs at all** and the file stays a plain file in that folder until the listener adds the folder as a library root themselves.

**Player-surface integration:** with auto-import on, a completed download appears in Songs (and any other view covering ownerless paths) as soon as its scan lands; with auto-import off it appears in no view until the folder is added to the library. Either way, once a downloaded file *is* in the library the song row, tag editor, artwork display, EQ, and all other player surfaces treat it identically to any other library file. The "Added to your library" toast is gated on the same decision: `DownloadImportAnnouncement.announces(_:)` reads the importer's `nil` (auto-import off, no scan) as "say nothing", so MacAMP never announces an import that did not happen.

### Favourites ([`FavouritesView.swift`](Sources/FavouritesView.swift))

A `SongTable` in the order the listener drags it into, with a filter and Shuffle / Play all.
All favourites are read at once: only a whole list can be put in another order.

### Queue ([`QueueView.swift`](Sources/Player/QueueView.swift))

The songs the listener queued, to be dragged, removed or cleared, and under **After that** the
next fifty the player goes on to. The rows are `UpNextRow`, shared with the full player and the
foot of the right panel.

### Lyrics library ([`LyricsBrowserView.swift`](Sources/Library/LyricsBrowserView.swift))

Every song whose words are saved. Picking one shows them in the right panel without playing it.
**Find a line** opens the search panel, which also looks through saved lyrics.

### Search ([`Search/`](Sources/Search))

⌘F, the field at the top of the sidebar or its magnifying glass in the strip of icons open one
panel over the whole window ([`SearchPanel`](Sources/Search/SearchPanel.swift)). ↑ and ↓ move
the picked row, Return does what it says, Esc puts the panel away.

- **Songs** come from `SearchViewModel` (FTS5, ranked), five of them; **Show as a list** puts
  all of them in place of the screen ([`SearchResultsView`](Sources/Search/SearchResultsView.swift)),
  to pick, drag and play from. The list goes away when another screen is chosen.
- **Artists, albums and playlists** and **lines of lyrics**
  ([`SearchLookup`](Sources/Search/SearchLookup.swift)) are read at the same time, off the main
  thread; names that begin with the words come first. A line of lyrics opens the song at that
  line (`LyricsBrowseRepository.songs(singing:)`).
- **Do something** ([`SearchCommand`](Sources/Search/SearchCommand.swift)): every screen, Night
  drive, the sound, a new playlist and so on, found by any word of the name or the explanation.
  Karaoke and the assistant are only offered where they are switched on.

`SearchGroups.make` puts the panel's rows together and is plain, so it is tested without a
window (`SearchPanelTests`). Identifiers: `search.panel`, `library.searchField`, `search.close`,
`search.showList`, `search.nothing`, and `search.` plus the row's id.

### Now playing ([`NowPlaying/`](Sources/NowPlaying))

Opened with the cover or the title in the player bar, over the list and under the bar, so
everything on the bar keeps working. Always dark. Esc, **Close**, the cover again or any
sidebar row closes it. [`NowPlayingScreen`](Sources/NowPlaying/NowPlayingScreen.swift) puts
one of three faces on the same moving city
([`NightStageView`](../Shared/Sources/Stage/NightStageView.swift)); the choice, the tab and the
time of night are kept in [`NowPlayingState`](Sources/NowPlaying/NowPlayingState.swift).

- **Cassette** ([`NowPlayingDeck`](Sources/NowPlaying/NowPlayingDeck.swift) beside
  [`NowPlayingPanel`](Sources/NowPlaying/NowPlayingPanel.swift)). A playing playlist or album
  is a tape with two sides (`Tape` in PlayerCore: the split between two songs nearest to half
  of the playing time); a single song shows itself on the label. The reels carry as much tape
  as is left. **Turn over** plays the other side from its start. Two level meters follow the
  two channels (`VUScale`, `VUNeedle`, fed by `StereoLevel`) and obey the visualizer
  setting; a low window drops them first (`NowPlayingLayout`). The panel has **Lyrics**
  (click a line to play from it), **Up next** (the queue can be reordered and cleared, then
  what the list plays) and **Tapes** (the playlists; a click puts one in the deck).
- **Amplifier**, in the tube theme in place of the cassette
  ([`AmplifierDeck`](../Shared/Sources/Deck/AmplifierDeck.swift)): four large tubes that follow a
  quarter of the spectrum each ([`TubeGlowView`](../Shared/Sources/Deck/TubeGlowView.swift)), two
  meters and the cover. A key at the top swaps it for the cassette deck and back.
- **Night drive**: the picture alone with the line being sung. Its controls and the player
  bar slide away after 3.5 s without the pointer and come back when it moves, never while a
  menu is open or VoiceOver runs. Dawn, Sunset, Night, or Follow the clock.
- **Karaoke** ([`KaraokeStage`](Sources/NowPlaying/KaraokeStage.swift)), only while karaoke is
  switched on: the line being sung between the one before and the one after, filling word by
  word where the lyrics have word times. **Singer's voice** is the player bar's Karaoke key
  said the other way round; without a karaoke version the stage offers to make one.

Everything that moves is a plain AppKit view of layers that changes nothing but opacity,
position or angle, thirty times a second at most, and stops while nothing plays or nobody
can see the window. The city is painted twice, dark and fully lit
([`NightPicture`](../Shared/Sources/Stage/NightPicture.swift)); the music only fades one into the
other (`StageLights` in PlayerCore). With Reduce Motion the lights stand still, and nothing
turns or slides.

### Your listening ([`StatsView.swift`](Sources/StatsView.swift), [`Stats/`](Sources/Stats))

One page in two parts, because mixing them is how a statistics screen starts lying.

**What follows the period** (7 days / 30 days / 12 months / All time, in the header). The view model loaded every period in one pass, so switching costs no I/O.

- [`ListeningPanel`](Sources/Stats/ListeningPanel.swift) — a metal front with a sentence ("You listen most in the evening"), four figures (plays, time listened, heard to the end, skipped), and the plays by hour and by weekday as columns of lit segments ([`ListeningBars`](Sources/Stats/ListeningBars.swift)). The week begins where the listener's calendar says. With **Insights** on, a few sentences about the period, written once and again only on request (`StatsInsightsModel`). For All time a note says from which month on single songs and hours are known, while artists and genres are counted from the start.
- [`MostPlayedCards`](Sources/Stats/MostPlayedCards.swift) — the songs, with the curve of the parts that are replayed, and the most played artists and genres. An artist's name opens their page.

**The history** ([`ListeningHistory`](Sources/Stats/ListeningHistory.swift)), which ignores the period — a switch between three lists; one with nothing in it is not offered:

- **Recently played** — the last 50 plays, when, for how long, and whether they were skipped.
- **Most replayed** — ranked by replay affinity. Requires three full listen passes **or** one 1% slice heard three times (`ReplayHeatAnalysis.hasTrustworthyShape`), so a single sitting spent rewinding to the same passage still ranks.
- **Most played** — the library's own per-profile counters, which are older than the detailed history.

A double-click on a song plays it and the song menu is on every row, while its file is still in the library. A row whose song is gone keeps its place and its figures, and does nothing.

Accessibility identifiers: `stats.refresh`, `stats.hourChart`, `stats.weekdayChart`, `stats.insightsCard`, `stats.insights.refreshButton`, `stats.topSongs`, `stats.recentPlays`, `stats.history.recent` / `.replayed` / `.lifetime`, `stats.emptyState`.

### Right panel ([`RightPanel/`](Sources/RightPanel))

What the panel offers depends on where it stands (`NavigationModel.panelTabs`); `shownPanelTab` is the listener's last choice wherever that is offered, else the lyrics.

- **Album** ([`AlbumPanel`](Sources/RightPanel/AlbumPanel.swift)), on Albums and an artist's page, once an album is picked: cover, artist, year and length, Play, Shuffle, and the songs, which behave as in every other list.
- **Lyrics** ([`PanelLyrics`](Sources/RightPanel/PanelLyrics.swift)): the words of the playing song, or of the song picked in the lyrics library, which stand still.
- **About this song** ([`SongAboutView`](Sources/RightPanel/SongAboutView.swift), data in `SongAboutModel`): one page with the names as links, **Your listening** (plays, full listens, skips, first and last time, time listened), **Parts you replay** (`ReplayHeatCurve`, once the song clears `ReplayHeatAnalysis.hasTrustworthyShape`), what was written about the song, its artist and its album, and the tags, the audio format and the file.

At the foot, [`PanelUpNext`](Sources/RightPanel/PanelUpNext.swift) names the next three songs, or one in a low window, and leads to the Queue screen. It is left out beside an album and on the Queue screen itself.

### Assistant pane ([`Assistant/`](Sources/Assistant))

The `AssistantView` (`SidebarDestination.fixed(.assistant)`) is the primary AI surface. It holds the request field, the multi-turn chat transcript, the feed of past proposals and Library Health findings, and the inline error / fall-through notice layer. It is backed by `AssistantViewModel` (PlayerCore `ViewModels`), `LibraryChatViewModel` (PlayerCore `ViewModels`), and `AssistantFeedModel`.

**Chat surface** — `AssistantView` routes submissions through `submitRouted()`. When a conversation is available (Apple Intelligence ready, OR a cloud connector with library-browsing consent accepted), the message starts or continues a chat turn via `LibraryChatViewModel.send(_:)`. When chat isn't available (consent declined, provider not configured), the same button runs the single-shot ladder via `AssistantViewModel.submit(text:profileId:)` as before. One field, one button, two paths — the notice layer explains which ran and why.

`LibraryChatViewModel` (`@MainActor @Observable`) owns the multi-turn conversation:
- `messages: [LibraryChatMessage]` — the visible transcript. Each message carries `role` (`.listener` / `.assistant`), `text`, `events: [AssistantChatEvent]`, `proposalIds: [UUID]`, and a `failure` field.
- `isResponding: Bool` — set while a turn is in flight; the field is disabled.
- `send(_:)` never throws; every outcome (reply, tool activity, truncation, failure) becomes a row.
- `reset()` discards both the message list AND the engine — the tier owns the history (FM transcript / cloud actor), so clearing only the list would leave the model answering against a conversation the listener can no longer read.
- `cancelInFlight()` is called by `rebuildAI` / `rescopeAI` on provider or profile change.

The engine itself is a `LibraryChatEngine` — a struct of two `@Sendable` closures (`prewarm` / `send`) so it crosses the `@available(macOS 26)` and module-boundary constraints without a protocol. The shell builds it from `AppEnvironment.makeChatEngine(settings:toolbox:connectors:)` and wraps it in a `Result<LibraryChatEngine, LibraryChatFailure>`.

**Tool-activity rows** — `AssistantChatEvent.toolCall(name:)` and `.toolResult(name:summary:resultCount:)` appear as rows in the transcript. The shell keys a **localized caption** off the stable snake_case tool name (e.g. `"search_tracks"` → "Searched your library"); the `summary` field is model-facing text and is never rendered verbatim to the user. When `resultCount` is non-nil the row appends a count suffix using the inflected grammar key `app.assistant.chat.tool.resultCount` (`LibraryChatStrings.toolResultCount(_:)`) — "— ^[N result](inflect: true)" — so "1 result" vs "4 results" is automatic across all locales without a plural table. `everyToolHasItsOwnCaption` drives a test so a tenth tool without copy fails immediately.

**Answer first on a proposal turn.** `LibraryChatMessageRow.collapsesActivity(_:)` decides the layout: a turn that FILED A PROPOSAL renders **bubble → proposal card → suggestion links → a collapsed `DisclosureGroup`** holding every lookup caption and intermediate track list ("^[N lookup](inflect: true) behind this answer", `app.assistant.chat.lookups.summary`, identifier `assistant.chat.lookups.<index>`). A 43-track ask runs a dozen lookups, and those are provenance rather than content once a card states the result. A turn with NO proposal keeps the flat activity-first layout deliberately — there the track lists ARE the answer the three-sentence prose rule tells the model not to repeat. The decision is keyed on `proposalIds`, never on the resolver, so applying a proposal cannot spring the machinery back open. The disclosure's summary line is itself the toggle (a plain `Button` inside the label, with a pointing-hand cursor) — SwiftUI's disclosure label is inert, so the chevron used to be the only target.

**A discarded proposal keeps its card.** `AssistantView.chatProposal(_:)` resolves a turn's proposal against `ProposalStore` first and then against `DiscardedProposalStore` ([`Assistant/DiscardedProposalStore.swift`](Sources/Assistant/DiscardedProposalStore.swift)), which `ProposalPanel` records into immediately before it discards. So pressing **Skip** closes the panel without leaving the proposal among those that wait — and the card on the turn that proposed it stays, so the suggestion can be opened again. Re-opening re-files the proposal (`AppEnvironment.restoreDiscardedProposal(_:)`) because `AssistantViewModel.apply` refuses a handle the pending store does not hold. An **applied** proposal is never recorded, so its card still disappears: that playlist now exists. The shadow store is never persisted and is emptied by `LibraryChatViewModel.reset()` along with the download registry and status projection.

**Suggestion links** (`LibraryChatSuggestionList`, [`Assistant/LibraryChatSuggestionList.swift`](Sources/Assistant/LibraryChatSuggestionList.swift)) — `match_tracks` answers a batch with the tracks it found AND the songs it could not (`AssistantChatSuggestion`). A miss is not a playable row, so it renders as a link beneath the activity. Two kinds, drawn/spoken/identified apart because they make different promises: a **video** row (`play.rectangle.fill`) opens a `watch?v=` link that `YouTubeLinkResolver.validatedWatchURL` — AIConnectorKit's single sanctioned validator — accepted, and a **search** row (`arrow.up.right.square` plus a visible "search" tag) opens the fallback query this app composes from the miss's own two strings. `destination(for:)` re-runs the validator on every received link even though the enricher already did, so the rendering gate is structural rather than inherited; anything it turns down falls back to the search form. Ten rows show before an expander.

**Where a video link comes from — the model first, the search provider second.** `AppEnvironment.enriched(_:using:proposer:)` asks `ModelVideoLinkProposer` for the ids before it spends a web search: the provider that just named the misses is asked, through the `structuredCompletion` every connector implements, for each song's 11-character id (songs addressed **by index**, never by echoed title, so a re-spelled title cannot pair an id to the wrong row). Those ids go through `YouTubeLinkResolver.verify(_:proposedIDs:)` — the same shape → oEmbed → title-overlap gate a searched candidate passes — and only the songs that did NOT verify fall through to `resolve(_:)`, the rate-capped search path. This exists because the keyless search tier has a **daily cap**: once it answers HTTP 429 `daily_cap_reached` the resolver reads that as "no candidate" and every remaining song silently degrades to a search row, which is what a listener sees as "some links open the video, some open a search page". A model-supplied id costs nothing against that cap, and a hallucinated one fails the gate and degrades to exactly the search row it would have had anyway. Identifiers: `assistant.chat.suggestions.<msgIndex>.<toolIndex>` (the list), `….link.video.<rowIndex>` / `….link.search.<rowIndex>` (the rows), `….expander`. Context menu: **Copy Link**, which copies the row's destination character for character.

**On-device web pointer** (`LibraryChatWebPointer`, [`Assistant/LibraryChatWebPointer.swift`](Sources/Assistant/LibraryChatWebPointer.swift)) — a dismissible banner shown when the Web & Music Suggestions grant is on but the tier answering is the on-device one, which is never given the lookups. It states that plainly rather than letting the setting look broken. Identifiers: `assistant.chat.webPointer` (on the message `Text`, not the container) and `assistant.chat.webPointer.dismiss`.

**Chat message copy and text selection** ([`Assistant/LibraryChatMessageCopy.swift`](Sources/Assistant/LibraryChatMessageCopy.swift)) — every bubble in the transcript carries three copy affordances applied by the `chatMessageCopyAffordances(for:index:)` View extension:

- **`.textSelection(.enabled)`** — the platform-native path: drag to select part of a message, then ⌘C.
- **Context-menu "Copy"** — the discoverable path: right-click any bubble, choose Copy, and the whole message lands on the clipboard.
- **Hover-reveal copy button** — a top-trailing overlay button, opacity-hidden when not hovered (`.allowsHitTesting(false)` while invisible so it cannot intercept text selection), that copies the full message and posts a "Copied" toast via `ToastManager`. The button is attached above `.accessibilityElement(children: .combine)` so it remains its own AX element rather than folding into the bubble's label.

All three apply to `.listener` and `.assistant` bubbles. Neither requires a special runtime guard: an assistant bubble is built only inside `if !message.text.isEmpty`, and a listener row is minted from a trimmed non-empty send, so neither bubble can offer Copy on an empty string. `canCopy(_:)` names that structural gate so it is assertable in tests without a pasteboard.

`copyText(for:)` returns `message.text` verbatim — no trimming, normalizing, or truncating. The spoken accessibility label ("`<role>: <message>`") intentionally differs so VoiceOver role prefix never reaches the clipboard. `copy(_:)` is the only function that touches `NSPasteboard`; `copyText(for:)` is pure so tests drive it without clobbering the developer's clipboard.

Identifiers: `bubbleIdentifier(role:index:)` = `"assistant.chat.\(role.rawValue).\(index)"` where `role.rawValue` is `"listener"` or `"assistant"`, giving `assistant.chat.listener.<n>` and `assistant.chat.assistant.<n>` for the two bubble kinds. The Copy item identifier is derived: `"\(bubbleIdentifier(role:index:)).copy"` — never spelled independently, so renaming a bubble cannot leave the menu item pointing at nothing. Context-menu buttons take neither `.help` nor `.pointingHandCursor()` — the same exemption as "Copy Link": `NSMenu` rows do not receive `.onHover`, and the visible label already names the action.

**Per-turn failure banners** — when a turn produced no answer, the `assistantContent` builder adds a `failureBanner` row below any activity rows. The text is resolved by `LibraryChatFailureCopy.message(for:)` ([`Assistant/LibraryChatFailureCopy.swift`](Sources/Assistant/LibraryChatFailureCopy.swift)), which switches over `LibraryChatFailure` and calls `providerMessage(_:)` for the `.providerFailed` case. Accessibility identifier: `assistant.chat.failure.<index>`.

The failure-copy mapping table — what a listener reads for each case:

| `LibraryChatFailure` case | Listener action | Copy shown |
|---|---|---|
| `.unavailable(reason)` | none | `reason.message` (the tier availability table's own copy) |
| `.consentRequired` | accept consent | "This provider needs your permission to browse your library…" |
| `.providerFailed(.rateLimited)` — no wait stated | retry | "This provider is limiting requests right now. Try again shortly." |
| `.providerFailed(.rateLimited)` — with `retryAfter` | retry after | "…Try again in about `<Foundation units format>`." |
| `.providerFailed(.authExpired)` | sign in again | "…rejected its saved sign-in. Sign in to it again in Settings ▸ Assistant…" |
| `.providerFailed(.unreachable)` | check connection | "…could not be reached. Check your connection, then ask again." |
| `.providerFailed(.timeout)` | retry or shorten | "…did not answer in time. Ask again, or try a shorter request." |
| `.providerFailed(.httpStatus)` — with code | none | "…answered with an error (`<code>`)." |
| `.providerFailed(<unknown token>)` | none | generic (`failureAnswerFailed`) |
| `.answerFailed` | retry or rephrase | "The assistant couldn't answer that. Try again, or ask in a different way." |

Any `.providerFailed` row above additionally gets the provider's **own** explanation on a second line when one arrived — see the sanitized-detail contract below.

Three `ConnectorFailure` cases deliberately map to `nil` (falling back to `.answerFailed` copy) because no listener action exists behind them: `.unconfigured` cannot happen on a turn the routing matrix already cleared; `.malformedResponse` and `.cancelled` have no fix a listener can apply. The `retryAfter` duration is formatted by Foundation's `.units(allowed:width:maximumUnitCount:1)` — one unit only ("2 hours", not "1 hour 52 minutes"), locale-automatic.

**The sanitized-detail contract.** Two fields from an HTTP error cross the module boundary: the status **code**, and a **sanitized provider message**. `ConnectorFailure.httpStatus(_:body:providerMessage:)` carries the latter — the provider's own `error.message`, falling back to a top-level `detail` string, and *nothing else from the response*, trimmed and capped at `ConnectorFailure.maxProviderMessageCharacters` (200) by the single shared helper `ConnectorFailure.sanitizedProviderMessage(in:)`, which all four connectors (Anthropic, OpenAI, ChatGPT, Ollama) call at their `httpStatus` throw site. The `detail` spelling is the ChatGPT subscription backend's dialect and is **not** decoration: without it, `{"detail":"Unsupported parameter: max_output_tokens"}` reached a listener as a bare "(400)", which is how a total outage shipped undiagnosed (measured 2026-09-09). `ConnectorChatFailureMapping` copies it into `LibraryChatProviderFailure.detail`, and `LibraryChatFailureCopy.message(for:)` composes ONE `LocalizedStringResource` — the typed sentence, then `\n`, then the detail (`LibraryChatStrings.failureWithDetail(_:detail:)`, catalog key `app.assistant.chat.failure.detail`). The detail is a *second line* rather than part of the sentence because it is the provider's English and no catalog can translate it. A blank or absent detail renders exactly today's sentence; an unrecognised reason token still degrades to the generic copy **and** still shows the detail.

The response **body** remains deliberately unrepresentable in `LibraryChatProviderFailure` — there is no field that could carry one — so a raw payload, a URL, a header or a credential can never reach the screen. `ConnectorFailure.body` keeps its old "machine diagnostics only, never rendered" contract; `providerMessage` is the single named exception to that type's "nothing here is user-facing" rule. Scope: this path explains HTTP-error failures (the measured Claude 400). It does not apply to a truncated HTTP 200, which carries no error body at all.

**Library-browsing consent (v2)** — `AppSettings.libraryBrowsingConsentedConnectorIDs: Set<String>` records per-connector acceptance. The routing matrix reaches the consent branch only through `.connector`, so the on-device branch never reads the record. Declining writes nothing — `chatDeclinedProviderID` is `@State` on `AssistantView`, so:
- The sheet is not re-offered on every send (hostile).
- Leaving the pane and returning offers it again (not "never").
`LibraryChatConsentTests` pins all three values through identical inputs and demands one answer.

**What waits for a decision** ([`AssistantFeed.swift`](Sources/Assistant/AssistantFeed.swift)) — reads `ProposalStore.proposals` directly, so a suggestion stays in reach when its producer (a reset chat, a closed panel, or an MCP client) is gone from the screen. Suggested playlists and the mixes the assistant keeps up to date are cassettes (`assistant.card.pending.<uuid>`, `assistant.card.mix.<id>`), other changes are cards, and the number beside **Assistant** in the sidebar counts them. Opening one writes nothing.

**Request submission (single-shot, unchanged)** — `AssistantViewModel.submit(text:profileId:)` runs the four-tier ladder off-main. The UI disables the field while a request is in flight.

**Error banner and fall-through notice** — `AssistantStatusView` reads `AssistantViewModel.lastError` (typed failure: `noMatchingTracks`, `generationFailed`, `featureDisabled`) and `lastTierDiagnostic` (tier-level: `connectorUnavailable`, `connectorTimedOut`, `connectorFailed`, `modelFailed`). These are **orthogonal**: both can be set simultaneously. The notice copy is provider-agnostic because `AssistantTierDiagnostic` lives in PlayerCore. A connector predicate returning `false` records `.connectorUnavailable`; an absent or default connector does not.

**The suggestion panel** (`ProposalPanel`, [`Assistant/ProposalPanel.swift`](Sources/Assistant/ProposalPanel.swift)) — shows every AI proposal before any write, in the right panel, and is the only place that calls `apply`. `ProposalPreviewSections` lists the songs with a tick each, which writes to an **exclusion set** (everything starts ticked). `PlaylistOrganizeDiff.excluding(trackIds:)` pin-and-reflows the excluded ids out of the proposed order. The key that saves is off while nothing is ticked. Proposals beyond the preview cap stay included by construction — an id the preview never listed can never enter the exclusion set — and the panel says so. Changes to tags ask once more before any file is written. Several proposals are shown one after another (`NavigationModel.review(_:then:)`). Accessibility identifiers: `assistant.proposalList`, `assistant.applyButton`, `assistant.discardButton`, `assistant.review.close`.

**More Like This** — right-click a track and choose **More Like This (track title — artist)**. The menu item interpolates the seed track's title and artist so multi-selection or a sorted list doesn't leave it ambiguous which song it uses. Routes to `AssistantViewModel.moreLikeSeed(_:profileId:)`.

**Library check** (`LibraryCheckView`, [`Assistant/LibraryCheckView.swift`](Sources/Assistant/LibraryCheckView.swift)) — opened from its card on the assistant's screen. `HygieneDetailModel` runs three analyzers at open time and maps each finding to pre-built proposals (never in `body`). It has three sections (Duplicates, Genre spellings, Missing tags). Each finding has a **Look at it** button, which shows the proposal in `ProposalPanel`. Each section has a **Look at all** button which calls `hygieneProposals(for:)` over the whole category in one batch — three hundred untagged tracks produce ONE `.tagChangeSet`, not three hundred. `deconflicted(_:)` keeps only the first `.organize` per playlist in a batch (two competing membership rewrites on the same playlist conflict); the second group surfaces on the next reload. A duplicate finding that survives its own fix (`.playlistCleanups` becomes empty after apply) keeps its row but loses its button — the copy says "nothing left for MacAMP to change" — because the two copies are still on disk and this layer cannot propose deleting a file. Accessibility identifiers: `assistant.hygiene.reviewAll.duplicates`, `assistant.hygiene.reviewAll.genreSpellings`, `assistant.hygiene.reviewAll.missingTags`.

---

### Settings ([`Preferences/`](Sources/Preferences))

A screen of the main window ([`SettingsScreen`](Sources/Preferences/SettingsScreen.swift)): the kinds of settings on the left, those of the chosen kind in a metal case beside them. ⌘, and the last row of the sidebar open it, Esc and the button at its top right close it.

**Eight kinds** (`SettingsSection`) — General, Look, Library, Playback, Downloads, Karaoke, Listeners, Assistant. Identifiers: `preferences.section.<rawValue>` for a kind, `preferences.form` for the page, `setting.<id>` for a setting's row.

**Every setting is listed in [`SettingsCatalogue.swift`](Sources/Preferences/SettingsCatalogue.swift)** with its name, a line about what it does, and other words it may be looked for by. Rows can only be made from that list, so "Find a setting", which looks through all kinds at once, and the [search panel](#search-search) find every one of them. `SettingsCatalogueTests` holds the list to that.

**Look** ([`LookSettings.swift`](Sources/Preferences/LookSettings.swift)) decides how much of the picture is seen: night or day, how strong the artwork is, the colours taken from the cover, the lights that follow the music, the picture stepping back while a list is looked through ([`BrowsingWatch`](Sources/BrowsingWatch.swift)), and Night drive starting by itself after two minutes without a touch ([`IdleDrive`](Sources/NowPlaying/IdleDrive.swift)).

#### Assistant (Settings ▸ Assistant)

[`IntelligenceSettings.swift`](Sources/Preferences/IntelligenceSettings.swift) holds everything about the on-device AI assistant. The page is macOS-only.

**The main switch** (`intelligence.masterToggle`) says what the feature does. Below it stands the active tier — either Apple Intelligence readiness (`AssistantAvailabilityProbe`) or the selected connector's own state once one is chosen (`intelligence.availabilityStatus`). The status is read from `AssistantAvailabilityProbe.current(intelligenceEnabled:)` on appear and on every toggle flip — not in `body` — because the reading crosses into the system's language-model service. A fallback caption ("The heuristic tier still answers requests") appears for unavailable reasons other than the user switching the feature off manually.

**Who answers** ([`Preferences/IntelligenceProviderSetting.swift`](Sources/Preferences/IntelligenceProviderSetting.swift)) — the connector picker (`intelligence.connectorPicker`) bound to `AppSettings.selectedConnectorID`. All six entries are always present in `macampMac`: Apple Intelligence (default — picker tag `nil`), Ollama, Anthropic Claude, OpenAI, Claude Subscription, ChatGPT. Selecting a connector triggers `.task(id:)` which calls `provider.reload` to probe the live `ConnectorRegistry` and populate the status row (`intelligence.connectorStatus.<id>`) and the model picker (`intelligence.modelPicker`). The status row contains a **Set up…** button (`intelligence.connectorConfigure`) for credential connectors (opens `IntelligenceConnectorConfigSheet`) and a **Sign in…** button (`intelligence.connectorSignIn`) for OAuth subscription connectors (presents `ClaudeSignInSheet` or `ChatGPTSignInSheet` via `#if MACAMP_EXTERNAL_OAUTH`). A **Refresh** button (`intelligence.connectorRefresh`) re-probes status on demand. The connect-time consent sheet (`IntelligenceConsentSheet`) is presented modally from this section before any non-local connector's first request; it discloses the exact payload budget (`ConnectorPayloadBudget`: 600 characters, 64 genres, 50 artists). The section is `.disabled(!settings.intelligenceEnabled)` — the picker is inert while the master switch is off. Claude Subscription carries a `ClaudeCLICredentialStore` path: if the Claude CLI is signed in on this Mac, `OAuthCredentialEngine` detects and reuses it (displaying "Signed in via Claude CLI"), with a **Stop Using CLI Session** button that suppresses reuse for the life of the process without deleting the CLI's own credential.

**What it may do** — one toggle per `AIFeatureBundle`: NL Creation, Auto Mixes, Organization, Rediscovery, Insights, Hygiene. Each toggle has its own caption row. The whole section is `.disabled(!settings.intelligenceEnabled)` — individual bundle switches are inert while the master switch is off. Accessibility identifiers follow the pattern `intelligence.bundleToggle.<rawValue>`.

**Playback control** — a single toggle (`intelligence.playbackControl.toggle`) bound to `AppSettings.assistantPlaybackControlEnabled`. **Default ON.** When on, the four control tools (`get_playback_state`, `play_tracks`, `queue_tracks`, `transport`) are registered with the `LibraryToolbox` and the conditional instruction line is added to `LibraryChatInstructions`. When off, those tools are absent from every tier's published list and the instruction line is absent — a model is never told to call a tool it was not given. The caption states the default explicitly rather than hiding it (the rationale: typing "play it" into your own player's chat box is the instruction; the off-switch exists for a read-only assistant). `PlaybackControlWitness` (`macOS/Sources/Assistant/PlaybackControlWitness.swift`) is the `ToolboxPlaybackControlling` conformer that bridges the seam to `PlaybackCoordinator` and is injected at composition root. Accessibility identifier: `intelligence.playbackControl.toggle`.

**Audio analysis** — opt-in background audio-feature extraction (tempo, energy, brightness) that feeds the smart-playlist engine and mix generator. The section shows library coverage ("34% analyzed — 340 of 1,000 tracks"), current pass progress, and pause / resume / stop controls while a pass runs. Idle, it offers **two** start actions: **Analyze library** (`intelligence.analysisStart`) fills only the gaps — it is fingerprint-driven and correctly a no-op at full coverage — and **Re-analyze library** (`intelligence.analysisRescan`) discards every cached `trackAudioFeature` row and measures the whole library again, behind a destructive `confirmationDialog` (`intelligence.analysisRescanConfirm` / `intelligence.analysisRescanCancel`) whose copy states plainly that it decodes every audio file again and can take a long time. The rows are pure derived data, so deletion is the whole of the "force" mode — there is no second staleness rule to keep in step with `AudioFeatureCoverageReader`. Progress, pause, resume and stop behave identically for both passes.

**Music from beyond the library** ([`Preferences/IntelligenceWebSuggestionsSetting.swift`](Sources/Preferences/IntelligenceWebSuggestionsSetting.swift)) — "Suggest music beyond my library" (`intelligence.webSuggestions.toggle`), bound to the `AppSettings` pair `webSuggestionsEnabled` + `webSuggestionsConsented`. **Default OFF, and consent is never derived from enablement:** flipping the switch on presents `IntelligenceWebSuggestionsConsentSheet` first (`intelligence.webSuggestions.consent.{sheet,payload,acceptButton,cancelButton}`), which names both recipients, states that only song titles and artists leave (never files, paths, playlists or listening history), and says plainly that the lookups happen **only while a cloud provider is answering — the on-device assistant is never given them**. Declining leaves both flags off. A sheet of its own (`intelligence.webSuggestions.keys`) has two **optional** Keychain-backed key fields (`intelligence.webSuggestions.keyField.<slot>`, with `…saveKey.<slot>` / `…removeKey.<slot>`) for the search provider and the video Data API: both services run keyless by default, and a key only raises the provider's own rate limit — it changes nothing about what is sent. Keys live in `KeychainSecretStore`, never in `UserDefaults`. The section is `.disabled(!settings.intelligenceEnabled)`.

`IntelligenceSettings` reads `AppEnvironment` for the coordinator and `AppSettings` for all toggle bindings. It does NOT add a `.onChange` for `intelligenceEnabled` to fire a graph rebuild — `AppEnvironment` owns that via `withObservationTracking`; a change handler would rebuild the graph twice per flip.

#### External access (Settings ▸ Assistant)

[`IntelligenceExternalAccessSetting.swift`](Sources/Preferences/IntelligenceExternalAccessSetting.swift) surfaces `MCPExternalAccessModel` (`@MainActor @Observable`) to the user.

The switch stands on the page; the rest is in a sheet of its own (`intelligence.externalAccess.setUp`):

- **Allow external access** toggle (`intelligence.externalAccess.toggle`) — bound to `AppSettings.externalAccessEnabled`. Off by default. The first time this is turned on, `ExternalAccessDisclosure` is presented modally before the server starts: it explains that MacAMP cannot identify which program connects, and forwards the per-result caps from `ToolProfile.external` (100 rows, 16 KB). The toggle is `.disabled(!settings.intelligenceEnabled)` — external access requires the master switch.
- **Allow control access** toggle (`intelligence.externalAccess.controlToggle`) — bound to `AppSettings.externalAccessControlEnabled`. **Default OFF.** When off, the four control tools are absent from the MCP tool list entirely — a client that names one receives an unknown-tool error that enumerates only the ten metadata tools, so the control surface cannot be discovered. When on, those four tools are appended to the list and a disclosure caption states plainly that a connected program can start and stop playback. The toggle is only visible when external access is enabled. Accessibility identifiers for the control disclosure: `intelligence.externalAccess.consent.control`.
- **Port** field (`intelligence.externalAccess.port`) — bound to `AppSettings.externalAccessPort`. Default 46114. An out-of-range stored value degrades to the default without crashing.
- **Address** row (`intelligence.externalAccess.address`) — `http://127.0.0.1:<port>`, shown in monospaced text when the server is running.
- **Status** row (`intelligence.externalAccess.status`) — reflects `MCPServerStatus`: `.stopped`, `.running(port:)`, `.portUnavailable(port:)`, `.failed(reason:)`. A failure reason appears as a secondary caption (`intelligence.externalAccess.failureReason`).

**`MCPExternalAccessModel`** is the composition root's `externalAccess` property — a `lazy var` that **outlives** the `AIStack`. The AI graph is rebuilt on provider change, model change, profile switch, and master-toggle flip; an MCP server rebuilt alongside it would drop every connected external client for reasons unrelated to external access. `AppEnvironment.connectExternalAccess(settings:)` wires the model to `AppSettings` changes; `apply(settings:)` is the single place all four switches (`intelligenceEnabled`, `externalAccessEnabled`, `externalAccessConsented`, `externalAccessControlEnabled`) are read.

**Tool count by grant state:** ten metadata tools when `externalAccessControlEnabled` is false (the default); all fourteen when true (`tools/list` returns `[…the first nine…, get_playback_state, play_tracks, queue_tracks, transport, match_tracks]` — `match_tracks` is registered after the control block, so the grant appends rather than renumbering). `MCPControlGrantTests` pins this matrix and the unknown-tool enumeration so a grant-state mismatch fails a test rather than going to wire.

**`MCPLibraryServer`** (actor) binds to `127.0.0.1:<port>` via `NWListener` with `requiredLocalEndpoint`. No silent fallback port — a busy port becomes `.portUnavailable` in the status row, because the address shown in the pane must be accurate. `allowLocalEndpointReuse` is `false`.

**The transport is stateless.** `MCPHTTPConnectionLoop` gives every accepted TCP connection its own (`MCP.Server`, `StatelessHTTPServerTransport`) pair, built by `MCPServerFactory.make(source:)` / `MCPServerFactory.transport(port:)` and torn down when the socket closes. There are no sessions: **no `Mcp-Session-Id` is minted or required**, **GET and DELETE answer 405** (`Allow: POST`), responses are **plain `Content-Length`-framed JSON** rather than SSE, and every POST is self-contained — `tools/call` is served on a brand-new connection with no prior `initialize`. The pair is connection-scoped rather than shared for two verified SDK reasons: `Server`'s built-in `initialize` handler refuses a second initialize (`-32600 Server is already initialized`, *not* gated on `Configuration.strict`), and `StatelessHTTPServerTransport` keys its response waiters by the client's own JSON-RPC id, so two clients that both number a request `1` would collide. The validation pipeline is the SDK's stateless default with origin validation pinned to the bound port (`OriginValidator.localhost(port:)`); `AcceptHeaderValidator(mode: .jsonOnly)` requires `application/json` to be *named*, so the `application/json, text/event-stream` pair every real client sends is served. Accessibility identifiers for the disclosure: `intelligence.externalAccess.consent.{sheet,payload,acceptButton,cancelButton}`.

**`AIStack`** gained one member: `let externalToolbox: LibraryToolbox`. The toolbox is read at call time through a closure (`MCPToolboxSource.currentToolbox`), never captured — so a profile switch replaces the `AIStack` and the next `tools/call` finds the incoming profile's scope automatically.

#### Updates (Settings ▸ General)

Two settings in [`GeneralSettings.swift`](Sources/Preferences/GeneralSettings.swift) are the macOS-only Sparkle surface:

- **Update channel** picker — Stable / Beta, bound to `AppSettings.updateChannel`. The value feeds `SparkleUpdaterDelegate.allowedChannels(for:)`: Stable → `[]` (untagged appcast items only), Beta → `["beta"]`. A caption warns that beta builds may be less stable.
- **Check for Updates…** button — calls `UpdaterModel.checkForUpdates()`, which runs a *verbose* user-initiated check (reports "up to date" and network failures, unlike the silent scheduled one). `.disabled(!updater.canCheckForUpdates)`, mirrored from `SPUUpdater` via KVO. Accessibility identifier: `preferences.updates.checkButton`.
- **Automatic checks have no toggle.** `SUEnableAutomaticChecks` in `Info.plist` opts in up front; the pane only carries a caption stating that background checks happen.

`MacAMPApp` builds exactly one `SPUStandardUpdaterController` in its `init()` and injects the `UpdaterModel` façade into the environment. `UpdaterModel.preview` is inert (no updater attached), so previews and tests never touch the network.

#### Karaoke (Settings ▸ Karaoke)

[`KaraokeSettings.swift`](Sources/Preferences/KaraokeSettings.swift) contains:

- **Toggle** — "Karaoke mode" (`settings.karaoke.toggle`), bound to `AppSettings.karaokeEnabled`.
- **Quality picker** — Standard (256 kbps AAC) / High (24-bit ALAC), bound to `AppSettings.karaokeQuality`. Applies to new renders only.
- **Cache location** — `NSOpenPanel`-backed path picker (plain path, never a security-scoped bookmark). **Choose...** / **Reset to Default**. A folder that overlaps any profile's library roots (bidirectionally) is rejected.
- **Limit cache size** toggle + 1/2/5/10 GiB cap picker, bound to `AppSettings.karaokePruneEnabled` / `AppSettings.karaokeCacheCapBytes`.
- **Cache size readout** — `LabeledContent` showing current size via `ByteCountFormatStyle`.
- **Clear button** — "Clear Karaoke Cache", disabled while clearing.

The pane is macOS-only. iOS builds compile the `AppSettings` keys for compatibility but the UI is not present.

#### Downloads (Settings ▸ Downloads)

[`DownloadsPreferences.swift`](Sources/Preferences/DownloadsPreferences.swift) configures the YouTube downloader. The page is macOS-only; iOS builds compile the `AppSettings` keys for compatibility but the UI is not present.

- **Destination folder** — `NSOpenPanel`-backed path picker. Default `~/Music/MacAMP Downloads`. A folder that overlaps the karaoke instrumental cache (bidirectionally) or any of MacAMP's own Application Support / Caches locations is rejected. The rejection is enforced by `DownloadsDestinationRejection.reject(_:karaokeCacheDirectory:)`, which runs the three gates in order (app-internal → karaoke-overlap → writability probe) because the writability probe creates the directory and must not create it inside a refused location. The destination is NOT a library root and is never watched.
- **Add finished downloads to my library** toggle (`preferences.downloads.autoImportToggle`) — bound to `AppSettings.downloads.autoImportEnabled`, **default OFF**. On: each finished item is imported individually via `LibraryScanner.scan(.files([url]))` on its `after_move` path, and a caption says so. Off: nothing is scanned, so a downloaded track lands on disk and appears nowhere in the app — the one failure this switch can cause, and one a listener cannot diagnose, so the off-state notice (`preferences.downloads.autoImportOffCaption`) names both exits: this toggle, or adding that folder in Settings ▸ Library.
- **Simultaneous downloads** Picker (`preferences.downloads.concurrencyPicker`) — bound to `AppSettings.downloads.maxConcurrent`, range 1–4, **default 3**. Controls how many yt-dlp processes run in parallel. The tooltip (`downloadsConcurrencyHelp`) reads "How many downloads transfer at the same time." A caption below (`downloadsConcurrencyCaption`) explains the honest tradeoff: more transfers share your connection and can prompt YouTube to slow down or temporarily refuse requests from your IP; if downloads start failing, set it back to 1; a change applies to downloads that start from now on. Absent ≠ 0: the key is stored as an Optional integer and a missing entry resolves to the default (3) rather than to 0, so an install that predates this key gets the correct default without a migration.
- **Container** picker — M4A *(default)* / MP3 / Opus / FLAC, bound to `AppSettings.downloads.audioFormat`. Controls the yt-dlp `--audio-format` argument.
- **Quality** picker — Best *(default)* / High / Medium, bound to `AppSettings.downloads.audioQuality`. Disabled for FLAC (lossless has no quality setting). Note: for YouTube opus sources yt-dlp remuxes (stream-copies) rather than re-encoding, so this setting is inert for those items.
- **Engine version** row — displays the installed yt-dlp version (`YYYY.MM.DD` tag) and a staleness indicator (stale after 90 days). **Check for updates** (`preferences.downloads.engineCheckButton`) probes the GitHub Releases API for a newer version. **Update** (`preferences.downloads.engineUpdateButton`) downloads, SHA-256-verifies, swaps, and validates the new binary; it rolls back automatically if the swapped binary fails its own `--version` check. Both buttons are disabled while any download is active (`DownloadToolManager.isUpdateDeferred()`).

#### Listeners (Settings ▸ Listeners)

[`ListenerSettings.swift`](Sources/Preferences/ListenerSettings.swift) shows a card per listener; switching to one or changing one happens on the "Who's listening?" screen, which also asks for the PIN ([`ListenerRequest`](Sources/Profiles/ListenerRequest.swift)). Below it a listener can be saved to a file or read from one. Export writes a `.macampprofile` file via `NSSavePanel`; import reads one via `NSOpenPanel`. Both panels use `#if DEBUG` launch-environment seams (`UITEST_ARCHIVE_EXPORT_DIR`) so XCUITest can drive them without a modal `runModal()` block.

---

## 7. Player bar

[`PlayerBarView.swift`](Sources/PlayerBarView.swift) — height **118**, one slab of
brushed metal (`MetalSurface`): black in dark appearance, silver in light. The
[hi-fi parts](../PlayerCore/Sources/DesignSystem/Components/HiFi) it is built from
(metal, glass, keys, lamps, faders, wave) live in PlayerCore's design system. From left
to right ([`Player/`](Sources/Player)):

| Zone | Contents |
|---|---|
| **Profile** | `ProfileAvatarButton`, only while profiles are switched on. |
| **Transport** ([`PlayerBarTransport.swift`](Sources/Player/PlayerBarTransport.swift)) | previous · **play/pause** · next, inside one long neon tube (`HiFiTube`). It burns in the cover's colour while a song plays and goes grey when it is paused. |
| **Song** ([`PlayerBarIdentity.swift`](Sources/Player/PlayerBarIdentity.swift)) | On the same black glass as the display. Cover (76 pt, 54 in a small window) and title (up to two still lines, full title in the tooltip), both opening the full player ([Now playing](#now-playing-nowplaying)) · artist (`ArtistLink`) · gold format line ([`SignalPathButton`](Sources/Player/SignalPathButton.swift)), which opens the signal path · heart, in step with the hearts in the lists through [`FavouriteChange`](Sources/FavouriteChange.swift). |
| **Display** ([`PlayerBarDisplay.swift`](Sources/Player/PlayerBarDisplay.swift)) | Black glass in both appearances: elapsed clock · the song's own loudness as a wave to click and drag in, over a ruler in minutes · remaining time · live spectrum ([`InlineSpectrumView.swift`](Sources/InlineSpectrumView.swift), when enabled and there is room). |
| **Extra keys** ([`PlayerBarExtras.swift`](Sources/Player/PlayerBarExtras.swift)) | shuffle · repeat (off → all → one) · karaoke (while the setting is on) · **Sound**, which opens the Sound screen, inside a thinner tube that is not lit. A key that is on glows. |
| **Volume** ([`PlayerBarVolume.swift`](Sources/Player/PlayerBarVolume.swift)) | Below the extra keys and as wide as they are: a key for silence, a `HiFiFader`, its figure. Click it, drag it, or turn the wheel over any part. |

**Widths.** [`PlayerBarLayout`](Sources/Player/PlayerBarLayout.swift) holds every
measurement as plain numbers and is tested in both themes from the minimum window width
up. Below 1320 pt and again below 1100 pt the cover, keys and volume shrink. No control is
ever dropped. The live spectrum steps aside when it would squeeze the wave below 170 pt.

**In the tube theme** the same bar stands between walnut cheeks: glass tubes with brass
caps around the keys, the clock in number tubes
([`NumberTubes.swift`](Sources/Player/NumberTubes.swift)), the wave printed on a lit dial
with a red needle, and a magic eye
([`InlineSpectrumNSView+Eye.swift`](Sources/InlineSpectrumNSView+Eye.swift)) in place of
the spectrum.

**The wave.** `SongWaveViewModel` asks
[`WaveformService`](../PlayerCore/Sources/Services/Waveform/WaveformService.swift) for
the playing song's loudness curve. Each file is read once, in the background, and
remembered in the caches folder (`MacAMP/Waveforms`). Until the curve is there the
display shows a flat line that can already be clicked and dragged in.

**The gold bar** under the wave marks the part this profile plays most
(`SongWaveGeometry.hotspot`), under the same evidence rule as the replay heat overlay:
`totalPasses >= 3` **or** some 1% slice heard 3+ times. Its stretch of the ruler
carries the "Most Replayed" tooltip.

**Redraws.** `PlayerBarSeek` is the only part that reads `elapsed`, so the 0.5 s tick
redraws the wave and its two clocks and nothing else.

**Sound** ([`SoundScreen.swift`](Sources/Player/SoundScreen.swift)) is the screen behind the
Sound key: what the sound goes through right now on black glass, the ten faders with the
curve they make and their presets
([`EqualizerBoard`](Sources/Player/EqualizerBoard.swift)), the filters for headphones
([`HeadphoneSheet`](Sources/Player/HeadphoneSheet.swift)), balance, crossfeed and gapless
playback. The filters and whether they are on are kept between starts
([`AppEnvironment+ParametricEqualizer.swift`](Sources/AppEnvironment+ParametricEqualizer.swift)).

**Lettering.** Clocks, ruler and format line use Play, in the tube theme Josefin Sans
(`designTokens.display`), both bundled in
[`Shared/Fonts`](../Shared/Fonts) under the SIL Open Font License.

#### Karaoke key ([`Player/KaraokeButtonSpec.swift`](Sources/Player/KaraokeButtonSpec.swift))

The key in the player bar (`KaraokeKey`) exists only while the karaoke setting is on. It
takes its icon, tooltip, action and identifier from `KaraokeButtonSpec`, the one
exhaustive switch over `PlayerViewModel.karaokeButtonState`. The karaoke stage of
[Now playing](#now-playing-nowplaying) reads the same state for its own words.

| State | Glyph | Lamp on the key | Behavior |
|---|---|---|---|
| `hidden` | — | — | Setting is OFF; the button does not exist |
| `disabled(reason)` | `microphone`, greyed | off | Model unavailable (App Store build, fresh clone, load failure); `reason.message` as tooltip |
| `renderable` | `mic.badge.plus` | off | No instrumental yet; click to schedule a render on demand |
| `preparing(Double)` | `microphone` | off; a line along the key's lower edge fills | Render in progress for the current track |
| `ready` | `microphone` | amber | Instrumental cached; press turns karaoke on |
| `active` | `microphone.slash` | cover colour, key lit | Instrumental is playing; press turns karaoke off |

In a wide window the bar's key shows its name and lamp instead of the glyph. The
identifiers are `player.karaokeButton.` plus the state's name.

Render progress is read by a leaf view of its own (`KaraokeKeyProgress`), so an update
redraws the line and nothing around it. It takes no clicks and does not animate by
itself, so there is nothing to switch off under Reduce Motion.

#### Karaoke ready list — Remove Karaoke Version

The **Karaoke** screen (`KaraokeReadyListView`) is a `SongTable` with a filter; whatever is played from it plays without the singer. It supports per-entry removal. Right-click a row (or a multi-row selection) and choose **Remove Karaoke Version** to delete the cached instrumental(s). The action is multi-select-aware: all selected rows are processed in one batch. A karaoke version currently in use (pinned by the coordinator or render service) is kept; the toast message reports the outcome explicitly:

- All removed: "Removed N karaoke versions"
- Some kept: "Removed N karaoke versions; the one in use was kept"
- All kept: "Kept — this karaoke version is in use"

Removal emits the cache change-seam exactly once per batch, so the ready list and sidebar badge update in a single pass.

The **Karaoke Queue** screen ([`KaraokeQueueView`](Sources/KaraokeQueueView.swift), cards in [`KaraokeQueueCards.swift`](Sources/KaraokeQueueCards.swift)) shows the version being made with its progress, and the ones waiting, which can be dragged, started at once or taken out. The button in the header says what it would do: **Pause** while the queue works, else **Resume**, also after it stopped because the disk was full.

The inline mic icon on track rows (`trackRow.karaokeRender`, a11y id) schedules a render without playback; it is enabled only when karaoke is available, the track has no ready instrumental, and it is not already rendering.

---

## 8. Menu bar & visualizer

### Menu-bar mini player ([`MenuBarView.swift`](Sources/MenuBarView.swift))

A cut-out of the player, 360 pt wide: the MacAMP picture with the song on it, the line being
sung, and below it the same brushed metal, glass display, keys and slider as at the foot of
the window. It is made of the player bar's own parts, so whatever is done here is the same
thing there. At its foot: open the window, quit.

It never shows the live spectrum, because opening it must not wake up the audio tap and the
graphics chip. `.menuBarExtraStyle(.window)` makes the content anew on each opening, so
everything is read once per opening. Night or day is set on the window itself:
`preferredColorScheme` does nothing in the window of a menu bar extra.

### Visualizer

The player bar and the full player use [`InlineSpectrumHost`](Sources/InlineSpectrumView.swift).
Each instance draws through `InlineSpectrumNSView` and shares the selected mode through the
visualizer model.

The full player's fourth face ([`VisualizerFace`](Sources/Visualizer/VisualizerFace.swift)) is
the sound in lights in front of the MacAMP picture, drawn with Metal
([`StageShaders`](../PlayerCore/Sources/Visualizer/StageShaders.swift)) in the two colours taken
from the cover, with a key for each of its kinds (`visualizer.mode.<mode>`) and one for the full
screen. The keys leave while nothing is touched. The search finds it too: "Show the visualizer".

---

## 9. Visual language summary

- **A hi-fi on the MacAMP artwork.** The picture fills the window; what is read or used stands on it as dark glass, brushed metal, keys and lamps ([hi-fi parts](../PlayerCore/Sources/DesignSystem/Components/HiFi)). Gold marks what is chosen, and two colours taken from the cover light what is live.
- **Night and day.** Black metal over `Splash`, or silver over `SplashDay`. Displays are black glass in both.
- **Tubes.** The other theme is a tube amplifier, always dark: warm metal over `SplashTube`, brass, and amber dials that are lit behind what is chosen or playing (`.litDial`), with everything on them printed dark. It takes no colours from the cover.
- **Lettering.** The system's own typeface everywhere, Play only on displays (Josefin Sans there and in headings in the tube theme). No condensed or slanted faces.
- **Animation:** hover fills & toggles `quick (0.18)`; transitions `standard (0.30)`; theme changes `expressive (0.5)`; springs for toasts/overlays; spectrum bars use interpolating springs. All respect reduce-motion. Whatever moves for as long as a song plays is handed to Core Animation once, like the bars on the playing song ([`PlayingBars`](Sources/Songs/PlayingBars.swift)): a repeating `symbolEffect` is drawn anew inside the app for every frame and took a quarter of a core.
- **SF Symbols** (never bundled art): transport `play.fill`/`pause.fill`/`shuffle`/`repeat`(`.1`)/`backward.fill`/`forward.fill`/`speaker.wave.2.fill`; nav `sidebar.leading`/`sidebar.trailing`/`chevron.*`; media `music.note`(`.list`)/`heart`(`.fill`)/`square.stack`/`person.2`; state `exclamationmark.triangle.fill`/`externaldrive.badge.xmark`; actions `plus`/`trash`/`pencil`/`square.and.arrow.up`/`.down`/`magnifyingglass`/`xmark.circle.fill`/`slider.vertical.3`/`waveform`/`gearshape`/`globe`/`macwindow`/`power`.

---

## 10. Responsive behavior & interaction

- **Constraints:** window `minWidth 880` / `minHeight 560`; sidebar 224, or a strip of 78 below 980 pt; right panel 324; grids fill the width with as many covers as fit.
- **Adaptive hiding:** the genre menu hides with ≤1 genre; the player bar keeps every control at every width and gives up key names, cover size and the live spectrum instead ([`PlayerBarLayout`](Sources/Player/PlayerBarLayout.swift)).
- **Dynamic Type:** all fonts scale; spacing tokens scale with them; fixed artwork sizes (56/120/280, and 54/80 in the player bar) hold.
- **Interaction:** multi-select (⇧- and ⌘-click), right-click menus with a double-click primary action, destructive actions in `danger`; drag and drop to put playlists, favourites, the queue and waiting downloads in order, to drop songs on a playlist, and to import files; hover states (play buttons on covers, pointing-hand cursors); overlays transition from their originating edge.

---

## Related

- **Portable core logic:** [`PlayerCore/README.md`](../PlayerCore/README.md)
- **Design tokens & components (source):** [`PlayerCore/Sources/DesignSystem`](../PlayerCore/Sources/DesignSystem)
- **iOS shell (WIP) + feature-parity matrix:** [`iOS/README.md`](../iOS/README.md)
- **Project overview / build & test:** [root `README.md`](../README.md)
- **End-user feature guide:** [`docs-site/content/docs/`](../docs-site/content/docs/)
- **Engineering contract:** [`.opencode/skills/macamp/SKILL.md`](../.opencode/skills/macamp/SKILL.md)
