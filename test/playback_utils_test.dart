import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:himal_video_player/core/utils/playback_utils.dart';
import 'package:himal_video_player/core/services/update_service.dart';

void main() {
  group('formatPlaybackDuration', () {
    test('formats minutes and seconds', () {
      expect(formatPlaybackDuration(Duration.zero), '00:00');
      expect(
        formatPlaybackDuration(const Duration(minutes: 4, seconds: 32)),
        '04:32',
      );
    });

    test('formats hours when needed', () {
      expect(
        formatPlaybackDuration(
          const Duration(hours: 1, minutes: 2, seconds: 3),
        ),
        '1:02:03',
      );
    });

    test('treats negative durations as zero', () {
      expect(formatPlaybackDuration(const Duration(seconds: -5)), '00:00');
    });
  });

  group('remaining time', () {
    test('computes and formats the time left', () {
      const position = Duration(minutes: 1, seconds: 30);
      const duration = Duration(minutes: 6, seconds: 2);
      expect(
        remainingPlaybackTime(position, duration),
        const Duration(minutes: 4, seconds: 32),
      );
      expect(formatRemainingTime(position, duration), '-04:32');
    });

    test('never goes negative past the end', () {
      expect(
        formatRemainingTime(
          const Duration(minutes: 7),
          const Duration(minutes: 6),
        ),
        '-00:00',
      );
      expect(formatRemainingTime(Duration.zero, Duration.zero), '-00:00');
    });
  });

  group('shuffleNextIndex', () {
    test('never returns the current index', () {
      final random = Random(42);
      for (var length = 2; length <= 10; length++) {
        for (var current = 0; current < length; current++) {
          for (var i = 0; i < 50; i++) {
            final next = shuffleNextIndex(
              currentIndex: current,
              length: length,
              random: random,
            );
            expect(next, isNotNull);
            expect(next, isNot(current));
            expect(next, inInclusiveRange(0, length - 1));
          }
        }
      }
    });

    test('returns null when there is nothing else to pick', () {
      expect(shuffleNextIndex(currentIndex: 0, length: 0), isNull);
      expect(shuffleNextIndex(currentIndex: 0, length: 1), isNull);
    });
  });

  group('shouldClearSavedPosition', () {
    test('clears at or near the end', () {
      const duration = Duration(minutes: 10);
      expect(shouldClearSavedPosition(duration, duration), isTrue);
      expect(
        shouldClearSavedPosition(
          duration - const Duration(seconds: 3),
          duration,
        ),
        isTrue,
      );
    });

    test('keeps a mid-file position', () {
      expect(
        shouldClearSavedPosition(
          const Duration(minutes: 5),
          const Duration(minutes: 10),
        ),
        isFalse,
      );
      expect(shouldClearSavedPosition(Duration.zero, Duration.zero), isFalse);
    });
  });

  group('shouldRestartCurrentTrack', () {
    test('restarts only after the threshold', () {
      expect(shouldRestartCurrentTrack(const Duration(seconds: 2)), isFalse);
      expect(shouldRestartCurrentTrack(const Duration(seconds: 10)), isTrue);
    });
  });

  group('isSyntheticTrackId', () {
    test('matches media_kit synthetic entries only', () {
      expect(isSyntheticTrackId('auto'), isTrue);
      expect(isSyntheticTrackId('no'), isTrue);
      expect(isSyntheticTrackId('1'), isFalse);
      expect(isSyntheticTrackId('2'), isFalse);
    });
  });

  group('isVersionNewer', () {
    test('compares semantic version parts', () {
      expect(isVersionNewer('1.1.0', '1.0.2'), isTrue);
      expect(isVersionNewer('2.0.0', '1.99.99'), isTrue);
      expect(isVersionNewer('1.0.10', '1.0.9'), isTrue);
      expect(isVersionNewer('1.1.0', '1.1.0'), isFalse);
      expect(isVersionNewer('1.0.9', '1.1.0'), isFalse);
    });
  });
}
