/// Detail novel: info, bookmark, daftar chapter (chapter berkoin ditandai).
library;

import 'package:flutter/material.dart';

import '../../data/models/novel.dart';
import '../../data/repositories/novel_repository.dart';
import 'browser_screen.dart';
import 'novel_home_screen.dart' show NovelCover;
import 'novel_reader_screen.dart';

class NovelDetailScreen extends StatefulWidget {
  final Novel novel;
  const NovelDetailScreen({super.key, required this.novel});

  @override
  State<NovelDetailScreen> createState() => _NovelDetailScreenState();
}

class _NovelDetailScreenState extends State<NovelDetailScreen> {
  late Future<Novel> _future;
  final _lib = NovelLibrary.instance;

  @override
  void initState() {
    super.initState();
    _future = novelRepository.scraperFor(widget.novel.source).getDetail(widget.novel);
    _lib.addListener(_rebuild);
  }

  @override
  void dispose() {
    _lib.removeListener(_rebuild);
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  void _open(Novel n, int index) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => NovelReaderScreen(novel: n, index: index)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.novel.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: 'Buka di browser',
            icon: const Icon(Icons.public),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => BrowserScreen(url: widget.novel.url, title: widget.novel.title),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Favorit',
            icon: Icon(_lib.isBookmarked(widget.novel.id) ? Icons.bookmark : Icons.bookmark_border),
            onPressed: () => _lib.toggleBookmark(widget.novel),
          ),
        ],
      ),
      body: FutureBuilder<Novel>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Gagal memuat: ${snap.error}', textAlign: TextAlign.center),
                    const SizedBox(height: 8),
                    FilledButton.tonal(
                      onPressed: () => setState(() {
                        _future = novelRepository
                            .scraperFor(widget.novel.source)
                            .getDetail(widget.novel);
                      }),
                      child: const Text('Coba lagi'),
                    ),
                  ],
                ),
              ),
            );
          }
          final n = snap.data!;
          final last = _lib.lastRead(n.id);
          final lastIdx = last == null ? -1 : n.chapters.indexWhere((c) => c.url == last.url);
          return ListView(
            padding: const EdgeInsets.only(bottom: 40),
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 110,
                      height: 160,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: NovelCover(novel: n),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(n.title,
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 6),
                          if ((n.type ?? '').isNotEmpty) Text(n.type!),
                          if ((n.status ?? '').isNotEmpty) Text('Status: ${n.status}'),
                          if ((n.author ?? '').isNotEmpty) Text('Penulis: ${n.author}'),
                          Text('${n.chapters.length} chapter'),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (n.genres.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [for (final g in n.genres) Chip(label: Text(g))],
                  ),
                ),
              if ((n.synopsis ?? '').isNotEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(n.synopsis!),
                ),
              if (n.chapters.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          icon: const Icon(Icons.play_arrow),
                          label: Text(lastIdx >= 0 ? 'Lanjutkan baca' : 'Mulai baca'),
                          onPressed: () => _open(n, lastIdx >= 0 ? lastIdx : n.chapters.length - 1),
                        ),
                      ),
                    ],
                  ),
                ),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Text('Chapter', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
              if (n.chapters.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Daftar chapter tidak ditemukan.'),
                ),
              for (var i = 0; i < n.chapters.length; i++)
                ListTile(
                  dense: true,
                  title: Text(
                    n.chapters[i].title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _lib.isRead(n.id, n.chapters[i].url) ? scheme.outline : null,
                    ),
                  ),
                  subtitle: n.chapters[i].date == null ? null : Text(n.chapters[i].date!),
                  trailing: n.chapters[i].locked
                      ? Icon(Icons.lock_outline, size: 18, color: scheme.outline)
                      : null,
                  onTap: () => _open(n, i),
                ),
            ],
          );
        },
      ),
    );
  }
}
