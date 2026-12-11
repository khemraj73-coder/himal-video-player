import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:himal_video_player/core/constants/app_constants.dart';

void main() {
  test('AppConstants.appVersion stays in sync with pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final match = RegExp(
      r'^version:\s*([0-9]+\.[0-9]+\.[0-9]+)',
      multiLine: true,
    ).firstMatch(pubspec);

    expect(match, isNotNull, reason: 'pubspec.yaml must contain a version');
    expect(
      AppConstants.appVersion,
      match!.group(1),
      reason:
          'Update AppConstants.appVersion when bumping the version in '
          'pubspec.yaml (or the in-app version and update check will be '
          'wrong).',
    );
  });
}
