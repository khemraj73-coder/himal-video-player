import 'dart:math';

/// Pure playback helpers, kept free of Flutter/media_kit types so they can
/// be unit-tested without a player instance.

/// Formats [duration] as `m:ss`, or `h:mm:ss` when it is an hour or longer.
/// Negative durations are treated as zero.
String formatPlaybackDuration(Duration duration) {
  final d = duration.isNegative ? Duration.zero : duration;
  final hours = d.inHours;
  final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  if (hours > 0) return '$hours:$minutes:$seconds';
  return '$minutes:$seconds';
}

/// Time left between [position] and [duration], never negative.
Duration remainingPlaybackTime(Duration position, Duration duration) {
  if (duration <= Duration.zero) return Duration.zero;
  final remaining = duration - position;
  return remaining.isNegative ? Duration.zero : remaining;
}

/// Remaining time for display next to the seek bar, e.g. `-04:32`.
String formatRemainingTime(Duration position, Duration duration) {
  return '-${formatPlaybackDuration(remainingPlaybackTime(position, duration))}';
}

/// Picks a random playlist index that is never [currentIndex].
///
/// Returns null when there is nothing else to pick (empty or single-item
/// playlist), so callers can simply do nothing.
int? shuffleNextIndex({
  required int currentIndex,
  required int length,
  Random? random,
}) {
  if (length <= 1) return null;
  final current = currentIndex.clamp(0, length - 1);
  // Draw from the (length - 1) other slots, then shift past the current one.
  final draw = (random ?? Random()).nextInt(length - 1);
  return draw < current ? draw : draw + 1;
}

/// Whether a saved resume position should be discarded because playback
/// finished (or nearly finished), so reopening the file starts from the
/// beginning instead of seeking back to the end.
bool shouldClearSavedPosition(
  Duration position,
  Duration duration, {
  Duration endThreshold = const Duration(seconds: 5),
}) {
  if (duration <= Duration.zero) return false;
  return remainingPlaybackTime(position, duration) <= endThreshold;
}

/// Whether pressing "previous" should restart the current track instead of
/// going to the previous playlist item (the usual player behaviour once
/// playback is a few seconds in).
bool shouldRestartCurrentTrack(
  Duration position, {
  Duration threshold = const Duration(seconds: 3),
}) {
  return position > threshold;
}

/// media_kit reports synthetic `auto` / `no` entries alongside the real
/// tracks in a file. They are not selectable tracks and must be filtered
/// out before presenting or indexing the track list.
bool isSyntheticTrackId(String id) => id == 'auto' || id == 'no';
