/// Favorites screen.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/anime.dart';
import '../../data/repositories/comic_repository.dart';
import '../../data/repositories/novel_repository.dart';
import '../providers/favorites_providers.dart';
import '../widgets/anime_grid.dart';
import '../widgets/media_kind_toggle.dart';
import 'comic_home_screen.dart' show ComicGridView;
import 'detail_screen.dart';
import 'novel_home_screen.dart' show NovelGridView;

class FavoritesScreen extends ConsumerStatefulWidget {
  const FavoritesScreen({super.key});

  @override
  ConsumerState<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends ConsumerState<FavoritesScreen> {
  MediaKind _kind = MediaKind.anime;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text('Favorit',
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: MediaKindToggle(
              value: _kind,
              onChanged: (k) => setState(() => _kind = k),
            ),
          ),
          Expanded(
            child: switch (_kind) {
              MediaKind.anime => _animeList(),
              MediaKind.comic => const _ComicBookmarks(),
              MediaKind.novel => const _NovelBookmarks(),
            },
          ),
        ],
      ),
    );
  }

  Widget _animeList() {
    final async = ref.watch(favoritesListProvider);
    return async.when(
      data: (list) {
        if (list.isEmpty) {
          return const _EmptyState(
            icon: Icons.bookmark_outline,
            title: 'Belum ada favorit',
            description: 'Tekan ikon bookmark di halaman detail anime untuk menyimpan ke favorit.',
          );
        }
        return AnimeGrid(
          animes: list,
          onTap: (a) => _goToDetail(context, a),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
    );
  }

  void _goToDetail(BuildContext context, Anime anime) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => DetailScreen(anime: anime)),
    );
  }
}

/// Bookmark komik (dari ikon bookmark di halaman detail komik).
class _ComicBookmarks extends StatelessWidget {
  const _ComicBookmarks();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ComicLibrary.instance,
      builder: (context, _) {
        final list = ComicLibrary.instance.bookmarks;
        if (list.isEmpty) {
          return const _EmptyState(
            icon: Icons.bookmark_outline,
            title: 'Belum ada favorit komik',
            description: 'Tekan ikon bookmark di halaman detail komik untuk menyimpan ke favorit.',
          );
        }
        return ComicGridView(comics: list);
      },
    );
  }
}

class _NovelBookmarks extends StatelessWidget {
  const _NovelBookmarks();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: NovelLibrary.instance,
      builder: (context, _) {
        final list = NovelLibrary.instance.bookmarks;
        if (list.isEmpty) {
          return const _EmptyState(
            icon: Icons.bookmark_outline,
            title: 'Belum ada favorit novel',
            description: 'Tekan ikon bookmark di halaman detail novel untuk menyimpan ke favorit.',
          );
        }
        return NovelGridView(novels: list);
      },
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 72, color: scheme.outline),
            const SizedBox(height: 16),
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              description,
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.outline, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}
