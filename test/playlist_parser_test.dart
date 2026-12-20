import 'package:flutter_test/flutter_test.dart';
import 'package:himal_video_player/core/utils/playlist_parser.dart';
import 'package:path/path.dart' as p;

void main() {
  group('M3U', () {
    test('reads entries and skips comments, metadata and blank lines', () {
      const playlist =
          '\uFEFF#EXTM3U\n'
          '#EXTINF:123,Artist - Title\n'
          'C:\\media\\one.mp4\n'
          '\n'
          '# a comment\n'
          '/media/two.mkv\n';
      expect(parsePlaylist(playlist, extension: 'm3u'), [
        'C:\\media\\one.mp4',
        '/media/two.mkv',
      ]);
    });

    test('ignores HLS stream manifests', () {
      const manifest =
          '#EXTM3U\n'
          '#EXT-X-VERSION:3\n'
          '#EXT-X-STREAM-INF:BANDWIDTH=800000\n'
          'segment1.ts\n';
      expect(parsePlaylist(manifest, extension: 'm3u8'), isEmpty);
    });

    test('detects the format when the extension is missing', () {
      expect(parsePlaylist('#EXTM3U\na.mp4\n'), ['a.mp4']);
    });
  });

  group('PLS', () {
    test('reads File entries in index order', () {
      const playlist =
          '[playlist]\n'
          'NumberOfEntries=2\n'
          'File2=/media/two.mp4\n'
          'Title2=Two\n'
          'File1=/media/one.mp4\n'
          'Length1=42\n'
          'Version=2\n';
      expect(parsePlaylist(playlist, extension: 'pls'), [
        '/media/one.mp4',
        '/media/two.mp4',
      ]);
    });

    test('is detected from its contents', () {
      expect(parsePlaylist('[playlist]\nFile1=/media/one.mp4\n'), [
        '/media/one.mp4',
      ]);
    });
  });

  group('XSPF', () {
    test('reads location entries and decodes XML entities', () {
      const playlist =
          '<?xml version="1.0" encoding="UTF-8"?>\n'
          '<playlist version="1" xmlns="http://xspf.org/ns/0/">\n'
          '  <trackList>\n'
          '    <track><location>file:///media/one%20two.mp4</location></track>\n'
          '    <track><location>file:///media/rock&amp;roll.flac</location></track>\n'
          '    <track><location>/media/A&#66;C.mp4</location></track>\n'
          '  </trackList>\n'
          '</playlist>\n';
      expect(parsePlaylist(playlist, extension: 'xspf'), [
        '/media/one two.mp4',
        '/media/rock&roll.flac',
        '/media/ABC.mp4',
      ]);
    });

    test('converts Windows file URIs', () {
      const playlist =
          '<playlist><track><location>'
          'file:///C:/media/one.mp4'
          '</location></track></playlist>';
      expect(parsePlaylist(playlist, extension: 'xspf'), ['C:/media/one.mp4']);
    });
  });

  test('empty input produces no entries', () {
    expect(parsePlaylist(''), isEmpty);
  });

  group('resolvePlaylistPaths', () {
    final base = p.join('base', 'playlists');

    test('joins relative entries onto the playlist directory', () {
      expect(resolvePlaylistPaths(['videos/one.mp4', 'two.mkv'], base), [
        p.join(base, 'videos', 'one.mp4'),
        p.join(base, 'two.mkv'),
      ]);
    });

    test('keeps absolute paths and URIs unchanged', () {
      const entries = [
        r'C:\media\one.mp4',
        r'\\server\share\two.mp4',
        'https://example.com/three.mp4',
      ];
      expect(resolvePlaylistPaths(entries, base), entries);
    });

    test('leaves entries alone when there is no base directory', () {
      const entries = ['videos/one.mp4'];
      expect(resolvePlaylistPaths(entries, null), entries);
    });
  });
}
