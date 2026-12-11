import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../constants/app_constants.dart';

bool isVersionNewer(String latest, String current) {
  final latestParts = latest
      .split('.')
      .map((e) => int.tryParse(e) ?? 0)
      .toList();
  final currentParts = current
      .split('.')
      .map((e) => int.tryParse(e) ?? 0)
      .toList();
  for (var i = 0; i < 3; i++) {
    final latestPart = i < latestParts.length ? latestParts[i] : 0;
    final currentPart = i < currentParts.length ? currentParts[i] : 0;
    if (latestPart != currentPart) return latestPart > currentPart;
  }
  return false;
}

class UpdateService {
  UpdateService._();
  static final UpdateService instance = UpdateService._();

  static const String _owner = 'khemraj73-coder';
  static const String _repo = 'himal-video-player';
  static const String _currentVersion = AppConstants.appVersion;

  Future<UpdateInfo?> checkForUpdate() async {
    final uri = Uri.parse(
      'https://api.github.com/repos/$_owner/$_repo/releases/latest',
    );
    final res = await http
        .get(uri, headers: {'Accept': 'application/json'})
        .timeout(AppConstants.networkTimeout);
    if (res.statusCode != 200) {
      throw Exception('Update check failed with HTTP ${res.statusCode}.');
    }

    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final tag = data['tag_name'] as String?;
    if (tag == null || tag.isEmpty) {
      throw const FormatException('The latest release has no version tag.');
    }
    final latest = tag.replaceFirst(RegExp(r'^v'), '');
    if (!isVersionNewer(latest, _currentVersion)) return null;

    return UpdateInfo(
      version: latest,
      url: data['html_url'] as String? ?? '',
      notes: data['body'] as String? ?? '',
    );
  }

  Future<void> openReleasePage(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }
}

class UpdateInfo {
  final String version;
  final String url;
  final String notes;
  const UpdateInfo({
    required this.version,
    required this.url,
    required this.notes,
  });
}
