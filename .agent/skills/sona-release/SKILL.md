---
name: sona-release
description: >-
  End-to-end Windows release workflow for Sona: inspect commits since the last tag,
  draft categorized English release notes, update CHANGELOG.md, run scripts/release.ps1
  to sync versions, run tool/check.ps1, build Sona-Setup-<version>.exe plus hybrid
  fast-patch artifacts (Sona-AppPatch-<version>.zip and Sona-Manifest-<version>.json),
  scan with VirusTotal API v3, commit/tag, and create a Draft or Published GitHub Release.
  Use when the user asks to release a new version, cut/prepare a Sona release,
  or in Turkish says "yeni sürüm çıkar", "sürüm yayınla", or "v1.0.1 yayınla".
---

# Sona Release Workflow (`sona-release`)

Use this skill whenever the user wants to cut or publish a new Windows release of **Sona**.
All deterministic build, checksum, VirusTotal scanning, Git tagging, and GitHub Release upload steps are encapsulated in [scripts/release.ps1](../../../scripts/release.ps1).

## Prerequisites

Before running a live release, confirm the shell environment has:
- `git`, `flutter`, `.NET 8 SDK` (`dotnet` — used by `tool/build_installer.ps1`, or Inno Setup 6 `ISCC.exe` if `-LegacyInno` is explicitly requested), and GitHub CLI (`gh auth status` authenticated).
- `$env:VT_API_KEY` set in the environment (**never** hardcode, print, or commit API keys).

## Step-by-Step Procedure

### 1. Inspect Repository State & Changes Since Last Tag
1. Check working tree cleanliness and latest tag:
   ```powershell
   git status -s
   git describe --tags --abbrev=0
   ```
   - If there are unrelated uncommitted changes, clarify with the user whether to commit them first or abort.
2. Inspect commits since the latest tag (`<latest-tag>`):
   ```powershell
   git log <latest-tag>..HEAD --oneline --no-merges
   ```
   - Determine the target version:
     - Use the explicit version requested by the user (e.g., `1.0.1`), **or**
     - Suggest `patch` / `minor` / `major` based on the commits (`Fixed`-only -> `patch`; new features -> `minor`; breaking -> `major`).
3. Confirm Draft vs immediate publish:
   - Default to **Draft** (omit `-Publish`) for safety unless the user explicitly asks to publish live immediately (e.g., "publish now" / "hemen yayınla" -> pass `-Publish`). If ambiguous, ask once before executing the live script.

### 2. Draft User-Friendly Release Notes & Update `CHANGELOG.md`
1. Write concise, honest, **100% English** user-facing release notes based only on verified commits/changes in `<latest-tag>..HEAD`, grouped into only the non-empty sections among:
   - `### Added`
   - `### Improved`
   - `### Fixed`
   - Skip noisy internal commits (formatting-only, WIP, CI tweaks, doc typos unless user-relevant).
2. Prepend the new release entry to `CHANGELOG.md` right above the previous release heading:
   ```markdown
   ## [<version>] - YYYY-MM-DD

   ### Added
   - ...

   ### Improved
   - ...

   ### Fixed
   - ...
   ```
3. Save the exact release notes body (without the `## [<version>]` header, since GitHub Release uses `--title "Sona v<version>"`) to a temporary Markdown file outside Git tracking (for example `dist\draft-notes-v<version>.md` or `$env:TEMP\sona-release-notes-<version>.md`).

### 3. Run `scripts/release.ps1`
1. Optionally validate the release plan first with `-DryRun` (touches zero git-tracked files, previews release notes, and generates `dist\Sona-AppPatch-<version>.zip` + `dist\Sona-Manifest-<version>.json` if a Release build exists):
   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\release.ps1 -Version <version> -NotesFile "<notes-file>" -DryRun
   ```
2. Run the live release pipeline (builds and uploads `Sona-Setup-<version>.exe`, `Sona-AppPatch-<version>.zip`, `Sona-Manifest-<version>.json`, `.sha256` checksums, and generates validated WinGet manifests under `dist\winget\manifests\i\icbelle\Sona\<version>\`):
   - **Draft release (safe default):**
     ```powershell
     powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\release.ps1 -Version <version> -NotesFile "<notes-file>"
     ```
   - **Immediate public release (only when requested):**
     ```powershell
     powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\release.ps1 -Version <version> -NotesFile "<notes-file>" -Publish
     ```
   - Use `-Bump patch|minor|major` instead of `-Version` when bumping automatically.
   - Pass `-LegacyInno` only if the user specifically requests the legacy Inno Setup installer instead of Sona's custom .NET 8 installer.

### 4. Handle Failures Cleanly
- **Missing `gh` auth or `VT_API_KEY`:** Stop and report the exact setup command (`gh auth login` or `$env:VT_API_KEY = "..."`) without exposing any secret values.
- **Test/build failure (`tool/check.ps1` or `build_installer.ps1`):** Do not tag or publish; report the exact error and inspect/fix before retrying.
- **VirusTotal `malicious > 0` (exit code 2):** `scripts/release.ps1` aborts before committing, tagging, or uploading. Present the VirusTotal report URL directly so the user can inspect false positives.

### 5. Final Report
Once `scripts/release.ps1` exits `0`, return a concise summary including:
- Target version & release status (`Draft` or `Published`)
- GitHub Release URL
- Installer filename, size, and `SHA-256` checksum
- Fast patch filename (`Sona-AppPatch-<version>.zip`), size, `SHA-256` checksum, and manifest (`Sona-Manifest-<version>.json`)
- WinGet manifest path (`dist\winget\manifests\i\icbelle\Sona\<version>\`) and optional submission command (`scripts\submit_winget.ps1 -Version <version> -Submit`)
- VirusTotal detection score (e.g., `0/60`) and permanent report URL (`https://www.virustotal.com/gui/file/<sha256>`)
