# HIMAL Performance, Playback & Memory Plan

**Status:** Static source audit completed; profiling and implementation pending.  
**Branch:** `perf/playback-memory-audit`  
**Stack:** Flutter/Dart + Provider + media_kit/libmpv + FFmpeg.

## 1. Preserve the right architecture

HIMAL is a cross-platform media player. Keep Flutter for the interface and libmpv/FFmpeg for media decoding. Prefer platform hardware decoding when available and supported by the selected media_kit/libmpv build. Do not replace the playback engine or rewrite the whole application in Rust without platform-specific profiling proving a concrete benefit.

## 2. Findings from the current source

- `PlayerScreen` currently calls `context.watch<PlayerController>()` at the screen level. Any controller notification can rebuild the player screen and recreate the `Video` widget configuration. Profile this during playback; if frequent position notifications cause unnecessary rebuilds, move subscriptions to narrowly scoped controls and keep the video surface stable.
- The player controller owns a periodic 10-second playback-position persistence timer. Measure storage work and ensure writes are coalesced and safely bounded; do not increase write frequency.
- `MediaItem` supports in-memory `Uint8List` content. Audit callers to ensure large media files are not loaded wholly into Dart memory when a file path or stream is available.
- Recent items and favorites are capped using application constants. Playback position map growth and persistence size should also be bounded or pruned.
- The player uses `FilterQuality.medium`; benchmark quality/performance on low-end mobile and high-resolution video before changing it.
- Provider is already present. Avoid adding another state-management dependency or an animation framework.

## 3. Performance and memory rules

1. Keep decoding in libmpv/FFmpeg and use hardware decoding where the platform and codec support it.
2. Avoid copying video frames or entire media files into Dart memory.
3. Keep video rendering isolated from high-frequency controls and metadata updates.
4. Rebuild only the smallest widgets that depend on position, volume, playback state or track selection.
5. Bound playlists, recent/favorite collections, cached thumbnails, subtitle data and playback-position history.
6. Dispose stream subscriptions, timers, controllers and media resources deterministically.
7. Persist resume positions with debounced/batched writes; preserve resume accuracy on pause, stop, file switch and app lifecycle changes.
8. Keep thumbnail generation lazy and use appropriately sized cached thumbnails rather than full-resolution images.
9. Keep overlays and controls visually polished but avoid continuous animations and expensive blur/shadow effects over the video surface.
10. Keep platform-specific playback settings configurable where behavior differs across Windows, Linux, macOS, Android and iOS.

## 4. Measurement plan

Capture cold start, idle memory, playback memory, CPU, dropped frames, seek latency and battery/thermal behavior for representative media:

- 1080p H.264 SDR
- 4K HEVC SDR
- 4K HDR10 / supported HDR profile
- High-bitrate audio and subtitle-heavy files
- Long playback session and repeated playlist switching

Test at least one lower-memory Android device and one desktop target, then add other platforms as available. Record device model, OS, Flutter version, media_kit/libmpv version, codec, resolution, bitrate, decoder path and test duration.

Use Flutter DevTools for Dart heap/widget rebuilds and platform-native profiling for native libmpv/FFmpeg memory and decoder activity. Dart heap alone is not total process memory.

## 5. Proposed acceptance checks

These are targets to validate, not current measured claims:

- No unbounded Dart-side buffering of media content.
- No steadily increasing memory across repeated file open/close and playlist-switch cycles.
- Video surface remains stable during routine position/control updates.
- No regression in seek, subtitles, audio-track selection, resume, playlists, favorites or file picking.
- No avoidable dropped-frame increase versus the recorded baseline.
- Playback and controls remain responsive while metadata and resume state are persisted.

## 6. Safe implementation order

1. Capture current per-platform memory/CPU/frame baseline.
2. Trace PlayerController notifications and widget rebuild frequency.
3. Isolate high-frequency UI listeners without changing playback behavior.
4. Audit all `MediaItem.bytes` producers and remove unnecessary full-file buffering.
5. Bound/prune resume-position and thumbnail caches.
6. Validate disposal, app lifecycle and long-session behavior.
7. Run Flutter analyze, unit/widget tests and platform CI; test actual playback on devices before claiming completion.

## 7. Non-goals

- No unsupported promise that every codec/HDR profile works on every device.
- No removal of media_kit/libmpv, existing formats, settings or user library data without evidence and migration tests.
- No arbitrary RAM ceiling across devices; establish realistic per-platform budgets from measured baselines.
