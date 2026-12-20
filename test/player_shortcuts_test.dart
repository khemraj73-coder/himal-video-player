import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:himal_video_player/features/player/player_shortcuts.dart';

void main() {
  test('maps playback, seek, volume, mute and fullscreen keys', () {
    expect(
      playerShortcutForKey(LogicalKeyboardKey.space),
      PlayerShortcut.playPause,
    );
    expect(
      playerShortcutForKey(LogicalKeyboardKey.keyK),
      PlayerShortcut.playPause,
    );
    expect(
      playerShortcutForKey(LogicalKeyboardKey.mediaPlayPause),
      PlayerShortcut.playPause,
    );
    expect(
      playerShortcutForKey(LogicalKeyboardKey.arrowLeft),
      PlayerShortcut.seekBackward,
    );
    expect(
      playerShortcutForKey(LogicalKeyboardKey.arrowRight),
      PlayerShortcut.seekForward,
    );
    expect(
      playerShortcutForKey(LogicalKeyboardKey.arrowUp),
      PlayerShortcut.volumeUp,
    );
    expect(
      playerShortcutForKey(LogicalKeyboardKey.arrowDown),
      PlayerShortcut.volumeDown,
    );
    expect(
      playerShortcutForKey(LogicalKeyboardKey.keyM),
      PlayerShortcut.mute,
    );
    expect(
      playerShortcutForKey(LogicalKeyboardKey.keyF),
      PlayerShortcut.fullscreen,
    );
  });

  test('ignores keys that are not shortcuts', () {
    expect(playerShortcutForKey(LogicalKeyboardKey.keyA), isNull);
    expect(playerShortcutForKey(LogicalKeyboardKey.escape), isNull);
  });

  test('repeats only while holding continuous actions', () {
    expect(playerShortcutRepeats(PlayerShortcut.seekForward), isTrue);
    expect(playerShortcutRepeats(PlayerShortcut.seekBackward), isTrue);
    expect(playerShortcutRepeats(PlayerShortcut.volumeUp), isTrue);
    expect(playerShortcutRepeats(PlayerShortcut.volumeDown), isTrue);
    expect(playerShortcutRepeats(PlayerShortcut.playPause), isFalse);
    expect(playerShortcutRepeats(PlayerShortcut.mute), isFalse);
    expect(playerShortcutRepeats(PlayerShortcut.fullscreen), isFalse);
  });
}
