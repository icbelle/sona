# Changelog

All notable changes to **Sona** are documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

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
