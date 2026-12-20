import 'package:path/path.dart' as p;

/// Pure playlist-file helpers (M3U/M3U8, PLS, XSPF), kept free of Flutter and
/// media_kit types so they can be unit-tested without a player instance.

enum _PlaylistFormat { m3u, pls, xspf }

/// Parses the text of a playlist file into the media entries it contains.
///
/// Entries are returned in playlist order with comments, `#EXTINF` metadata
/// and blank lines removed. `file://` URIs are converted to plain paths.
/// [extension] (with or without the dot) selects the format; when it is
/// missing or unknown the format is detected from the contents.
///
/// HLS stream manifests (`#EXT-X-*` tags) produce an empty list: they describe
/// stream segments rather than a local playlist, and network streams are not
/// supported yet.
List<String> parsePlaylist(String contents, {String? extension}) {
  var text = contents;
  if (text.startsWith('\uFEFF')) text = text.substring(1);
  final format = _detectFormat(text, extension);
  final entries = switch (format) {
    _PlaylistFormat.m3u => _parseM3u(text),
    _PlaylistFormat.pls => _parsePls(text),
    _PlaylistFormat.xspf => _parseXspf(text),
  };
  return entries
      .map(_normalizeFileUri)
      .where((entry) => entry.isNotEmpty)
      .toList();
}

/// Resolves relative playlist entries against [baseDirectory], the directory
/// containing the playlist file (null when it was read from memory, e.g. on
/// the web).
///
/// Absolute entries are left untouched: platform paths, Windows drive paths,
/// UNC paths and URIs (`http:`, `smb:`, ...).
List<String> resolvePlaylistPaths(
  List<String> entries,
  String? baseDirectory,
) {
  if (baseDirectory == null || baseDirectory.isEmpty) return entries;
  return entries
      .map((entry) => _resolveEntry(entry, baseDirectory))
      .toList();
}

String _resolveEntry(String entry, String baseDirectory) {
  if (entry.isEmpty) return entry;
  if (entry.startsWith(r'\\')) return entry; // UNC share, Windows
  if (p.isAbsolute(entry)) return entry;
  if (RegExp(r'^[A-Za-z]:[\\/]').hasMatch(entry)) return entry;
  final uri = Uri.tryParse(entry);
  if (uri != null && uri.hasScheme) return entry; // http:, https:, smb: ...
  final segments = entry.split(RegExp(r'[\\/]')).where((s) => s.isNotEmpty);
  return p.joinAll([baseDirectory, ...segments]);
}

_PlaylistFormat _detectFormat(String contents, String? extension) {
  final ext = extension?.toLowerCase().replaceFirst('.', '');
  if (ext == 'pls') return _PlaylistFormat.pls;
  if (ext == 'xspf') return _PlaylistFormat.xspf;
  if (ext == 'm3u' || ext == 'm3u8') return _PlaylistFormat.m3u;

  final start = contents.trimLeft().toLowerCase();
  if (start.startsWith('<?xml') || start.contains('<playlist')) {
    return _PlaylistFormat.xspf;
  }
  if (start.contains('[playlist]') ||
      RegExp(
        r'^\s*file\d+\s*=',
        caseSensitive: false,
        multiLine: true,
      ).hasMatch(contents)) {
    return _PlaylistFormat.pls;
  }
  return _PlaylistFormat.m3u;
}

List<String> _parseM3u(String contents) {
  final lines = contents.split(RegExp(r'\r\n|\r|\n'));
  if (lines.any((line) => line.trimLeft().startsWith('#EXT-X-'))) {
    return []; // HLS manifest, not a local playlist
  }
  final entries = <String>[];
  for (final raw in lines) {
    final line = raw.trim();
    if (line.isEmpty || line.startsWith('#')) continue;
    entries.add(line);
  }
  return entries;
}

List<String> _parsePls(String contents) {
  final byIndex = <int, String>{};
  final filePattern = RegExp(
    r'^\s*file(\d+)\s*=\s*(.*)$',
    caseSensitive: false,
  );
  for (final line in contents.split(RegExp(r'\r\n|\r|\n'))) {
    final match = filePattern.firstMatch(line);
    if (match == null) continue;
    final index = int.tryParse(match.group(1)!);
    final value = match.group(2)!.trim();
    if (index != null && value.isNotEmpty) byIndex[index] = value;
  }
  final indexes = byIndex.keys.toList()..sort();
  return [for (final index in indexes) byIndex[index]!];
}

List<String> _parseXspf(String contents) {
  final locationPattern = RegExp(
    r'<location\b[^>]*>(.*?)</location\s*>',
    caseSensitive: false,
    dotAll: true,
  );
  return [
    for (final match in locationPattern.allMatches(contents))
      _decodeXmlEntities(match.group(1)!.trim()),
  ];
}

String _decodeXmlEntities(String value) {
  return value.replaceAllMapped(
    RegExp(r'&(amp|lt|gt|quot|apos|#(\d+)|#x([0-9A-Fa-f]+));'),
    (match) {
      switch (match.group(1)) {
        case 'amp':
          return '&';
        case 'lt':
          return '<';
        case 'gt':
          return '>';
        case 'quot':
          return '"';
        case 'apos':
          return "'";
      }
      final decimal = match.group(2);
      final hex = match.group(3);
      final code = decimal != null
          ? int.tryParse(decimal)
          : int.tryParse(hex ?? '', radix: 16);
      if (code == null ||
          code < 0 ||
          code > 0x10FFFF ||
          (code >= 0xD800 && code <= 0xDFFF)) {
        return match.group(0)!;
      }
      return String.fromCharCode(code);
    },
  );
}

/// Converts `file://` URIs (as found in XSPF and some M3U files) to paths.
String _normalizeFileUri(String entry) {
  final value = entry.trim();
  if (!value.toLowerCase().startsWith('file://')) return value;
  var rest = value.substring('file://'.length);
  try {
    rest = Uri.decodeFull(rest);
  } on ArgumentError {
    // Keep the raw text when it contains invalid percent escapes.
  }
  if (rest.startsWith('/')) {
    // file:///C:/dir/file.mp4 -> C:/dir/file.mp4 on Windows.
    if (RegExp(r'^/[A-Za-z]:[\\/]').hasMatch(rest)) return rest.substring(1);
    return rest;
  }
  // file://host/share/file -> //host/share/file (UNC).
  return '//$rest';
}
