import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:himal_video_player/features/player/player_controller.dart';

void main() {
  test('MediaItem JSON round-trips paths and titles containing delimiters', () {
    final item = MediaItem(
      path: '/media/part|one.mkv',
      title: 'Part|One',
      duration: const Duration(minutes: 12),
      thumbnailPath: '/media/thumb|one.png',
    );

    final restored = MediaItem.fromJson(jsonDecode(jsonEncode(item.toJson())));

    expect(restored?.path, item.path);
    expect(restored?.title, item.title);
    expect(restored?.duration, item.duration);
    expect(restored?.thumbnailPath, item.thumbnailPath);
  });
}
