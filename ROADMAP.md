# ROADMAP — phased implementation, dependency-ordered

Status: planning artifact. Each phase has (a) deliverables, (b) verification criteria the
implementing agent must satisfy before the next phase starts, (c) unit-test targets. "Verified"
means observed on a real build (Windows 10/11 x64, Android 10+ device), not "compiles".

Global rule: `lib/ui_debug/` is the acceptance harness until Phase 7. Core is frozen only after
Phase 6 passes end to end; UI work does not start before that.

---

## Phase 0 — Skeleton, toolchain, guardrails (foundation)
**Deliverables**
- `flutter create` project with `windows` and `android` platforms, Dart 3, package name `ytmusic_client`.
- Folder tree from ARCHITECTURE.md §2, placeholder files with `TODO(phase-X):` ownership headers.
- `tool/check_layers.dart`: zero-dependency Dart import boundary checker (`dart:io` only; no `dart_code_metrics`) enforcing `lib/core/**` and `lib/state/**` ↛ Flutter UI (`material.dart`/`widgets.dart`/`cupertino.dart`), and `lib/ui/**` + `lib/ui_debug/**` ↛ `lib/core/**`.
- `main.dart` bootstrap with `--dart-define=UI=debug|real`, DI wiring returning `AppState`, minimal `DebugApp` shell and `RealApp` placeholder.
- CI/local check script (`tool/check.ps1`): `dart format --set-exit-if-changed .`, `dart run tool/check_layers.dart`, `flutter analyze`, `flutter test`.
- Toolchain prerequisites and verified local versions recorded in `README.md`: `flutter`, `dart`, `cargo`/`rustc`, Visual Studio 2022 C++ desktop workload + Windows SDK, Android SDK/NDK.
**Verify**
- `dart format --set-exit-if-changed .`, `dart run tool/check_layers.dart`, `flutter analyze`, and `flutter test` all pass cleanly.
- Boundary checker demonstrably fails non-zero on a temporary violating import, then returns clean once removed.
- Minimal debug app builds/runs on Windows and Android.
**Tests**
- `test/layer_boundary_test.dart`: unit tests exercising clean and violating import cases on temporary fixtures.

---

## Phase 1 — InnerTube core (identity, home, radio, streams)
**Depends on** Phase 0.
**Deliverables**
- `innertube_client.dart` transport with retry/backoff/429 handling, visitorData cookie persistence.
- `client_identity.dart` with config-driven client name/version for browse and player calls.
- `home_adapter` (`browse` `FEmusic_home` → `HomeFeed`, continuation support).
- `radio_adapter` (`next` + `playlistId: "RDAMVM"+videoId` + `params: "wAEB"` → queue tracks;
  continuation via `additionalParams`).
- `player_adapter`: resolve `StreamInfo` (audio-only formats, `playerConfig.audioConfig.loudnessDb`,
  per-format loudness when present, `playbackTracking` URLs + per-play `cpn`, playabilityStatus → typed failures).
- Cookie-based `WEB_REMIX` authentication (`SAPISIDHASH` header computed from captured `SAPISID` cookie):
  native Windows WebView2 Google Account Chooser cookie capture + manual cookie import fallback
  (no OAuth device flow); cookie jar stored in `flutter_secure_storage`; anonymous fallback.
- `lib/ui_debug/screens/home_feed` and a “resolve stream info” screen printing a `StreamInfo`.
**Verify**
- On both platforms with the real account: home feed loads (≥3 rows), radio from a seed track
  returns a queue with continuations that append ≥50 tracks; a track resolves `StreamInfo` with
  playable audio-only format and a non-null `loudnessDb` where the API provides it.
- Auth-expired path: revoke/clear cookie jar, observe `AuthRequired` failure surfaced in debug UI.
- Recorded fixtures written to `test/fixtures/` from one live capture (anonymized: no email/cookies),
  explicitly including `playbackTracking` URLs (`videostatsPlaybackUrl`, `videostatsDelayplayUrl`,
  `videostatsWatchtimeUrl`, `ptrackingUrl`, `qoeUrl`) and `cpn` shape.
**Tests**
- Parser unit tests over fixtures for home/radio/player/lyrics-shape.
- Pure function: `loudness.trimDbFromLoudness()` bounds, null handling, monotonicity.

---

## Phase 2 — Audio engine (correctness is here)
**Depends on** Phase 1.
**Deliverables**
- `AudioEngine` interface + `MpvAudioEngine` (`media_kit` 1.2.x, native backend, `setProperty`).
- Gapless playback through the engine playlist (`add`/`PlaylistMode`); track transition without
  stopping mpv; queue refill hook from `QueueSource`.
- Loudness trim applied per track (`volume`/`af` gain) from `loudnessDb`, toggleable.
- 10-band EQ rendered into a single mpv `af` string composing `volume=<trim>dB` and the 10-band
  FFmpeg peaking-biquad `equalizer` chain (`lavfi=[equalizer=f=28:t=q:w=1.41:g=<g0>,...]`) with
  shared band model + persisted presets; re-applied on engine recreate.
- `PlaybackReporter` (`lib/core/innertube/playback_reporter.dart`) + `watchtime_urls.dart`
  (pure URL parser/host validator/param builder) gated behind `SettingsState.watchtimeReportingEnabled`
  (default `false`) and `--dart-define=WATCHTIME=on` until live-capture parity is verified.
- Background playback & OS controls: `smtc_windows` (Windows), `audio_service` + foreground
  mediaPlayback service (Android); both funnel into the same commands.
- `PlaybackState`/`QueueState` per CONTRACTS, wired to debug playback/queue screens.
**Verify**
- Windows and Android: play a radio queue of ≥5 tracks end-to-end. Gapless: track-to-track has
  no audible gap or teardown (position stream continuous; mpv instance NOT recreated — verify
  via log marker). Pause/resume/seek/volume OK.
- Loudness: toggling normalization audibly changes level on tracks with different loudnessDb;
  `appliedVolumeTrimDb` in snapshot matches computed value.
- EQ: preset changes are audible; persists across restart.
- Watchtime reporting: verify generated beacon/watchtime URLs and parameters match the Phase 1
  live-capture fixture under the settings + `--dart-define=WATCHTIME=on` gate; verify gate-off
  sends zero beacons and reporting failures never interrupt playback.
- Android: screen off → playback continues with media notification (play/pause/next/prev).
  Windows: SMTC shows metadata and buttons work with app in background.
- Engine device-change recovery: switch output device under playing mpv → engine recovers,
  volume/EQ preserved.
**Tests**
- Pure: `equalizer.bandsToAf()` string/dB mapping, empty-when-off; `loudness` re-check (same suite).
- Pure: `PlaybackReporter` / `watchtime_urls.dart` unit tests (`cpn` generation, URL host
  validation and parameter fill against Phase 1 fixture shapes, ping schedule cadence).
- Timer: `session_timer` segment math (pause, seek, switch, background-stop, natural end) with a
  fake clock and fake position stream.

---

## Phase 3 — Analytics log + summaries
**Depends on** Phase 2 (real phase/position events).
**Deliverables**
- `database.dart` (`sqflite_common_ffi` + `sqlite3_flutter_libs` for Windows + Android parity,
  `PRAGMA user_version` migrations) with `play_events`/`play_segments`/`tracks`.
- `AnalyticsService` writes closed segments/episodes transactionally; crash-safe (flush on pause/
  stop/dispose, open rows closed with `interrupted` on next launch).
- `SessionTimer` (pure) integrated in `PlaybackState`; exact skip rule (<30 s active + explicit
  next/skip) and discovery source tagging.
- `AnalyticsState` + SQL summary queries (range/month/year/all-time) with debug screen.
**Verify**
- Manual sequence with known timings on the real build: play 10 s → pause 5 s → resume 20 s →
  skip → next track → let finish. Reconcile stored `active_ms` against a stopwatch; mismatch must
  be 0 within ms rounding. Kill app mid-play → next launch closes open episode as `interrupted`,
  no double count.
- Summaries for a range match a hand-computed total over the same events.
**Tests**
- `session_timer` exhaustive unit tests (both platforms’ event orders).
- SQL summary tests against an in-memory SQLite DB via `databaseFactoryFfiNoIsolate` with seeded
  events (skips, offline, sources, ranges, and cross-device rows without local `tracks` cache).

---

## Phase 4 — Local-first: downloads, cache, offline resolution
**Depends on** Phase 2 (engine opens local files).
**Deliverables**
- `DownloadService`: zero-transcode raw audio stream save to `.part` → verify size/hash →
  rename; DB record state machine (queued→downloading→ready/failed).
- `CacheManager`: bounded LRU auto-cache of played tracks (configurable bytes), eviction by
  `last_access_ms`, pinned downloads untouched.
- Resolution order wired in engine open: download → cache → stream; expired-URL re-resolve once.
- `DownloadsState` + debug downloads screen (progress, sizes).
**Verify**
- Download a track on both platforms; verify file plays via engine from local path and shows
  `origin=download`; format/itag matches selected adaptive format (probe: file container/codec
  via ffprobe on desktop, log on Android).
- Airplane mode: downloaded track plays; cached track plays; non-cached non-downloaded fails
  with clean `NetworkFailure`. Cache size cap enforced (fill past cap → oldest evicted).
**Tests**
- Cache eviction policy (pure planner), download state machine transitions, path/format metadata
  mapping (fixtures), hash/verify logic over temp files.

---

## Phase 5 — Cross-device sync (PocketBase)
**Depends on** Phase 3 (tables to sync exist).
**Deliverables**
- `backend/pb_migrations/` PocketBase JS migrations creating the collections from SCHEMA.sql §2
  with API rules + unique indexes.
- `PocketBaseClient` wrapper (SDK 0.26.x): auth, `getList` with `pb.filter`, `client_id` unique
  lookup/upsert flow (`createBatch` / upsert keeping PocketBase's auto `id` untouched).
- `SyncService`: push/pull per the SCHEMA.sql §3 sync protocol (append-only for analytics using
  `updated_at_ms` push cursor on `play_events` so open→closed updates sync cleanly, LWW for
  mutable collections, 5-min overlap on push cursor, idempotent `client_id` upserts, cursor persistence).
- `SyncState` + debug sync screen showing status/last error/pending rows; `syncNow` + lifecycle
  retry.
**Verify** (two devices, one PB instance on the Windows PC)
- Device A plays + changes EQ/settings; reachability restored → B sees settings and analytics
  rows; A sees B’s new events after its own pull.
- Offline on both: no errors beyond SyncStatus degraded; on reconnect, data merges with no
  duplicate ids. Concurrent settings edit on both → deterministic LWW winner per §3.
- A row updated during sync window is not lost (overlap cursor) and not duplicated (id upsert).
**Tests**
- Sync planning functions (push cursor math, overlap window, LWW comparator) as pure unit tests
  with fake remote.
- Integration: two in-memory SQLite DBs + mocked PocketBase client over recorded JSON.

---

## Phase 6 — Lyrics waterfall + dynamic palette + link bridge
**Depends on** Phase 1/2 (lyrics browseId from watch-playlist; playback; art fetch).
**Deliverables**
- `LyricsProvider` interface + three implementations: `YtLyricsProvider` (InnerTube internal
  lyrics browseId `MPLY…`, timed when available), `LrclibProvider` (`GET /api/get` with
  `track_name/artist_name/album_name/duration`; parse `syncedLyrics` LRC; honor 404/429),
  `CachedLyricsProvider` (SQLite tier 3 decorator).
- LRC parser (pure), line timing, LyricsState-current-line driven from state.
- `PaletteState` (album-art extraction off-thread, pre-contrast-checked palette).
- `LinksState` + platform intake: Android share intent (YT/YT Music), Windows protocol
  handler and clipboard URL watch.
**Verify**
- Lyrics on the real build: a track with timed YT lyrics highlights lines in sync; a track only
  on LRCLIB resolves timed LRC; a no-lyrics track falls to cache/none without errors; offline
  with cache hit works. Rate-limit: burst lookups → 429 handled with Retry-After, no crash.
- Palette updates on track change without playback interruption (audible continuity + engine
  instance marker unchanged); palette contrast pairs readable.
- Verify YouTube Music links from Android shares and the Windows clipboard.
**Tests**
- LRC parser (sync tags, offsets, malformed lines), YouTube link parsing and palette contrast invariants
  (onX luminance ratio ≥ threshold).

---

## Phase 7 — UI swap (core frozen)
**Depends on** everything above; core frozen.
**Deliverables**
- `lib/ui/` designed shell consuming only `lib/state/` and the snapshots in CONTRACTS.md.
- Delete/disable `ui_debug` default (kept behind `--dart-define=UI=debug` for regression).
**Verify**
- Full feature pass through the real UI on both platforms with zero changes to `lib/core/` or
  `lib/state/` public surface. Playback continues across UI theme changes, resizing and
  navigation — analytics count unchanged (spot-check with the stopwatch reconciliation from
  Phase 3).
**Tests** — widget tests only for UI-thin glue; logic tests already live with core/state.

---

## Cross-cutting gates (apply every phase)
- `dart format --set-exit-if-changed .`, `dart run tool/check_layers.dart`, `flutter analyze`, and
  `flutter test` clean.
- Platform builds succeed (Windows release x64, Android appbundle `--split-per-abi` or bundle);
  each phase’s verify items run on the actual OS.
- Known-value honesty: any InnerTube clientVersion/endpoint or mpv property is recorded in
  `core/config/` with the date observed; nothing build-dependent is hardcoded elsewhere.

## Suggested agent split (parallel where dependencies allow)
1. Agent A: Phases 0–1 (network core). Agent B starts Phase 3 scaffolding (timer + DB) against
   fake data once Phase 0 lands. Agent C: Phase 2 platform-specific audio (can start engine spike
   during Phase 1). Phase 4 after 2; Phase 5 after 3; Phase 6 after 1/2; Phase 7 last.