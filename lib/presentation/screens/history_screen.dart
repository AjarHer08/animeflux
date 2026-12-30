/// History screen — tampilkan riwayat tonton + resume progress.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/anime.dart';
import '../../data/models/comic.dart';
import '../../data/models/episode.dart';
import '../../data/models/watch_history.dart';
import '../../data/repositories/comic_repository.dart';
import '../providers/favorites_providers.dart';
import '../widgets/comic_cover.dart';
import '../widgets/media_kind_toggle.dart';
import 'comic_detail_screen.dart';
import 'novel_detail_screen.dart';
import '../../data/models/novel.dart' show NovelSourceIdX;
import '../../data/repositories/novel_repository.dart';
import 'novel_home_screen.dart' show NovelCover;
import 'player_screen.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  MediaKind _kind = MediaKind.anime;

  Future<void> _confirmClear() async {
    final isAnime = _kind == MediaKind.anime;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isAnime ? 'Hapus semua riwayat tonton?' : 'Hapus semua riwayat baca?'),
        content: Text(isAnime
            ? 'Semua riwayat tonton anime akan dihapus permanen.'
            : (_kind == MediaKind.novel
                ? 'Daftar riwayat baca novel akan dihapus. Tanda chapter yang sudah dibaca tetap tersimpan.'
                : 'Daftar riwayat baca komik akan dihapus. Tanda chapter yang sudah dibaca tetap tersimpan.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (confirmed != true) return;
    if (isAnime) {
      final repo = await ref.read(historyRepositoryProvider.future);
      await repo.clear();
      ref.invalidate(historyListProvider);
    } else if (_kind == MediaKind.novel) {
      await NovelLibrary.instance.clearHistory();
    } else {
      await ComicLibrary.instance.clearHistory();
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Riwayat',
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_sweep),
                  tooltip: _kind == MediaKind.anime
                      ? 'Hapus semua riwayat tonton'
                      : 'Hapus semua riwayat baca',
                  onPressed: _confirmClear,
                ),
              ],
            ),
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
              MediaKind.comic => const _ComicHistoryList(),
              MediaKind.novel => const _NovelHistoryList(),
            },
          ),
        ],
      ),
    );
  }

  Widget _animeList() {
    final async = ref.watch(historyListProvider);
    return async.when(
      data: (list) {
        if (list.isEmpty) {
          return const _EmptyState(
            icon: Icons.history,
            title: 'Belum ada riwayat',
            description: 'Setelah menonton, riwayat akan muncul di sini untuk resume cepat.',
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: list.length,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (context, i) => _HistoryTile(entry: list[i]),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
    );
  }
}

/// Riwayat baca komik: komik + chapter terakhir + halaman terakhir.
class _ComicHistoryList extends StatelessWidget {
  const _ComicHistoryList();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ComicLibrary.instance,
      builder: (context, _) {
        final list = ComicLibrary.instance.history;
        if (list.isEmpty) {
          return const _EmptyState(
            icon: Icons.history,
            title: 'Belum ada riwayat baca',
            description: 'Setelah membaca chapter komik, riwayatnya akan muncul di sini.',
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: list.length,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (context, i) => _ComicHistoryTile(entry: list[i]),
        );
      },
    );
  }
}

class _ComicHistoryTile extends StatelessWidget {
  final ComicHistoryEntry entry;
  const _ComicHistoryTile({required this.entry});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final comic = entry.comic;
    final pos = ComicLibrary.instance.scrollPos(comic.id, entry.chapterUrl);
    final detail = [
      if (entry.chapterTitle.isNotEmpty) entry.chapterTitle,
      if (pos != null) 'hal. ${pos.page + 1}',
    ].join(' • ');
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(width: 56, height: 80, child: ComicCover(comic: comic)),
      ),
      title: Text(comic.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (detail.isNotEmpty) Text(detail, maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 2),
          Text(
            '${comic.source.label} • ${_ago(entry.at)}',
            style: TextStyle(fontSize: 11, color: scheme.outline),
          ),
        ],
      ),
      trailing: IconButton(
        icon: const Icon(Icons.close, size: 20),
        tooltip: 'Hapus dari riwayat',
        onPressed: () => ComicLibrary.instance.removeHistory(comic.id),
      ),
      // Buka detail komik: tombol "Lanjut" di sana membuka chapter & halaman terakhir.
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ComicDetailScreen(comic: comic)),
      ),
    );
  }

  static String _ago(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return 'Baru saja';
    if (d.inMinutes < 60) return '${d.inMinutes} menit lalu';
    if (d.inHours < 24) return '${d.inHours} jam lalu';
    if (d.inDays < 7) return '${d.inDays} hari lalu';
    return '${t.day.toString().padLeft(2, '0')}/${t.month.toString().padLeft(2, '0')}/${t.year}';
  }
}

class _NovelHistoryList extends StatelessWidget {
  const _NovelHistoryList();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: NovelLibrary.instance,
      builder: (context, _) {
        final list = NovelLibrary.instance.history;
        if (list.isEmpty) {
          return const _EmptyState(
            icon: Icons.history,
            title: 'Belum ada riwayat baca',
            description: 'Setelah membaca chapter novel, riwayatnya akan muncul di sini.',
          );
        }
        final scheme = Theme.of(context).colorScheme;
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: list.length,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (context, i) {
            final e = list[i];
            return ListTile(
              contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(width: 56, height: 80, child: NovelCover(novel: e.novel)),
              ),
              title: Text(e.novel.title, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (e.chapterTitle.isNotEmpty)
                    Text(e.chapterTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  Text(
                    '${e.novel.source.label} • ${_ComicHistoryTile._ago(e.at)}',
                    style: TextStyle(fontSize: 11, color: scheme.outline),
                  ),
                ],
              ),
              trailing: IconButton(
                icon: const Icon(Icons.close, size: 20),
                tooltip: 'Hapus dari riwayat',
                onPressed: () => NovelLibrary.instance.removeHistory(e.novel.id),
              ),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => NovelDetailScreen(novel: e.novel)),
              ),
            );
          },
        );
      },
    );
  }
}

class _HistoryTile extends StatelessWidget {
  final WatchHistoryEntry entry;
  const _HistoryTile({required this.entry});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: entry.animeCover != null
            ? Image.network(
                entry.animeCover!,
                width: 56,
                height: 80,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  width: 56,
                  height: 80,
                  color: scheme.surfaceContainerHighest,
                  child: const Icon(Icons.movie),
                ),
              )
            : Container(
                width: 56,
                height: 80,
                color: scheme.surfaceContainerHighest,
                child: const Icon(Icons.movie),
              ),
      ),
      title: Text(entry.animeTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(entry.episodeTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 4),
          LinearProgressIndicator(
            value: entry.progress,
            minHeight: 4,
            backgroundColor: scheme.surfaceContainerHighest,
            color: scheme.primary,
          ),
          const SizedBox(height: 4),
          Text(
            _formatDuration(entry.position) +
                ' / ' +
                _formatDuration(entry.duration),
            style: TextStyle(fontSize: 11, color: scheme.outline),
          ),
        ],
      ),
      trailing: const Icon(Icons.play_circle_fill),
      onTap: () => _resume(context),
    );
  }

  void _resume(BuildContext context) {
    // Bangun instance Anime minimal dari entry
    final anime = Anime(
      id: entry.animeId,
      source: entry.source,
      title: entry.animeTitle,
      slug: '',
      url: '',
      cover: entry.animeCover,
    );
    final episode = Episode(
      id: entry.episodeId,
      animeId: entry.animeId,
      source: entry.source,
      title: entry.episodeTitle,
      url: entry.episodeUrl,
    );
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PlayerScreen(
          anime: anime,
          episode: episode,
          resumeFrom: entry.position,
        ),
      ),
    );
  }

  String _formatDuration(Duration d) {
    if (d.inHours > 0) {
      return '${d.inHours}:${(d.inMinutes % 60).toString().padLeft(2, '0')}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
    }
    return '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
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
