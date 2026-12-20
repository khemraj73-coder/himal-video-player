/// Web builds receive playlist contents in memory from the file picker, so
/// there is no path-based reader.
Future<String?> readTextFile(String path) async => null;
