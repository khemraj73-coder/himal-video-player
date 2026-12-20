import 'dart:convert';
import 'dart:io';

/// Reads [path] as UTF-8 text, replacing malformed bytes, or returns null when
/// the file cannot be read.
Future<String?> readTextFile(String path) async {
  try {
    final bytes = await File(path).readAsBytes();
    return utf8.decode(bytes, allowMalformed: true);
  } on FileSystemException {
    return null;
  }
}
