# Changelog

All notable changes to **Sona** are documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.6.0] - 2027-01-01

### Added
- **Comprehensive Listening Statistics redesign**:
  - **Dynamic hero summary & Shore backdrop**: highlights total listening duration with animated counter transitions, unique track and artist counts, and a calm Shore wave header colored from the selected period's top album (respecting fixed color themes, live GPU backdrop preferences, and pausing GPU work when scrolled off-screen).
  - **Flexible date & account filtering with period comparisons**: filter by **Today**, **7 Days**, **30 Days**, **3 Months**, **12 Months**, **All Time**, or a **Custom Date Range** calendar combined with per-account or All Accounts views, with period-specific comparison descriptions, directional indicators, detail tooltips, and readable duration/play deltas for `>500%` jumps.
  - **Interactive analytics visualizations & insights**: four summary KPI cards (**Total plays**, **Daily average**, **Longest streak**, **Completion rate**), daily/weekly/monthly activity charts with clickable drill-down modals, top tracks/artists/albums rankings with **NEW**, **RETURNING**, and rank-movement badges plus expandable Top 50+ full lists, **Listening Habits** (24-hour chart & 7×24 interactive heatmap with hover glow and tap animations), **Listening Discoveries**, **Listening Memories** & **Musical Time Machine** calendar, **Colors of Your Music** monthly palettes, searchable/filterable **Recent Sessions**, and one-click **Create playlist from top tracks** / **Replay period**.
- **Local Music support & Windows drag-and-drop (`Library → Local`)**: scan local folders for `.mp3`, `.flac`, `.wav`, `.m4a`, `.aac`, `.ogg`, `.opus`, `.wma`, and `.webm` files, read embedded audio tags and cover art, browse by **Songs**, **Artists**, or **Albums**, play directly alongside your YouTube Music library, and drag audio files or entire folders straight from File Explorer onto **Library → Local** to import them automatically.
- **Paginated YouTube Music Listening History in Library**: restored the YouTube Music listening history section with automatic scroll-to-load pagination, duplicate-request prevention, stale-response protection across account switches, and connection-error retry.
- **Full 7-language localization**: localized all new Statistics, Local Music, Library, comparison, and error strings across English, Turkish, Spanish, German, Portuguese, French, and Russian.

### Improved
- **Faster Statistics switching & lower main-thread latency**: moved heavy analytics aggregation into background workers, reduced redundant SQLite queries, cached heatmaps/tooltips and monthly color palettes, and prevented unnecessary simultaneous cell animations.
- **Cleaner, focused Library interface**: streamlined the Library **All** tab, removed the redundant **Pinned** sub-filter across Playlists/Albums/Artists, and simplified layout controls to **Large cards** and **List view** (cleanly migrating legacy layout preferences).
- **Accurate artist, track, and provenance-based album matching**: unified artist identity resolution (preventing duplicate splits for the same artist while preserving real artist names containing commas or punctuation), unified track metadata resolution so a single bad play never overwrites a song's real title, and implemented source-aware album resolution supporting multi-artist/soundtrack/compilation albums, multi-disc releases, and local albums sharing a name with a playlist while preventing playlist names from leaking into album stats.
- **Consistent local-timezone statistics boundaries**: unified daily, weekly, monthly, hourly, heatmap, calendar, and custom-range calculations around local-timezone `[start, end)` boundaries with midnight-spanning session splitting and strict bucket clamping so every chart bar, tooltip, and drill-down shows identical totals.

### Fixed
- **Home "Listen again" (`Yeniden dinleyin`) 3× self-refresh and unrelated ambient albums**: preloaded local recent sessions on Frame 0, resolved verified album metadata directly from meaningful local sessions (filtering out playback errors and short skips), batched background Home continuations into a single notification, and restricted remote YouTube history fallback to fresh installs.
- **Quick Access momentary flash/swap on startup**: anchored cached Page-1 Quick Access items across silent post-splash background refreshes (updating immediately on manual Refresh, account switch, or mood filters), prioritized personal replay shelves (`Listen again`, `Replay`, etc.) ahead of `Quick picks`, preserved SQLite cover artwork for local session fallbacks, keyed Quick Access cards with `keepPreviousOnChange`, and prevented compact `TrackArtwork` tiles from flashing blank when YouTube refreshes signed `?sqp=` thumbnail query tokens.
- **Stale account and timeframe leakage on Statistics query failures**: separated requested vs. committed account/timeframe state so failed queries display a clean localized error state with working **Retry** and never fall back to displaying a previous account's or period's statistics.
- **Playlist editor out-of-order cover drop race**: guarded asynchronous cover image drops with a request sequence counter so a slower earlier drop can never overwrite a newer cover selection.

## [1.5.1] - 2026-12-31

### Improved
- **Sleep Timer in the playing track menu with stop time & `+10 min` extension**: moved the Sleep Timer out of the bottom player bar and placed it cleanly at the 3rd row of the currently playing track's three-dot (`⋮`) menu, added the exact wall-clock stop time (for example, *"Music stops at 03:47"*) while a timer is active, and added a `+10 min` quick extension button alongside `+5 min` across all 7 languages.
- **Expressive morphing Play/Pause button**: upgraded the Play/Pause button in the bottom player bar and compact Now Playing screen to smoothly morph between a full circle while paused and a soft rounded square while playing, with tactile press feedback and automatic respect for Performance Mode and reduced-motion preferences.

### Fixed
- **Quick Access rapid reshuffling & irrelevant recommendations on startup and refresh**: prevented background Home continuation pages from triggering repeated Quick Access rotations on app launch and manual refresh, and restricted Quick Access to personal Page-1 shelves (`Listen again`, `Quick picks`, etc.), local listening history, YouTube Music history, and liked tracks so unrelated discovery shelves (Trending, Community, Shows) no longer leak into Quick Access.

## [1.5.0] - 2026-12-31

### Added
- **Customizable Home layout editor (`Edit Home`)**: hovering or focusing **Settings** in the sidebar smoothly reveals a nested **Edit Home** drawer action (with a short hover delay to prevent accidental bounce) that opens a dark-island layout editor to toggle and drag-reorder Home shelves with preserved positions, reset to defaults, and exit cleanly via **Done** or `Esc`.
- **Optional Home mood filters (off by default)**: added a dedicated **Mood filters** toggle at the top of **Edit Home** (disabled by default and persisted per profile) that displays YouTube Music mood and genre filter chips above your Home feed to narrow discovery on click and restore the normal feed on a second click.
- **Smart local Home shelves & persistent YouTube Music shelf catalog**: added 7 smart local shelves powered by your listening history, likes, statistics, and pins (**Highlights**, **Listen again**, **Your artists this week**, **Heavy rotation**, **New from your artists**, **Around this time**, and **Shortcuts**), background Home continuation discovery that remembers previously seen YouTube Music shelves (keeping absent shelves editable with a *"Not in today's feed"* note), and visual 4-card stacked cover, circular artist avatar, icon, and music-note placeholder previews.
- **Bottom player bar Sleep Timer**: added a crescent-moon sleep timer trigger to the left of the elapsed timestamp (mirroring `⋮`) with a high-contrast tabular corner badge (`15`, `<1`, `2h`/`2s`/`2ч`, or track-end glyph), live remaining-time tooltip, and an anchored obsidian popover offering `15 min`, `30 min`, `45 min`, `1 hour`, **End of track**, a custom `5–180 min` slider/stepper, `+5 min` quick extension, and **Cancel timer**. Timed countdowns stay active across track changes, smoothly fade volume out over the final 5 seconds before pausing, and immediately restore your original volume afterward (or on mid-fade cancel/extend); **End of track** clears gapless preloading and pauses cleanly when the current track ends.
- **Redesigned track menu Like/Dislike bar & transient multi-select**: replaced text Like/Dislike rows in track menus with an equal-width top **Like / Dislike** icon strip with active highlights and hover tooltips, added a **Select** action directly above **Start mix** on playlist, album, and queue views, and added desktop `Ctrl+click` toggle and `Shift+click` range selection with a floating obsidian batch bar (`N selected`, **Save to playlist**, **Add to queue**, confirmation/Undo-protected **Remove from list**, and **Cancel** / `Esc` dismiss).

### Improved
- **Faster track switching and Song-to-Video switching**: skipped redundant sequential HTTP `403` adaptive format probes when HLS is available and remembered per-session HLS preference on working clients, removed a redundant HLS audio sub-playlist probe, extracted 720p H.264 video URLs directly from the already-downloaded audio HLS master manifest in `0 ms`, prioritized the session's winning client for counterpart video lookups, started `startRadio()` playback in parallel with `/next` radio loading (enriching track metadata and paired official music videos once `/next` arrives), widened lookahead stream warming, and accelerated `SyncedVideoViewport` with 4-thread decoding, HLS-aware start lead, tighter settle timers, and immediate soft rate catch-up instead of repeated blocking `hr-seek` loops.
- **Sidebar `+ New playlist` hover polish**: added a smooth hover and keyboard-focus surface lift to the `+ New playlist` button matching primary sidebar navigation buttons while preserving its resting appearance.
- **Full 7-language localization**: localized all new Home editor, smart shelf, multi-select, and Sleep Timer strings across English, Turkish, Spanish, German, Portuguese, French, and Russian.

### Fixed
- **Home shelf card overflow**: increased horizontal shelf row height slightly to prevent a 2 px vertical overflow on two-line shelf card subtitles.

## [1.4.0] - 2026-12-30

### Added
- **Instant search bar link preview card**: pasting a YouTube or YouTube Music song/video (`youtube.com/watch`, `youtu.be`, `music.youtube.com/watch`), YouTube playlist (`list=...`), or Spotify / Apple Music playlist link into the top search bar now shows a floating preview card immediately before pressing `Enter`—with a square-cropped cover (zero 16:9 letterbox bars), title, artist/duration or playlist track count, a quick **Add to queue** action for single tracks that never interrupts active playback, fixed-height loading and localized not-found states across all 7 languages, race-safe stale-request cancellation, and instant playback, playlist opening, or playlist import on click or `Enter` (`Esc`, outside click, or clearing the search bar dismisses it).
- **Expanded Now Playing mouse-wheel volume control**: scrolling the mouse wheel over the left artwork/backdrop stage of the expanded desktop Now Playing screen now adjusts volume smoothly in controlled 5% steps (`0–100%`), unmutes automatically when scrolling up from `0%`, accumulates high-precision touchpad deltas without sudden spikes, displays a subtle auto-fading `%` indicator, and remains strictly isolated from the right `UP NEXT / LYRICS / RELATED` panel, bottom player bar, dropdowns, and dialogs.

### Fixed
- **Long-duration (1h+) player timestamp wrapping**: replaced the narrow fixed timestamp box in the player seekbar with a single-line, natural-width `tabularFigures()` layout across compact seekbars, expanded Now Playing, queue, track rows, artist pages, and search results so durations like `1:00:27` and `10:00:00` remain vertically centered on a single line without wrapping, jittering, or overlapping adjacent controls even at narrow window widths.

## [1.3.2] - 2026-12-30

### Improved
- **Consistent row playback via click, `Enter`, and `Space`**: unified single-click and keyboard (`Enter` / `Space`) activation across Search (`All` and `Songs`) and Playlist Detail rows while keeping focused track rows from clashing with the global `Space` play/pause shortcut.
- **Safer playlist management & hotkey conflict suggestions**: separated the playlist **Delete** action from primary playlist controls (preserving the explicit confirmation dialog) and added suggested alternative shortcuts when a Global Hotkey conflicts with another app or binding.
- **Smarter read-only drag-and-drop protection**: dragging tracks over curated, auto-generated, or other users' saved playlists (such as YouTube Music curated lists) now visibly marks them as invalid drop targets, caches resolved editability permissions, and blocks drops cleanly.

### Fixed
- **Missing artist credits (`Unknown artist`) and artist card accuracy from Search `All`**: fixed inline top-result songs (`musicCardShelfRenderer.contents`) in the Search `All` tab omitting artist names and `artistBrowseId` by inheriting verified card-owner and `"Go to artist"` menu credits (without ever borrowing conflicting artists), stripped duplicate localized type prefixes (e.g., `Şarkı · ...`) next to inline badges, and fixed Official Artist Channel (`browseId` vs. subscribe `channelId`) and `- Topic` matching in **About the artist** so valid artist cards open reliably and never fall back to an unrelated artist.
- **Wrong artist on Back navigation**: preserved independent navigation history entries and scroll positions for each artist page when browsing from an artist into an album and navigating back.
- **Misleading `0 tracks` count while loading playlists**: cleanly separated loading, error, and genuinely empty states in Playlist Detail, hiding `0 tracks` until loaded and disabling unavailable actions (**Play All**, **Shuffle**, **Download All**) while loading or in error.
- **Stale artist cards & seek-bar carryover on rapid track switches**: immediately cleared previous artist metadata and seek progress on track changes with request-generation guards so delayed artist responses or old engine ticks never overwrite the active track.
- **Irrelevant search results & stale autocomplete suggestions**: filtered recommendation shelves and empty-result notices out of unmatched searches, immediately invalidated in-flight autocomplete suggestions on new input, and distinguished between empty search history and no matching history items.
- **TLS/network playback errors stalling at `0:00`**: surfaced persistent error states with a direct **Retry** button across both engine-stage and stream-resolution TLS/network failures (handling `TlsException`/`HandshakeException` directly during `/player` resolution and invalidating failed cached streams on retry).

## [1.3.1] - 2026-12-29

### Improved
- **Always-on sidebar cover art & compact collapsed cover rail**: sidebar playlists now always display crisp square cover artwork (removing the redundant layout toggle from Settings), and collapsing the sidebar or narrowing the window smoothly switches to a compact 72 px cover-art rail with direct playlist switching.
- **Smooth zero-lag theme & static color transitions**: isolated ambient backdrops (`AnimatedAmbientGradient`), paused fullscreen `ResonanceBackdrop` shaders, and accent controls now cross-fade smoothly when changing static theme colors or switching tracks—without full-tree `ThemeData` rebuild lag and settling at 0 FPS.

### Fixed
- **Playlists with 100+ tracks truncating at the first 100 songs (special thanks to @AoriOne for reporting this!)**: fixed YouTube Music InnerTube playlist pagination by parsing modern `continuationItemRenderer` and `onResponseReceivedActions` / `appendContinuationItemsAction` continuation responses while keeping YouTube's "Suggestions" shelf out of your playlists. Opening large playlists (including Liked Music) now shows the first 100 tracks immediately and loads all remaining pages silently in the background (with scroll-to-resume, infinite-loop/duplicate guards, and instant cancellation when switching playlists), while **Play All**, **Shuffle**, **Download All**, sidebar direct play, and pasted playlist links now operate on the complete track list.
- **Image & animated GIF drag-and-drop**: repaired Windows OLE drag-and-drop for local files and browser-dragged images/GIFs across playlist covers, the playlist importer, and the Settings profile avatar—including unwrapping Google/Bing image URLs, hotlink-safe `User-Agent`/`Referer` downloads, Tenor/Giphy `og:image` GIF resolution, and lossless animated GIF persistence.
- **Left sidebar tab-switching animation**: preserved the desktop workspace subtree across Home and non-Home backdrop transitions so the spring-sliding sidebar selection indicator (`SelectionRail`) animates smoothly on every tab switch again.

## [1.3.0] - 2026-12-27

### Added
- **Spotify & Apple Music direct link resolution**: paste any public Spotify (`open.spotify.com/...`, `spotify:...`, `spotify.link/...`) or Apple Music (`music.apple.com/...`, `apple.co/...`) track, album, artist, or playlist link into the search bar to automatically match and open or play its YouTube Music equivalent—with smart scoring that filters out unwanted karaoke, slowed, cover, and remix variants.
- **Library playlist importer (Spotify & Apple Music)**: added a permanent **Import playlist** card at the end of Library that imports public Spotify and Apple Music playlists directly into your YouTube Music account in batches, preserving the original playlist title and Sona-local cover by default with optional custom name, privacy, and cover image/GIF editing (localized across all 7 languages).
- **Native Windows taskbar preview media controls**: added Previous, Play/Pause, and Next thumbnail toolbar buttons (`ITaskbarList3`) to Sona's Windows taskbar preview with DPI-scaled vector icons, Explorer restart recovery, and active-track tooltips.
- **Independent Startup animation toggle**: added a dedicated **Startup animation** setting under **Settings → General** (independent of Performance Mode) so you can enable or skip the intro animation directly into Home on Frame 1.

### Improved
- **Dramatically lower idle & Performance Mode GPU/CPU usage**: throttled `libmpv` position/buffer stream ticks, isolated diagnostic logs from playback progress updates, added focus- and Performance Mode-aware seekbar refresh throttling (`LivePlaybackProgressBuilder`, `0 FPS` when hidden or unfocused), paused off-focus synced lyrics timers with instant resync on focus, and refined animated GIF playback so GIF covers/avatars animate while focused (and on second monitors when unfocused pause is off) while detaching cleanly on frame 1 when paused/hidden.
- **Consistent Settings → General layout**: aligned all General settings toggles and dropdowns consistently below their titles and descriptions with full-width section dividers.
- **Clearer WebView2 documentation**: clarified in `README.md` and release notes that the Microsoft Edge WebView2 Runtime is only required for Google/YouTube Music account sign-in.

### Fixed
- **White border flash on Windows focus/unfocus**: handled Win32 `WM_NCPAINT` and `WM_NCACTIVATE` cleanly in the native runner window so focusing or unfocusing Sona no longer flashes a brief white GDI frame around the window edge.

## [1.2.2] - 2026-12-25

### Improved
- **Instant, stutter-free startup**: moved fast local state restoration and real offscreen GPU shader warm-up (`DawnIntro` + `ShoreBackdrop`) ahead of the first frame, mounted the preloaded app shell on Frame 1 with cached Home feed and all sidebar playlists ready immediately, synchronized the opening mirror wave to GPU `FrameTiming`, deferred `libmpv` and Windows SMTC initialization until first playback, and enabled sibling cover sharing across Home card sizes.
- **Lower GPU usage at 100% native shader resolution**: added early-out branches to `ResonanceBackdrop` and `ShoreBackdrop`, isolated foreground shadows/artwork with `RepaintBoundary`, and paused hidden desktop workspace rendering while fullscreen Now Playing is open—cutting GPU load dramatically with zero visual quality loss.
- **Broader UI responsiveness pass**: isolated download status notifications from progress ticks, converted playlist drag-reorder lists to virtualized slivers, deduplicated palette notifications, cached local profile avatar lookups, and paused off-screen timers/animations.

### Fixed
- **Clean-Windows & WinGet packaging compatibility**: bundled all 8 app-local MSVC C++ runtime DLLs (`vcruntime140.dll`, `vcruntime140_1.dll`, `msvcp140.dll`, etc.) inside the Windows release package, statically linked helper executables (`SonaAudioMeter.exe`, `sona_updater.exe`) with `/MT` so they launch cleanly with exit code `0` on fresh Windows machines, added `/LOG=` / `--log=` logging support to the custom installer, and updated WinGet 1.9.0 manifest switches and `ProductCode`.
- **VISIONOS HLS playback stalls and failures**: removed incompatible FFmpeg `reconnect_streamed` flags on HLS streams, selected a single best audio-only HLS variant playlist instead of passing 18-variant master manifests to `mpv`, and automatically deprioritized failing InnerTube clients on stream open errors or buffering stalls.
- **Artist card silhouette flash & Settings reveal threshold**: retained the previous artist portrait across track changes in `QueueDrawer` until the next artist photo resolves, and lowered `FeedEntrance` overlap threshold so tall cards at the bottom of Settings animate in immediately without requiring scroll.

## [1.2.1] - 2026-12-25

### Improved
- **Smooth track switching**: eliminated the 2-second root `MaterialApp` `AnimatedTheme` full-tree rebuild storm on album palette changes while preserving smooth GPU shader color transitions on `ShoreBackdrop` and `ResonanceBackdrop`.
- **Non-blocking `libmpv` playback & lighter background video prewarming**: routed `mpv` header and player property updates through async `command(['set', ...])` calls, capped hidden Song-mode software video decoding to 2 CPU threads (`vd-lavc-threads=2`), and deferred background video prewarming by `450 ms` so rapid track skips and Now Playing open animations stay fluid.
- **Proactive active & next HD cover precaching**: `AppShell` now precaches high-resolution covers for both the active and upcoming tracks in the background so opening Now Playing hits RAM immediately.

### Fixed
- **Momentary black album cover flash on track switch and opening Now Playing**: added canonical artwork key matching in `TrackArtwork` so fresh large covers immediately display any already-cached smaller cover variant on Frame 0 before seamlessly sharpening to HD, and enabled previous-cover retention on the compact mobile mini-player.

## [1.2.0] - 2026-12-24

### Added
- **7-language localization**: full native UI translations for **Turkish, Spanish, German, Portuguese, French, and Russian** alongside English, selectable per profile in **Settings → General**, including 140+ YouTube Music shelf/mix titles, dynamic patterns (`Similar to …`, `Because you listened to …`, `My Mix N`), and localized plural track/song/video/episode counts (with 3-form Slavic plurals in Russian).
- **On-demand Lyrics Translation (`Original`, `Both`, `Translated`)**: added a sleek leftward-morphing translate control next to the expanded `UP NEXT / LYRICS / RELATED` tab bar (and compact top bar on narrow windows) that appears only when the detected lyrics language differs from the active app language, translates synced and plain lyrics in a single batched request with 1-to-1 timestamp preservation, and caches translations locally in SQLite (`v5` schema) for instant offline reuse.
- **Fully-downloaded playlist badges**: playlists whose tracks are all downloaded offline now display Sona's green checkmark badge in the sidebar, Library cards, and Playlist Detail header, updating live and persisting across restarts.
- **Track menu Like & Dislike actions**: added YouTube Music-style thumbs Like and Dislike actions directly to the track context menu.

### Improved
- **Expanded `LYRICS` typography & open-space layout**: elevated synced lyrics to `22px` bold frameless active lines (`18px` dimmed inactive lines) with a slim `3px` palette accent rail, hidden persistent scrollbar, soft top/bottom edge fade, and bilingual translation layout in `Both` mode.
- **Staggered sidebar `Lyrics preview` animation**: toggling `Lyrics preview` from the queue header now smoothly glides the `About the artist` card down with an overlapping header/body entrance and brisk single-motion collapse, detaching listeners completely when collapsed.
- **Cleaner collapsed sidebar & translate control**: removed the duplicate Sona emblem below the menu button when the desktop sidebar is collapsed and removed the redundant hover tooltip from the morphing translate pill.

### Fixed
- **UI micro-freezes during settings, equalizer, and reorder interactions**: memoized `ThemeData` construction to eliminate root `AnimatedTheme` rebuild storms, switched `libmpv` equalizer updates to non-blocking async commands with latest-wins coalescing, enabled SQLite `PRAGMA synchronous = NORMAL` + single-key delta writes, and stabilized drag-reorder keys.
- **Hardcoded English `tracks` counts in user playlist subtitles**: localized `track`/`tracks`, `video`/`videos`, and `episode`/`episodes` counts consistently across Library, sidebar, Playlist Detail, Save-to-Playlist picker, Artist pages, and Search suggestions.

## [1.1.3] - 2026-12-24

### Improved
- **Bilingual & `Artist - Title` LRCLIB lyrics matching**: automatically splits YouTube Music bilingual headings (such as `JP - EN` or `JP / EN`) and `Artist - Title` uploads when querying LRCLIB while rejecting >20 s duration mismatches (such as matching a full-length recording to an Anime/TV Size cut).
- **Discord Rich Presence reliability & status**: added `status_display_type: 2` (displays the active track title directly in Discord member lists), standardized Unix-second timestamps, added a live **Connected to Discord / Waiting for Discord** status badge and visibility hint in Settings, and re-sends the active track immediately after any pipe reconnect.

### Fixed
- **UP NEXT Autoplay divider placement**: advancing into the Autoplay queue via Next, track click, gapless playback, dislike-skip, or active-track removal now automatically promotes the active track above the **Autoplay** toggle and mood-filter chips without requiring a mood chip switch.
- **Wrong lyrics cached across queue transitions**: cleared stale `lyricsBrowseId` on track skips, gapless transitions, and active-track removals and bound `lyricsBrowseId` to its originating `videoId`, preventing a previous song's InnerTube lyrics from being fetched or cached under the next track.
- **Discord Rich Presence spam & buffering flicker**: anchored seek detection to the last sent presence position (stopping false `SET_ACTIVITY` bursts on `mpv` log ticks), coalesced rapid startup state transitions (`350 ms`), and held active presence during brief `resolving`/`buffering` states instead of clearing it.

## [1.1.2] - 2026-12-24

### Improved
- **Automatic `googlevideo` CDN failover**: when a local ISP Google Global Cache (GGC) edge fails TLS handshake or mid-file stream probing (for example under DPI/HTTPS inspection tools), Sona automatically retries via YouTube's secondary `mn` CDN edge host (`sn-...`) and avoids broken HLS `playback_host` nodes instead of stalling.
- **Clearer TLS & playback diagnostics**: detects `libmpv` TLS/HLS stream aborts immediately, shows actionable TLS/DPI/VPN troubleshooting hints in the player error banner, and redacts sensitive path-style `googlevideo.com` URL segments (`/ip/...`, `/sig/...`, `/lsig/...`, `/bui/...`, `/spc/...`) in **Copy diagnostic logs**.

### Fixed
- **Artist Follow / Unfollow reliability**: extracts `subscribeEndpoint` / `unsubscribeEndpoint` parameters (`params`) and normalizes `MPLAUC` channel IDs from YouTube Music artist headers, retries cleanly without `params` on `HTTP 400`, and recognizes `WEB_REMIX` `addToToastAction` / `timestamp` confirmation payloads so valid follow actions no longer fail falsely due to stale read-after-write cache.
- **Actionable Follow error feedback**: detects YouTube channel-creation and expired-session popups (`openPopupAction`) on artist subscribe requests, surfaces a clear explanation (such as creating a YouTube channel on `music.youtube.com` first), and records follow diagnostics in **Copy diagnostic logs**.

## [1.1.1] - 2026-12-23

### Added
- **Privacy-safe diagnostic logs**: added a one-click **Copy diagnostic logs** button in Settings (next to Restart Engine) that copies app version, OS, audio device, playback state, failed download summaries, and the last 80 sanitized playback/stream events while stripping cookies, tokens, signed stream parameters, emails, and local user paths.
- **Buffering stall watchdog**: automatically detects streams stuck in buffering for 15 seconds—reloading the audio engine when audio is already buffered (WASAPI/device stalls) or force-refreshing the stream URL when no bytes arrive—and cleanly reports an actionable error instead of spinning indefinitely at `0:00`.

### Improved
- **Faster & more resilient stream probing**: capped per-client `/player` fallback attempts (`2 attempts`, `8s` timeout), tightened stream reachability probe timeouts (`5s` + `2s` cancel guard), and added an automatic bounded `Range: bytes=0-65535` timeout fallback (while keeping the 512 KB mid-file check active) for networks behind antivirus HTTPS scanners or transparent proxies.
- **`libmpv` automatic stream reconnect**: enabled FFmpeg reconnect options (`reconnect=1,reconnect_streamed=1,reconnect_delay_max=3`) with a `12s` network timeout to recover cleanly from transient connection drops.
- **Clearer download failure feedback**: failed download rows in `Downloads` now display concise privacy-safe failure reasons (such as `Network timeout`, `Stream unavailable or blocked`, or `Sign in required`) and record details to diagnostics.

## [1.1.0] - 2026-12-23

### Added
- **Smooth pause/resume fade & gapless playback**: smooth ~150 ms audio gain fade on pause/resume (enabled by default in General settings, hardened against rapid toggling and track switches) paired with `mpv` gapless audio and ~15–20 s next-track stream pre-resolution.
- **Discord Rich Presence**: lightweight zero-DLL Win32 named-pipe IPC (`\\.\pipe\discord-ipc-0..9`) with Sona's bundled official Discord Application ID, live "Listening" status with cover art and timestamps, silent reconnect backoff, optional paused state, and "Listen on YouTube Music" button.
- **ListenBrainz scrobbling**: profile-isolated token validation and secure credential storage, custom API base URL support (for self-hosted/Maloja servers), standard scrobble rules (`>= 30s` track and `>= 50%` or `>= 4 min` active listen time with seek-abuse protection and `" - Topic"` cleanup), and a profile-scoped SQLite offline retry queue.
- **Customizable Global Hotkeys**: native Win32 `RegisterHotKey` support (works unfocused and inside fullscreen games) for 8 actions (Play/Pause, Next, Previous, Volume Up, Volume Down, Mute, Like/Unlike, Show/Hide Sona) with an interactive shortcut recorder, duplicate/OS conflict warnings, and one-click reset.
- **WinGet packaging & unattended installer flags**: added silent install/uninstall switches (`--silent`, `/S`, `/SILENT`, `/VERYSILENT`) and `QuietUninstallString` to the Windows installer plus automated WinGet 1.9.0 manifest generation in `scripts/release.ps1` and `scripts/submit_winget.ps1`.

### Improved
- **Frameless transparent Lyrics preview**: removed the card box and border from the right sidebar's `Lyrics preview`, extended Sona's dynamic/ambient desktop backdrop seamlessly behind the transparent right sidebar, and added a soft top/bottom `ShaderMask` edge fade.
- **Settings organization**: reordered integration cards directly below General into **Global Hotkeys**, **Discord Rich Presence**, and **Integrations & Scrobbling**, and hid the redundant custom Discord App ID field when the bundled ID is active.
- **Settings storage reliability**: batched SQLite settings writes and coalesced concurrent reads to prevent cross-zone persistence stalls.

### Fixed
- **YouTube Music listening history**: preserved authenticated `WEB_REMIX` `playbackTracking` across anonymous `VISIONOS` audio fallbacks, added background authenticated tracking hydration (and fresh CPN refresh on cached replays), and normalized `s.youtube.com/api/stats/*` beacons to `music.youtube.com/api/stats/*` with full `WEB_REMIX` headers and resolved track duration.
- **Search bar first-Enter navigation**: stopped the global search bar from live-filtering `Home` (and other screens) into a partial filtered view while typing, added `NumpadEnter` support for dropdown suggestions, and ensured the first `Enter` navigates straight to `Search`.
- **Synced lyrics resolution (LRCLIB)**: prevented plain-only `/api/get` matches from short-circuiting synced `/api/search` lookups, stripped edition/soundtrack suffixes like `(From "...")` during fallback search, and automatically upgraded stale plain-only cached entries to synced lyrics once per session.

## [1.0.4] - 2026-12-23

### Added
- Hybrid fast-patch update system (`Sona-AppPatch-<version>.zip`, `Sona-Manifest-<version>.json`, and native rollback-safe `sona_updater.exe`): eligible updates download only the ~6 MB app payload instead of the full installer, verify every file's SHA-256 via Windows CNG, clean up stale assets, and automatically roll back if any check fails.
- Added a **Skip this version** action to the in-app update banner so a specific release stays skipped across restarts while newer future versions still notify normally.
- Added a post-update confirmation toast and a non-intrusive patch-failure recovery banner with one-click fallback to the full installer.

### Improved
- Cleaned up the in-app **What's new** dialog by stripping the `Verification & Security` section and everything below it so raw checksum blocks and PowerShell commands stay on GitHub Releases only.
- Added automatic zero-breakage fallback to the full `Sona-Setup-<version>.exe` installer whenever native runtime DLLs change, the install directory is not writable without elevation, or patch verification fails.

## [1.0.3] - 2026-12-23

### Improved
- Seamless `Song` / `Video` switching in Now Playing: while Now Playing is open on a video-capable track (outside Performance Mode), the muted video player now prewarms and plays in lockstep behind the album artwork so toggling to Video reveals the synced stream instantaneously without black loading delays.
- Kept the album cover smoothly visible beneath a subtle scrim during cold-start video frame lock (eliminating stark black loading screens) and reused the warm `libmpv` video player across track changes.
- Search `Videos` tab now displays results in a responsive vertical grid so loading additional pages reveals new videos immediately below rather than off-screen in a horizontal strip.
- Direct-link `Playing:` and link status banners now automatically dismiss after 5 seconds (while still supporting instant manual dismissal).

### Fixed
- Fixed `Load more results` in Search appearing broken or failing silently by ignoring non-pagination `reloadContinuationData` tokens, sending body-only continuation requests (avoiding double-encoded `%3D` tokens), and adding support for `continuationItemRenderer` and `onResponseReceivedCommands` pagination payloads.
- Fixed Search pagination deduplication, multi-shelf `All` continuation merging, empty intermediate page chaining, and inline error reporting when loading more results fails.
- Hardened `SettingsState.flushPendingPersistence()` against cross-zone shutdown stalls.

## [1.0.2] - 2026-12-23

### Added
- Home Quick Access now supports up to 3 pages of the 3x3 grid (up to 27 items) with top-right `<` and `>` navigation arrows matching Sona's shelf controls.

### Improved
- Removed pull-to-refresh gestures across Home, Explore, Library, Downloads, Statistics, and Playlist screens so manual refreshes happen exclusively via the top-right refresh button.
- Simplified the Settings Profile card by removing the redundant `Refresh Google Profile` button while keeping automatic Google profile synchronization active.
- Hardened the Windows installer against high-DPI scaling (125%-200%), multi-monitor DPI transitions, compact screens, and Chromium window occlusion.

### Fixed
- Fixed desktop player bar transport controls drifting off-center in fullscreen, when toggling Now Playing, and in Centered layout.
- Fixed a brief empty-state flash (`0s` / `0 sessions`) when switching between `All accounts` and an individual account in Listening Statistics.
- Fixed half of the Sona Windows installer window being clipped on high-DPI displays by scaling physical window bounds from logical DIPs and synchronizing WebView2 bounds and zoom factor.
- Fixed the installer's background silk-wave animation freezing or failing to start on Windows PCs with system animation effects disabled or Chromium native window occlusion active.

## [1.0.1] - 2026-12-23

### Improved
- Direct YouTube links (`youtu.be`, `/watch`, `/shorts`, `/live`, `/embed`, with tracking parameters such as `si=` stripped) now hydrate full track metadata (title, channel/artist, duration, artwork, and video flags) before playback via InnerTube with YouTube oEmbed fallback, and launch through the same queue and radio pipeline as Search results.
- Regular public YouTube videos opened via direct links now preserve start timestamps (`?t=`), refresh `UP NEXT` immediately, display the hydrated title in the link banner, and keep Windows media panel (SMTC) metadata in sync.

### Fixed
- Fixed direct YouTube links showing placeholder metadata (`Video <id>` / `Unknown artist`) and leaving `UP NEXT` stuck on the previous song's queue.
- Fixed `Song | Video` switching failing with `Video unavailable` (`Failed to open ... googlevideo.com`) on direct links and signed-in sessions by routing video playback cleanly through verified HLS streams and rejecting direct streams that fail unbounded range checks.
- Fixed the `Retry` button in Video mode to clear stale cached streams and fetch a fresh playable video URL instead of reopening a broken URL.
- Automatically upgraded previously cached local `'Video <id>'` placeholder entries in SQLite when hydrated metadata is resolved.

## [1.0.0] - 2026-12-21

### Added
- Native Windows x64 YouTube Music desktop player with custom obsidian UI, `Inter` typography, and Phosphor icons.
- Album-art dynamic accent theming plus 16 selectable static color themes, live beat-reactive Resonance visualizer, Shore home backdrop, and Performance mode.
- Switchable YouTube Music and Centered player bar layouts paired with compact text or cover-artwork sidebar layouts.
- Synchronized lyrics with optional queue-panel preview card, audio/video switching, 10-band real-time equalizer, calibrated low-volume curve, and loudness normalization.
- Playlist creation, privacy selection, shareable link copy, local image/animated GIF cover drag-and-drop, queue drag reordering, swipe-to-remove with Undo, and offline audio + companion video downloads.
- Multi-account Google Sign-In via Windows WebView2 with isolated preferences, local profile overrides, listening statistics, and per-account breakdown.
- Optional in-app Feedback modal backed by the `sona-feedback` Cloudflare Worker and automatic GitHub Releases update checker with SHA-256 verification.
- Custom self-contained Windows single-file installer (`Sona-Setup-1.0.0.exe`).
