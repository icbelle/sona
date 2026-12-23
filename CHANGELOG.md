# Changelog

All notable changes to **Sona** are documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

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
