# Changelog

All notable changes to HIMAL Video Player are documented here.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/)
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.3.0] - 2026-12-20

### Added

- Keyboard shortcuts in the player: Space/K play-pause (also the media
  play/pause key), Left/Right or J/L seek 10 s, Up/Down volume, M mute,
  F fullscreen, N/P next/previous (also the media track keys). The key map
  lives in `lib/features/player/player_shortcuts.dart` and is handled by
  `PlayerScreen`.
- Playlist-file import from the Open picker for M3U, M3U8, PLS and XSPF.
  Entries are parsed by `lib/core/utils/playlist_parser.dart`, resolved
  relative to the playlist file and queued in the player; `file://` URIs and
  XML entities are decoded. HLS manifests (`#EXT-X-*`) are skipped because
  network streams are not supported yet.
- Unit tests for playlist parsing/resolution and the keyboard-shortcut map.

### Changed

- Version bumped to 1.3.0 (build 6); `AppConstants.appVersion` stays in sync
  with `pubspec.yaml` (enforced by `test/version_consistency_test.dart`).
- README, `docs/ARCHITECTURE.md` and `docs/FORMATS.md` updated: keyboard
  shortcuts and playlist-file import moved out of the roadmap.

## [1.2.1] - 2026-12-20

### Fixed

- Aspect-ratio menu: choosing **Auto** now resets to automatic fitting. The
  popup used a `null` value for that entry, which `PopupMenuButton` treats as a
  dismissed menu, so the selection was silently ignored
  (`lib/features/player/player_screen.dart`,
  `lib/core/constants/app_constants.dart`).

### Changed

- README, `docs/ARCHITECTURE.md`, `docs/FORMATS.md` and `CONTRIBUTING.md` now
  describe only what the code actually implements. Casting, network streams,
  keyboard shortcuts, Picture-in-Picture, equalizer processing, playlist-file
  import, mobile gesture controls and UI translations are listed in the roadmap
  instead of being presented as available. The documented Flutter requirement
  is now 3.50+ everywhere.
- Bug-report and feature-request templates list Web as a platform and use the
  current version in the example.
- Version bumped to 1.2.1 (build 5); `AppConstants.appVersion` stays in sync
  with `pubspec.yaml` (enforced by `test/version_consistency_test.dart`).
- Dependency lockfile refreshed by the auto-fix workflow.

## [1.2.0] - 2026-12-12

### Added

- Direct app downloads for every platform: Windows installer (`.exe`), Linux
  AppImage, macOS `.dmg`, Android APK, unsigned iOS IPA and the hosted web app.
  Archive downloads (zip/tar) were replaced by ready-to-run apps.
- Developer branding in Settings > About (name and tap-to-email contact).
- New app icon across web favicon/PWA and the Linux desktop entry.

### Fixed

- Linux AppImage: create the `AppRun` symlink so the AppImage launches.
- Windows installer script is tracked in the repository again (it had been
  ignored by the `windows/` gitignore rule).
