import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/playback_utils.dart';

enum PlayerStatus { idle, loading, playing, paused, buffering, error, ended }

class MediaItem {
  final String path;
  final String title;
  final Duration? duration;
  final String? thumbnailPath;
  final Uint8List? bytes;

  const MediaItem({
    required this.path,
    required this.title,
    this.duration,
    this.thumbnailPath,
    this.bytes,
  });

  String get extension => p.extension(path).toLowerCase().replaceFirst('.', '');

  bool get isAudio => AppConstants.audioExtensions.contains(extension);
  bool get isVideo => AppConstants.videoExtensions.contains(extension);
  bool get isMemoryOnly => bytes != null;

  String get displayName {
    if (title.isNotEmpty) return title;
    return p.basenameWithoutExtension(path);
  }

  Map<String, Object?> toJson() => {
    'path': path,
    'title': title,
    'durationMs': duration?.inMilliseconds,
    'thumbnailPath': thumbnailPath,
  };

  static MediaItem? fromJson(Object? value) {
    if (value is! Map<String, dynamic>) return null;
    final path = value['path'];
    if (path is! String || path.isEmpty) return null;
    final duration = value['durationMs'];
    final thumbnail = value['thumbnailPath'];
    return MediaItem(
      path: path,
      title: value['title'] is String ? value['title'] as String : '',
      duration: duration is int ? Duration(milliseconds: duration) : null,
      thumbnailPath: thumbnail is String ? thumbnail : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is MediaItem && other.path == path;

  @override
  int get hashCode => path.hashCode;
}

class PlayerController extends ChangeNotifier {
  PlayerController() {
    _player = Player(
      configuration: const PlayerConfiguration(title: 'HIMAL Video Player'),
    );
    _videoController = VideoController(_player);
    _bindEvents();
    _libraryLoaded = _loadPersistedLibrary();
    _positionTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      _savePosition();
    });
  }

  late final Player _player;
  late final VideoController _videoController;

  VideoController get videoController => _videoController;
  Player get player => _player;

  PlayerStatus _status = PlayerStatus.idle;
  PlayerStatus get status => _status;

  MediaItem? _current;
  MediaItem? get current => _current;

  List<MediaItem> _playlist = [];
  List<MediaItem> get playlist => _playlist;
  int _playlistIndex = -1;
  int get playlistIndex => _playlistIndex;

  Duration _position = Duration.zero;
  Duration get position => _position;

  Duration _duration = Duration.zero;
  Duration get duration => _duration;

  /// Time left in the current item, for the remaining-time display.
  Duration get remaining => remainingPlaybackTime(_position, _duration);

  double _volume = AppConstants.defaultVolume;
  double get volume => _volume;

  double _speed = AppConstants.defaultPlaybackSpeed;
  double get speed => _speed;

  bool _muted = false;
  bool get muted => _muted;

  bool _looping = false;
  bool get looping => _looping;

  bool _shuffle = false;
  bool get shuffle => _shuffle;

  bool _autoPlayNext = true;
  bool get autoPlayNext => _autoPlayNext;

  bool _resumePlayback = true;
  bool get resumePlayback => _resumePlayback;

  double _defaultSpeed = AppConstants.defaultPlaybackSpeed;
  double _volumeBoost = 1.0;
  late final Future<void> _libraryLoaded;
  bool _disposed = false;

  /// Wired from SettingsController in app.dart.
  void setAutoPlayNext(bool value) => _autoPlayNext = value;

  /// Wired from SettingsController in app.dart.
  void setResumePlayback(bool value) => _resumePlayback = value;
  void setDefaultSpeed(double value) {
    _defaultSpeed = value;
  }

  void setVolumeBoost(double percent) {
    _volumeBoost = (percent / 100).clamp(1.0, 2.0).toDouble();
    unawaited(
      _player.setVolume(_muted ? 0 : _volume * 100 * _volumeBoost).catchError((
        Object error,
      ) {
        debugPrint('Could not apply volume boost: $error');
      }),
    );
  }

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  double? _aspectRatio;
  double? get aspectRatio => _aspectRatio;

  bool _showControls = true;
  bool get showControls => _showControls;

  Timer? _hideControlsTimer;
  Timer? _positionTimer;

  final List<MediaItem> _recent = [];
  List<MediaItem> get recent => List.unmodifiable(_recent);

  final List<MediaItem> _favorites = [];
  List<MediaItem> get favorites => List.unmodifiable(_favorites);

  final List<StreamSubscription<dynamic>> _subscriptions = [];

  // Subtitles. The real media_kit track objects are kept so a chosen track
  // can actually be selected; the synthetic 'auto'/'no' entries media_kit
  // reports alongside them are filtered out.
  List<SubtitleTrack> _subtitleTrackObjects = [];
  List<String> get subtitleTracks =>
      _subtitleTrackObjects.map(_subtitleLabel).toList();
  int _activeSubtitle = -1; // -1 = off, 0 = auto, >0 = track index + 1
  int get activeSubtitle => _activeSubtitle;

  // Audio tracks, same approach as subtitles.
  List<AudioTrack> _audioTrackObjects = [];
  List<String> get audioTracks => _audioTrackObjects.map(_audioLabel).toList();
  int _activeAudio = -1; // -1 = auto, >=0 = track index
  int get activeAudio => _activeAudio;

  static String _audioLabel(AudioTrack track) {
    final parts = [
      track.title,
      track.language,
    ].where((e) => e != null && e.isNotEmpty).cast<String>().toList();
    return parts.isEmpty ? 'Track ${track.id}' : parts.join(' · ');
  }

  static String _subtitleLabel(SubtitleTrack track) {
    final parts = [
      track.title,
      track.language,
    ].where((e) => e != null && e.isNotEmpty).cast<String>().toList();
    return parts.isEmpty ? 'Track ${track.id}' : parts.join(' · ');
  }

  // Position persistence
  final Map<String, Duration> _positions = {};

  Future<void> _loadPersistedLibrary() async {
    final prefs = await SharedPreferences.getInstance();
    if (_disposed) return;

    _recent
      ..clear()
      ..addAll(
        _decodeMediaItems(prefs.getString('himal_recent'))
            .take(AppConstants.maxRecentFiles),
      );
    _favorites
      ..clear()
      ..addAll(
        _decodeMediaItems(prefs.getString('himal_favorites'))
            .take(AppConstants.maxFavorites),
      );

    final savedPositions = prefs.getString('himal_positions');
    if (savedPositions != null) {
      try {
        final decoded = jsonDecode(savedPositions);
        if (decoded is Map<String, dynamic>) {
          for (final entry in decoded.entries) {
            final milliseconds = entry.value;
            if (milliseconds is int && milliseconds > 0) {
              _positions[entry.key] = Duration(milliseconds: milliseconds);
            }
          }
        } else {
          debugPrint('Ignoring invalid saved playback positions.');
        }
      } on FormatException catch (error) {
        debugPrint('Could not decode saved playback positions: $error');
      }
    }
    notifyListeners();
  }

  Future<void> _savePersistedLibrary() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'himal_recent',
        jsonEncode(
          _recent
              .where((item) => !item.isMemoryOnly)
              .map((item) => item.toJson())
              .toList(),
        ),
      );
      await prefs.setString(
        'himal_favorites',
        jsonEncode(
          _favorites
              .where((item) => !item.isMemoryOnly)
              .map((item) => item.toJson())
              .toList(),
        ),
      );
      await prefs.setString(
        'himal_positions',
        jsonEncode(
          _positions.map(
            (path, position) => MapEntry(path, position.inMilliseconds),
          ),
        ),
      );
    } catch (error) {
      debugPrint('Could not save the media library: $error');
    }
  }

  static List<MediaItem> _decodeMediaItems(String? encoded) {
    if (encoded == null) return [];
    try {
      final decoded = jsonDecode(encoded);
      if (decoded is List) {
        return decoded.map(MediaItem.fromJson).whereType<MediaItem>().toList();
      }
      debugPrint('Ignoring invalid saved media list.');
    } on FormatException catch (error) {
      debugPrint('Could not decode saved media list: $error');
    }
    return [];
  }

  void _bindEvents() {
    _subscriptions.add(
      _player.stream.playing.listen((playing) {
        if (playing) {
          _status = PlayerStatus.playing;
        } else if (_status == PlayerStatus.playing) {
          _status = PlayerStatus.paused;
        }
        notifyListeners();
      }),
    );

    _subscriptions.add(
      _player.stream.buffering.listen((buffering) {
        if (buffering && _status == PlayerStatus.playing) {
          _status = PlayerStatus.buffering;
        } else if (!buffering && _status == PlayerStatus.buffering) {
          _status = PlayerStatus.playing;
        }
        notifyListeners();
      }),
    );

    _subscriptions.add(
      _player.stream.position.listen((pos) {
        _position = pos;
        notifyListeners();
      }),
    );

    _subscriptions.add(
      _player.stream.duration.listen((dur) {
        _duration = dur;
        notifyListeners();
      }),
    );

    _subscriptions.add(
      _player.stream.volume.listen((v) {
        if (!_muted) {
          _volume = (v / (100.0 * _volumeBoost)).clamp(0.0, 1.0).toDouble();
        }
        notifyListeners();
      }),
    );

    _subscriptions.add(
      _player.stream.rate.listen((r) {
        _speed = r;
        notifyListeners();
      }),
    );

    _subscriptions.add(
      _player.stream.error.listen((err) {
        _errorMessage = err;
        _status = PlayerStatus.error;
        notifyListeners();
      }),
    );

    _subscriptions.add(
      _player.stream.completed.listen((completed) {
        if (completed) {
          _onCompleted();
        }
      }),
    );

    _subscriptions.add(
      _player.stream.tracks.listen((tracks) {
        _subtitleTrackObjects = tracks.subtitle
            .where((t) => !isSyntheticTrackId(t.id))
            .toList();
        _audioTrackObjects = tracks.audio
            .where((t) => !isSyntheticTrackId(t.id))
            .toList();
        notifyListeners();
      }),
    );
  }

  Future<void> open(
    MediaItem item, {
    List<MediaItem>? playlist,
    int index = 0,
  }) async {
    await _libraryLoaded;
    if (_disposed) return;
    _status = PlayerStatus.loading;
    _errorMessage = null;
    notifyListeners();

    if (playlist != null) {
      _playlist = playlist;
      _playlistIndex = index;
    } else if (_playlist.isEmpty || !_playlist.contains(item)) {
      _playlist = [item];
      _playlistIndex = 0;
    } else {
      _playlistIndex = _playlist.indexOf(item);
    }

    _current = item;
    _addToRecent(item);
    _position = Duration.zero;
    _duration = Duration.zero;
    _subtitleTrackObjects = [];
    _audioTrackObjects = [];
    _activeSubtitle = -1;
    _activeAudio = -1;

    // Restore position if enabled.
    final saved = _resumePlayback ? _positions[item.path] : null;
    try {
      final media = item.bytes == null
          ? Media(item.path)
          : await Media.memory(item.bytes!);
      await _player.open(media, play: true);
      await _player.setRate(_defaultSpeed);
      await _player.setVolume(_volume * 100 * _volumeBoost);
      if (saved != null && saved > Duration.zero) {
        await Future.delayed(const Duration(milliseconds: 300));
        await _player.seek(saved);
      }
    } catch (e) {
      _errorMessage = e.toString();
      _status = PlayerStatus.error;
      notifyListeners();
    }

    notifyListeners();
  }

  Future<void> openFile(String path) async {
    final item = MediaItem(path: path, title: p.basenameWithoutExtension(path));
    await open(item);
  }

  Future<void> openFiles(List<String> paths) async {
    if (paths.isEmpty) return;
    final items = paths
        .map((path) => MediaItem(path: path, title: _basename(path)))
        .toList();
    await openItems(items);
  }

  Future<void> openItems(List<MediaItem> items) async {
    if (items.isEmpty) return;
    await open(items.first, playlist: items, index: 0);
  }

  String _basename(String path) => p.basenameWithoutExtension(path);

  Future<void> play() async => _player.play();
  Future<void> pause() async => _player.pause();
  Future<void> togglePlayPause() async {
    if (_player.state.playing) {
      await _player.pause();
    } else {
      await _player.play();
    }
  }

  Future<void> seek(Duration position) async {
    // clamp
    if (position < Duration.zero) position = Duration.zero;
    if (position > _duration) position = _duration;
    await _player.seek(position);
    _position = position;
    notifyListeners();
  }

  Future<void> seekRelative(Duration delta) async {
    await seek(_position + delta);
  }

  Future<void> seekForward() async => seekRelative(AppConstants.seekStep);
  Future<void> seekBackward() async => seekRelative(-AppConstants.seekStep);
  Future<void> seekForwardLong() async =>
      seekRelative(AppConstants.longSeekStep);
  Future<void> seekBackwardLong() async =>
      seekRelative(-AppConstants.longSeekStep);

  Future<void> setVolume(double v) async {
    v = v.clamp(0.0, 1.0).toDouble();
    _muted = false;
    _volume = v;
    await _player.setVolume(v * 100 * _volumeBoost);
    notifyListeners();
  }

  Future<void> volumeUp() async => setVolume(_volume + 0.05);
  Future<void> volumeDown() async => setVolume(_volume - 0.05);
  Future<void> toggleMute() async {
    _muted = !_muted;
    await _player.setVolume(_muted ? 0 : _volume * 100 * _volumeBoost);
    notifyListeners();
  }

  Future<void> setSpeed(double s) async {
    _speed = s;
    await _player.setRate(s);
    notifyListeners();
  }

  Future<void> cycleSpeed() async {
    const speeds = AppConstants.playbackSpeeds;
    final idx = speeds.indexOf(_speed);
    final next = (idx + 1) % speeds.length;
    await setSpeed(speeds[next]);
  }

  Future<void> toggleLoop() async {
    _looping = !_looping;
    await _player.setPlaylistMode(
      _looping ? PlaylistMode.loop : PlaylistMode.none,
    );
    notifyListeners();
  }

  Future<void> toggleShuffle() async {
    _shuffle = !_shuffle;
    notifyListeners();
  }

  void setAspectRatio(double? ratio) {
    _aspectRatio = ratio;
    notifyListeners();
  }

  void setShowControls(bool v) {
    _showControls = v;
    notifyListeners();
    if (v) _scheduleHideControls();
  }

  void toggleControls() {
    setShowControls(!_showControls);
  }

  void _scheduleHideControls() {
    _hideControlsTimer?.cancel();
    _hideControlsTimer = Timer(const Duration(seconds: 3), () {
      if (_status == PlayerStatus.playing) {
        _showControls = false;
        notifyListeners();
      }
    });
  }

  void resetHideTimer() => _scheduleHideControls();

  Future<void> next() async {
    if (_playlist.isEmpty) return;
    int nextIndex;
    if (_shuffle) {
      final shuffled = shuffleNextIndex(
        currentIndex: _playlistIndex,
        length: _playlist.length,
      );
      if (shuffled == null) return;
      nextIndex = shuffled;
    } else {
      nextIndex = _playlistIndex + 1;
      if (nextIndex >= _playlist.length) {
        if (_looping) {
          nextIndex = 0;
        } else {
          return;
        }
      }
    }
    await open(_playlist[nextIndex], playlist: _playlist, index: nextIndex);
  }

  Future<void> previous() async {
    if (_playlist.isEmpty) return;
    // A few seconds in, "previous" restarts the current track.
    if (shouldRestartCurrentTrack(_position)) {
      await seek(Duration.zero);
      return;
    }
    int prevIndex = _playlistIndex - 1;
    if (prevIndex < 0) {
      if (_looping) {
        prevIndex = _playlist.length - 1;
      } else {
        return;
      }
    }
    await open(_playlist[prevIndex], playlist: _playlist, index: prevIndex);
  }

  void _onCompleted() {
    _status = PlayerStatus.ended;
    // Finished: forget the resume position so reopening starts over
    // instead of seeking back to the end.
    if (_current != null) _positions.remove(_current!.path);
    notifyListeners();
    if (_looping && _playlist.length <= 1) {
      seek(Duration.zero).then((_) => play());
    } else if (_autoPlayNext) {
      next();
    }
  }

  void _addToRecent(MediaItem item) {
    _recent.removeWhere((e) => e.path == item.path);
    _recent.insert(0, item);
    if (_recent.length > AppConstants.maxRecentFiles) {
      _recent.removeLast();
    }
    _savePersistedLibrary();
  }

  void toggleFavorite(MediaItem item) {
    final idx = _favorites.indexWhere((e) => e.path == item.path);
    if (idx >= 0) {
      _favorites.removeAt(idx);
    } else {
      if (_favorites.length < AppConstants.maxFavorites) {
        _favorites.add(item);
      }
    }
    _savePersistedLibrary();
    notifyListeners();
  }

  bool isFavorite(String path) => _favorites.any((e) => e.path == path);

  void _savePosition() {
    if (_current == null || _current!.isMemoryOnly) return;
    if (shouldClearSavedPosition(_position, _duration)) {
      _positions.remove(_current!.path);
    } else if (_position > Duration.zero) {
      _positions[_current!.path] = _position;
    }
    _savePersistedLibrary();
  }

  /// [index]: -1 = off, 0 = auto, >0 = subtitle track `index - 1`.
  Future<void> setSubtitleTrack(int index) async {
    try {
      if (index == -1) {
        await _player.setSubtitleTrack(SubtitleTrack.no());
      } else if (index == 0) {
        await _player.setSubtitleTrack(SubtitleTrack.auto());
      } else if (index - 1 < _subtitleTrackObjects.length) {
        await _player.setSubtitleTrack(_subtitleTrackObjects[index - 1]);
      } else {
        return;
      }
      _activeSubtitle = index;
    } catch (_) {}
    notifyListeners();
  }

  /// [index]: -1 = auto, >=0 = audio track `index`.
  Future<void> setAudioTrack(int index) async {
    try {
      if (index == -1) {
        await _player.setAudioTrack(AudioTrack.auto());
      } else if (index >= 0 && index < _audioTrackObjects.length) {
        await _player.setAudioTrack(_audioTrackObjects[index]);
      } else {
        return;
      }
      _activeAudio = index;
    } catch (_) {}
    notifyListeners();
  }

  Future<void> addSubtitleFile(String path) async {
    try {
      await _player.setSubtitleTrack(SubtitleTrack.uri(path));
    } catch (_) {}
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _hideControlsTimer?.cancel();
    _positionTimer?.cancel();
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _savePosition();
    _player.dispose();
    super.dispose();
  }
}
