<div align="center">
  <img src="docs/sona-mark.svg" width="94" height="94" alt="Sona wave mark">
  <h1>Sona</h1>
  <p><strong>A high-performance native YouTube Music client for Windows with a shader intro targeting 60 FPS and live visuals that follow the beat.</strong></p>
  <p>
    <a href="LICENSE"><img alt="GPL-3.0-only" src="https://img.shields.io/badge/GPL--3.0-only-7956b7?style=flat-square"></a>
    <img alt="Windows x64" src="https://img.shields.io/badge/Windows-x64-1769ac?style=flat-square">
    <a href="https://github.com/icbelle/sona/releases/tag/v1.0.0"><img alt="v1.0.0" src="https://img.shields.io/badge/release-v1.0.0-207966?style=flat-square"></a>
  </p>
  <p>
    <strong><a href="https://github.com/icbelle/sona/releases/download/v1.0.0/Sona-Setup-1.0.0.exe">Download v1.0.0</a></strong>
    &nbsp; &middot; &nbsp; <a href="#install-and-verify">Verify the installer</a>
    &nbsp; &middot; &nbsp; <a href="RELEASE_NOTES_v1.0.0.md">Release notes</a>
    &nbsp; &middot; &nbsp; <a href="#build-from-source">Build from source</a>
  </p>
</div>

## A player that takes its colors from the record

Play a track and watch its artwork set the palette across Home, the player and the queue. If you like your desktop to stay the same color, choose one of **16 static themes**. Search for a song or artist, paste a YouTube link or pick up where you left off.

<!-- clip: 01-home.mp4 | https://github.com/user-attachments/assets/REPLACE-01 -->

### From the first note to full screen

Open **Now Playing** for a full-screen visualizer. Resonance uses a local Windows audio meter to follow the rhythm. Pause the song and the wave holds its place. Resume and it moves again. You can disable live effects or switch on **Performance mode**.

The opening shader follows the display refresh rate. Continuous backdrops use a separate, power-conscious clock capped at about 30 FPS during playback. Actual frame rates depend on your hardware and motion settings.

<!-- clip: 02-resonance.mp4 | https://github.com/user-attachments/assets/REPLACE-02 -->

### Choose where the controls live

The **YouTube Music layout** keeps repeat and shuffle beside the volume control. The **Centered layout** groups them around Play and adds a lyrics shortcut. Pair either with a compact text sidebar or square cover thumbnails. The bottom bar slides into view when playback starts, stays on pause and hides when you clear the queue or sign out.

<!-- clip: 03-layouts.mp4 | https://github.com/user-attachments/assets/REPLACE-03 -->

| Key | Action | Key | Action |
| --- | --- | --- | --- |
| **Space** | Play or pause | **Ctrl + K** | Search |
| **Left / Right** | Seek five seconds | **Ctrl + Left / Right** | Previous or next track |
| **Up / Down** | Adjust volume | **M** | Mute or unmute |
| **F11** | Toggle full screen | **Esc** | Close Now Playing or dismiss search |

## Listen closely

**Follow the words.** Synced lyrics keep the current line in view. Read ahead, jump back to the live line or switch between a song and its music video. Lyrics, videos and catalog access vary by track, region and account.

<!-- clip: 04-lyrics.mp4 | https://github.com/user-attachments/assets/REPLACE-04 -->

**Shape the sound.** Pick a preset or tune ten equalizer bands from 31 Hz to 16 kHz in real time. The volume control uses a calibrated curve with logarithmic decibel adjustments for finer control at low levels. Optional loudness normalization helps even out changes between tracks.

<!-- clip: 05-equalizer.mp4 | https://github.com/user-attachments/assets/REPLACE-05 -->

## Build a playlist, then change your mind

**Playlists.** Create or edit a playlist, set it to Private, Unlisted or Public, and copy its link. Drag a still image or animated GIF onto the cover. Custom covers stay in your local Sona profile, so sharing the playlist keeps the original service artwork.

<!-- clip: 06-playlists.mp4 | https://github.com/user-attachments/assets/REPLACE-06 -->

**Queue and offline playback.** Press and drag to reorder tracks, swipe to remove one and use **Undo** to bring it back. Smooth, tactile controls keep the list in place while you edit. The native libmpv engine prepares the next track during playback. Save eligible tracks or playlists locally and play them offline, including companion videos when available.

<!-- clip: 07-queue.mp4 | https://github.com/user-attachments/assets/REPLACE-07 -->

## Keep each account separate

Switch between Google accounts without mixing their preferences or statistics. On the same device, signing back into the same account restores its saved settings and listening totals as long as you keep the local data.

**Statistics** shows time listened alongside play counts. Rank tracks by either measure, explore daily and hourly patterns, compare artists and page through **Recent Sessions**. Filter by account or see combined totals. **Clear all data** opens a confirmation before erasing local listening history and statistics across accounts. It leaves your downloads, playlists and preferences in place.

<!-- clip: 08-statistics.mp4 | https://github.com/user-attachments/assets/REPLACE-08 -->

## Install and verify

1. On **Windows 10 or 11 x64**, make sure the [Microsoft Edge WebView2 Runtime](https://developer.microsoft.com/microsoft-edge/webview2/) is installed.
2. Download [Sona-Setup-1.0.0.exe](https://github.com/icbelle/sona/releases/download/v1.0.0/Sona-Setup-1.0.0.exe). In the download folder, run this PowerShell check.

```powershell
$expected = '0e25c9a28a4c31ac7c5e10d9fdc3f258e4a13b15c82bb939115afb22fcad6627'
$actual = (Get-FileHash -Algorithm SHA256 -LiteralPath '.\Sona-Setup-1.0.0.exe').Hash
if ($actual -ne $expected) { throw 'Checksum mismatch. Do not run this installer.' }
'Checksum matches Sona v1.0.0'
```

3. If the checksum matches, run the custom Windows installer, open Sona and select **Continue with Google**.

This build is **unsigned**. Windows may show a SmartScreen warning. The checksum identifies the file. You can also [look up its SHA-256 on VirusTotal](https://www.virustotal.com/gui/file/0e25c9a28a4c31ac7c5e10d9fdc3f258e4a13b15c82bb939115afb22fcad6627). A report may be unavailable.

**Updates.** Sona checks GitHub Releases automatically. You decide when to install. When GitHub supplies a SHA-256 digest, Sona verifies the download against it and rejects a mismatch. If a digest is missing, verify the installer manually against the release notes.

## Privacy and feedback

- **On your PC.** Sona keeps preferences, statistics, cached lyrics, custom covers and offline media in local storage. Sign-in credentials use OS-backed secure storage. The default data directory is `%LOCALAPPDATA%\ytmusic_client`. Diagnostic logs may appear under `%LOCALAPPDATA%\Sona\Logs`.
- **Online.** Google sign-in uses WebView2. Search, streaming and library changes contact YouTube Music. Control playback reporting in **Settings > Report to YouTube watch history**. Clearing local statistics leaves your YouTube history intact. Lyrics may use LRCLIB. Update checks contact GitHub. The optional [PocketBase workbench](docs/POCKETBASE_SETUP.md) uses the server you configure.
- **Your choice.** Open **Settings > Feedback** to report a bug or suggest a change. Sending a report shares its category, your message, optional contact details, app version and OS label through the [feedback worker](workers/sona-feedback/README.md) to Discord. Sona does not attach account credentials, listening history or logs. Leave private details out of your message.

## Build from source

Use a Windows x64 machine with Git, the Flutter SDK (Dart `^3.14.2`), Visual Studio with **Desktop development with C++** and a Windows SDK, Rust with the MSVC toolchain, and WebView2. The installer also needs the .NET 8 SDK. The first build downloads native dependencies.

```powershell
git clone https://github.com/icbelle/sona.git
cd sona
git switch --detach v1.0.0
flutter doctor -v
flutter pub get
powershell -NoProfile -ExecutionPolicy Bypass -File .\tool\check.ps1
flutter build windows --release
```

Run `build\windows\x64\runner\Release\Sona.exe` with its support files in place. To produce `dist\Sona-Setup-1.0.0.exe`, run

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\tool\build_installer.ps1
```

For builds you plan to distribute, use a clean checkout outside your user profile. Flutter and Rust can embed absolute build paths. Remap Rust source paths and inspect the installer payload before sharing it.

See the [architecture](ARCHITECTURE.md), [contribution guide](CONTRIBUTING.md), [security policy](SECURITY.md) and [demo recording guide](docs/recording.md).

## License

Copyright (C) 2026 Sona Contributors. Sona is distributed under [GPL-3.0-only](LICENSE). [NOTICE.md](NOTICE.md) lists third-party licenses and the additional Windows platform permissions under Section 7.

Sona is an independent project unaffiliated with Google or YouTube. Use the service and its content in accordance with the applicable terms and your rights.
