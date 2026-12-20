import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';

import '../core/constants/app_colors.dart';
import '../core/constants/app_constants.dart';
import '../core/platform/file_reader.dart';
import '../core/utils/playlist_parser.dart';
import '../features/player/player_controller.dart';
import '../features/player/player_screen.dart';
import '../features/settings/settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;
  bool _searching = false;
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pc = context.watch<PlayerController>();
    return Scaffold(
      appBar: AppBar(
        title: _searching
            ? TextField(
                controller: _searchController,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Search media',
                  border: InputBorder.none,
                ),
                onChanged: (value) => setState(() => _searchQuery = value),
              )
            : Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: const BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.play_arrow,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Text('HIMAL'),
                ],
              ),
        actions: [
          IconButton(
            icon: Icon(_searching ? Icons.close : Icons.search),
            tooltip: _searching ? 'Close search' : 'Search',
            onPressed: () {
              setState(() {
                _searching = !_searching;
                if (!_searching) {
                  _searchQuery = '';
                  _searchController.clear();
                }
              });
            },
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: 'Settings',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      body: IndexedStack(
        index: _tab,
        children: [
          _LibraryTab(controller: pc, query: _searchQuery),
          _RecentTab(controller: pc, query: _searchQuery),
          _FavoritesTab(controller: pc, query: _searchQuery),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.video_library),
            label: 'Library',
          ),
          NavigationDestination(icon: Icon(Icons.history), label: 'Recent'),
          NavigationDestination(icon: Icon(Icons.favorite), label: 'Favorites'),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openFile(context, pc),
        icon: const Icon(Icons.add),
        label: const Text('Open'),
      ),
    );
  }

  Future<void> _openFile(BuildContext context, PlayerController pc) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: [
        ...AppConstants.mediaExtensions,
        ...AppConstants.playlistExtensions,
      ],
      allowMultiple: true,
      withData: kIsWeb,
    );
    if (result == null || result.files.isEmpty) return;

    final items = <MediaItem>[];
    var skippedPlaylists = 0;
    for (final file in result.files) {
      final extension = p.extension(file.name).toLowerCase().replaceFirst(
        '.',
        '',
      );
      if (AppConstants.playlistExtensions.contains(extension)) {
        final imported = await _importPlaylist(file, extension);
        if (imported == null) {
          skippedPlaylists++;
        } else {
          items.addAll(imported);
        }
        continue;
      }
      final item = _mediaItemFor(file);
      if (item != null) items.add(item);
    }

    if (!context.mounted) return;
    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            skippedPlaylists > 0
                ? 'The selected playlist is empty or could not be read.'
                : 'Could not access the selected media.',
          ),
        ),
      );
      return;
    }
    if (skippedPlaylists > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            skippedPlaylists == 1
                ? 'A playlist was skipped (empty or unreadable).'
                : '$skippedPlaylists playlists were skipped (empty or unreadable).',
          ),
        ),
      );
    }
    await pc.openItems(items);
    if (!context.mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const PlayerScreen()),
    );
  }

  MediaItem? _mediaItemFor(PlatformFile file) {
    final path = file.path;
    if (path != null) {
      return MediaItem(path: path, title: file.name);
    }
    final bytes = file.bytes;
    if (kIsWeb && bytes != null) {
      return MediaItem(path: file.name, title: file.name, bytes: bytes);
    }
    return null;
  }

  /// Expands a playlist file into queue items, resolving relative entries
  /// against the playlist's directory. Returns null when nothing usable was
  /// found.
  Future<List<MediaItem>?> _importPlaylist(
    PlatformFile file,
    String extension,
  ) async {
    final text = await _readPlaylistText(file);
    if (text == null) return null;
    final path = file.path;
    final paths = resolvePlaylistPaths(
      parsePlaylist(text, extension: extension),
      path == null ? null : p.dirname(path),
    );
    if (paths.isEmpty) return null;
    return paths
        .map(
          (path) => MediaItem(
            path: path,
            title: p.basenameWithoutExtension(path),
          ),
        )
        .toList();
  }

  Future<String?> _readPlaylistText(PlatformFile file) async {
    final bytes = file.bytes;
    if (bytes != null) return utf8.decode(bytes, allowMalformed: true);
    final path = file.path;
    if (path == null) return null;
    return readTextFile(path);
  }
}

class _LibraryTab extends StatelessWidget {
  final PlayerController controller;
  final String query;
  const _LibraryTab({required this.controller, required this.query});

  @override
  Widget build(BuildContext context) {
    final items = controller.recent.where((item) {
      if (query.isEmpty) return true;
      final needle = query.toLowerCase();
      return item.displayName.toLowerCase().contains(needle) ||
          item.extension.toLowerCase().contains(needle);
    }).toList();
    if (items.isNotEmpty) {
      return ListView.builder(
        itemCount: items.length,
        itemBuilder: (context, i) =>
            _MediaTile(item: items[i], controller: controller),
      );
    }
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.video_library_outlined,
            size: 80,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 16),
          Text(
            'Your library is empty',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            'Tap "Open" to play a video or audio file.',
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: Colors.grey),
          ),
          const SizedBox(height: 24),
          const Wrap(
            spacing: 8,
            children: [
              _FormatChip('MP4'),
              _FormatChip('MKV'),
              _FormatChip('AVI'),
              _FormatChip('WebM'),
              _FormatChip('FLAC'),
              _FormatChip('HDR'),
              _FormatChip('Dolby Vision'),
            ],
          ),
        ],
      ),
    );
  }
}

class _FormatChip extends StatelessWidget {
  final String label;
  const _FormatChip(this.label);
  @override
  Widget build(BuildContext context) {
    return Chip(label: Text(label));
  }
}

class _RecentTab extends StatelessWidget {
  final PlayerController controller;
  final String query;
  const _RecentTab({required this.controller, required this.query});

  @override
  Widget build(BuildContext context) {
    final items = controller.recent.where((item) {
      if (query.isEmpty) return true;
      final needle = query.toLowerCase();
      return item.displayName.toLowerCase().contains(needle) ||
          item.extension.toLowerCase().contains(needle);
    }).toList();
    if (items.isEmpty) {
      return Center(
        child: Text(query.isEmpty ? 'No recent files' : 'No matching media'),
      );
    }
    return ListView.builder(
      itemCount: items.length,
      itemBuilder: (context, i) {
        final item = items[i];
        return ListTile(
          leading: Icon(item.isAudio ? Icons.audiotrack : Icons.movie),
          title: Text(item.displayName),
          subtitle: Text(item.extension.toUpperCase()),
          trailing: IconButton(
            icon: Icon(
              controller.isFavorite(item.path)
                  ? Icons.favorite
                  : Icons.favorite_border,
              color: controller.isFavorite(item.path) ? Colors.red : null,
            ),
            onPressed: () => controller.toggleFavorite(item),
          ),
          onTap: () async {
            await controller.open(item);
            if (!context.mounted) return;
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const PlayerScreen()),
            );
          },
        );
      },
    );
  }
}

class _FavoritesTab extends StatelessWidget {
  final PlayerController controller;
  final String query;
  const _FavoritesTab({required this.controller, required this.query});

  @override
  Widget build(BuildContext context) {
    final items = controller.favorites.where((item) {
      if (query.isEmpty) return true;
      final needle = query.toLowerCase();
      return item.displayName.toLowerCase().contains(needle) ||
          item.extension.toLowerCase().contains(needle);
    }).toList();
    if (items.isEmpty) {
      return Center(
        child: Text(
          query.isEmpty ? 'No favorites yet' : 'No matching favorites',
        ),
      );
    }
    return ListView.builder(
      itemCount: items.length,
      itemBuilder: (context, i) {
        final item = items[i];
        return ListTile(
          leading: Icon(item.isAudio ? Icons.audiotrack : Icons.movie),
          title: Text(item.displayName),
          subtitle: Text(item.extension.toUpperCase()),
          onTap: () async {
            await controller.open(item);
            if (!context.mounted) return;
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const PlayerScreen()),
            );
          },
        );
      },
    );
  }
}

class _MediaTile extends StatelessWidget {
  final MediaItem item;
  final PlayerController controller;

  const _MediaTile({required this.item, required this.controller});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(item.isAudio ? Icons.audiotrack : Icons.movie),
      title: Text(item.displayName),
      subtitle: Text(item.extension.toUpperCase()),
      trailing: IconButton(
        icon: Icon(
          controller.isFavorite(item.path)
              ? Icons.favorite
              : Icons.favorite_border,
          color: controller.isFavorite(item.path) ? Colors.red : null,
        ),
        onPressed: () => controller.toggleFavorite(item),
      ),
      onTap: () async {
        await controller.open(item);
        if (!context.mounted) return;
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const PlayerScreen()),
        );
      },
    );
  }
}
