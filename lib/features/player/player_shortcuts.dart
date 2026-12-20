import 'package:flutter/services.dart';

/// An action the player screen can perform from the keyboard.
enum PlayerShortcut {
  playPause,
  seekBackward,
  seekForward,
  volumeUp,
  volumeDown,
  mute,
  fullscreen,
  next,
  previous,
}

/// Maps a logical key to its player action, or null when the key is not a
/// player shortcut.
///
/// Kept free of player/media_kit types so the mapping can be unit-tested.
PlayerShortcut? playerShortcutForKey(LogicalKeyboardKey key) {
  if (key == LogicalKeyboardKey.space ||
      key == LogicalKeyboardKey.keyK ||
      key == LogicalKeyboardKey.mediaPlayPause) {
    return PlayerShortcut.playPause;
  }
  if (key == LogicalKeyboardKey.arrowLeft || key == LogicalKeyboardKey.keyJ) {
    return PlayerShortcut.seekBackward;
  }
  if (key == LogicalKeyboardKey.arrowRight || key == LogicalKeyboardKey.keyL) {
    return PlayerShortcut.seekForward;
  }
  if (key == LogicalKeyboardKey.arrowUp) return PlayerShortcut.volumeUp;
  if (key == LogicalKeyboardKey.arrowDown) return PlayerShortcut.volumeDown;
  if (key == LogicalKeyboardKey.keyM ||
      key == LogicalKeyboardKey.audioVolumeMute) {
    return PlayerShortcut.mute;
  }
  if (key == LogicalKeyboardKey.keyF) return PlayerShortcut.fullscreen;
  if (key == LogicalKeyboardKey.mediaTrackNext ||
      key == LogicalKeyboardKey.keyN) {
    return PlayerShortcut.next;
  }
  if (key == LogicalKeyboardKey.mediaTrackPrevious ||
      key == LogicalKeyboardKey.keyP) {
    return PlayerShortcut.previous;
  }
  return null;
}

/// Whether a shortcut fires repeatedly while its key is held down.
bool playerShortcutRepeats(PlayerShortcut shortcut) => switch (shortcut) {
  PlayerShortcut.seekBackward ||
  PlayerShortcut.seekForward ||
  PlayerShortcut.volumeUp ||
  PlayerShortcut.volumeDown => true,
  _ => false,
};
