/// Daftar novel (tab Komik > Novel): jenis, urutan, status, genre, pencarian.
library;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../data/models/comic.dart' show ComicGenre, ComicStatusFilter, ComicStatusFilterX;
import '../../data/models/novel.dart';
import '../../data/repositories/novel_repository.dart';
import 'novel_detail_screen.dart';

class NovelHomeScreen extends StatefulWidget {
  /// Dipanggil saat pengguna memilih "Komik" pada pemilih Komik | Novel.
  final VoidCallback onSwitchToComic;
  const NovelHomeScreen({super.key, required this.onSwitchToComic});

  @override
  State<NovelHomeScreen> createState() => _NovelHomeScreenState();
}

class _NovelHomeScreenState extends State<NovelHomeScreen> {
  NovelFilter _filter = const NovelFilter();
  String _query = '';
  final _search = TextEditingController();
  final _scroll = ScrollController();
  final List<Novel> _items = [];
  int _page = 1;
  bool _loading = false;
  bool _end = false;
  Object? _error;
  int _gen = 0;

  NovelSourceId get _source => NovelSourceId.meionovels;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 500) _loadMore();
    });
    _reload();
  }

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _reload() {
    _gen++;
    _items.clear();
    _page = 1;
    _end = false;
    _error = null;
    setState(() {});
    _loadMore();
  }

  Future<void> _loadMore() async {
    if (_loading || _end) return;
    final gen = _gen;
    setState(() => _loading = true);
    try {
      final sc = novelRepository.scraperFor(_source);
      final list = _query.isNotEmpty
          ? await sc.search(_query, page: _page)
          : await sc.browse(page: _page, filter: _filter);
      if (gen != _gen || !mounted) return;
      final known = _items.map((e) => e.id).toSet();
      final fresh = list.where((n) => !known.contains(n.id)).toList();
      _items.addAll(fresh);
      _page++;
      // Tidak ada data baru -> habis (pencarian hanya satu halaman).
      if (fresh.isEmpty || _query.isNotEmpty) _end = true;
    } catch (e) {
      if (gen != _gen || !mounted) return;
      _error = e;
      _end = true;
    } finally {
      if (gen == _gen && mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openFilter() async {
    final res = await showModalBottomSheet<NovelFilter>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _NovelFilterSheet(
        initial: _filter,
        genresFuture: novelRepository.scraperFor(_source).getGenres(),
      ),
    );
    if (res != null) {
      _filter = res;
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        controller: _scroll,
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text('Novel',
                            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
                      ),
                      SegmentedButton<bool>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(value: false, label: Text('Komik')),
                          ButtonSegment(value: true, label: Text('Novel')),
                        ],
                        selected: const {true},
                        onSelectionChanged: (s) {
                          if (!s.first) widget.onSwitchToComic();
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _search,
                          textInputAction: TextInputAction.search,
                          decoration: InputDecoration(
                            hintText: 'Cari novel…',
                            prefixIcon: const Icon(Icons.search),
                            suffixIcon: _query.isEmpty
                                ? null
                                : IconButton(
                                    icon: const Icon(Icons.close),
                                    onPressed: () {
                                      _search.clear();
                                      _query = '';
                                      _reload();
                                    },
                                  ),
                            isDense: true,
                          ),
                          onSubmitted: (v) {
                            _query = v.trim();
                            _reload();
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filledTonal(
                        tooltip: 'Filter',
                        onPressed: _openFilter,
                        icon: Badge(
                          isLabelVisible: _filter.hasSheetFilters,
                          child: const Icon(Icons.tune),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final t in NovelType.values)
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(t.label),
                              selected: _filter.type == t,
                              onSelected: (_) {
                                _filter = _filter.copyWith(type: t);
                                _search.clear();
                                _query = '';
                                _reload();
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      for (final s in NovelSort.values)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            avatar: Icon(
                              s == NovelSort.latest ? Icons.schedule : Icons.local_fire_department,
                              size: 16,
                              color: scheme.primary,
                            ),
                            label: Text(s.label),
                            selected: _filter.sort == s,
                            onSelected: (_) {
                              _filter = _filter.copyWith(sort: s);
                              _reload();
                            },
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (_items.isEmpty && !_loading)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _error != null ? 'Gagal memuat: $_error' : 'Tidak ada novel ditemukan.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      FilledButton.tonal(onPressed: _reload, child: const Text('Coba lagi')),
                    ],
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              sliver: SliverGrid.builder(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 150,
                  childAspectRatio: 0.58,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                ),
                itemCount: _items.length,
                itemBuilder: (_, i) => NovelCard(novel: _items[i]),
              ),
            ),
          if (_loading)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 90)),
        ],
      ),
    );
  }
}

/// Grid novel sederhana (dipakai tab Favorit).
class NovelGridView extends StatelessWidget {
  final List<Novel> novels;
  const NovelGridView({super.key, required this.novels});

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 150,
        childAspectRatio: 0.58,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
      ),
      itemCount: novels.length,
      itemBuilder: (_, i) => NovelCard(novel: novels[i]),
    );
  }
}

class NovelCard extends StatelessWidget {
  final Novel novel;
  const NovelCard({super.key, required this.novel});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainer,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => NovelDetailScreen(novel: novel)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: NovelCover(novel: novel)),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(novel.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                  if ((novel.latestChapter ?? '').isNotEmpty)
                    Text(novel.latestChapter!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: scheme.primary)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class NovelCover extends StatelessWidget {
  final Novel novel;
  final BoxFit fit;
  const NovelCover({super.key, required this.novel, this.fit = BoxFit.cover});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget fallback() => ColoredBox(
          color: scheme.surfaceContainerHighest,
          child: Center(child: Icon(Icons.auto_stories, color: scheme.outline)),
        );
    final url = novel.cover;
    if (url == null || url.isEmpty) return fallback();
    return CachedNetworkImage(
      imageUrl: url,
      fit: fit,
      httpHeaders: novelRepository.scraperFor(novel.source).imageHeaders,
      placeholder: (_, __) => fallback(),
      errorWidget: (_, __, ___) => fallback(),
    );
  }
}

class _NovelFilterSheet extends StatefulWidget {
  final NovelFilter initial;
  final Future<List<ComicGenre>> genresFuture;
  const _NovelFilterSheet({required this.initial, required this.genresFuture});

  @override
  State<_NovelFilterSheet> createState() => _NovelFilterSheetState();
}

class _NovelFilterSheetState extends State<_NovelFilterSheet> {
  late NovelFilter _f = widget.initial;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Status', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                children: [
                  for (final s in ComicStatusFilter.values)
                    ChoiceChip(
                      label: Text(s.label),
                      selected: _f.status == s,
                      onSelected: (_) => setState(() => _f = _f.copyWith(status: s)),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              const Text('Genre', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              FutureBuilder<List<ComicGenre>>(
                future: widget.genresFuture,
                builder: (_, snap) {
                  if (!snap.hasData) {
                    return const Padding(
                      padding: EdgeInsets.all(8),
                      child: LinearProgressIndicator(),
                    );
                  }
                  return Wrap(
                    spacing: 6,
                    children: [
                      ChoiceChip(
                        label: const Text('Semua'),
                        selected: _f.genre == null,
                        onSelected: (_) => setState(() => _f = _f.copyWith(clearGenre: true)),
                      ),
                      for (final g in snap.data!)
                        ChoiceChip(
                          label: Text(g.label),
                          selected: _f.genre == g,
                          onSelected: (_) => setState(() => _f = _f.copyWith(genre: g)),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(
                      context,
                      _f.copyWith(status: ComicStatusFilter.all, clearGenre: true),
                    ),
                    child: const Text('Reset'),
                  ),
                  const Spacer(),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, _f),
                    child: const Text('Terapkan'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
