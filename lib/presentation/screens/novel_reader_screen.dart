/// Pembaca novel: latar kustom (warna / gambar), tap untuk sembunyikan bar,
/// chapter sebelumnya/berikutnya, posisi baca tersimpan.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/novel_reader_prefs.dart';
import '../../data/models/novel.dart';
import '../../data/repositories/novel_repository.dart';
import '../../data/scrapers/novel/novel_scraper.dart';
import '../widgets/novel_reader_settings_sheet.dart';

class NovelReaderScreen extends StatefulWidget {
  final Novel novel;

  /// Indeks pada `novel.chapters` (urutan terbaru dulu).
  final int index;
  const NovelReaderScreen({super.key, required this.novel, required this.index});

  @override
  State<NovelReaderScreen> createState() => _NovelReaderScreenState();
}

class _NovelReaderScreenState extends State<NovelReaderScreen> {
  final _prefs = NovelReaderPrefs.instance;
  final _lib = NovelLibrary.instance;
  final _scroll = ScrollController();
  late int _index = widget.index;
  Future<NovelContent>? _future;
  bool _bars = true;
  bool _restored = false;

  NovelChapter get _chapter => widget.novel.chapters[_index];

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _load();
  }

  @override
  void dispose() {
    _saveScroll();
    _scroll.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _load() {
    _restored = false;
    final ch = _chapter;
    _future = novelRepository.scraperFor(widget.novel.source).getChapter(ch).then((c) {
      _lib.markRead(widget.novel.id, ch, novel: widget.novel);
      return c;
    });
    setState(() {});
  }

  void _saveScroll() {
    if (!_scroll.hasClients || !_restored) return;
    final max = _scroll.position.maxScrollExtent;
    if (max <= 0) return;
    _lib.saveScroll(widget.novel.id, _chapter, (_scroll.offset / max).clamp(0.0, 1.0).toDouble());
  }

  void _restore() {
    if (_restored) return;
    _restored = true;
    final frac = _lib.scrollFraction(widget.novel.id, _chapter.url);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients || frac == null) return;
      _scroll.jumpTo(_scroll.position.maxScrollExtent * frac);
    });
  }

  void _go(int i) {
    if (i < 0 || i >= widget.novel.chapters.length) return;
    _saveScroll();
    _index = i;
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _prefs,
      builder: (context, _) {
        final fg = _prefs.effectiveForeground;
        final bg = _prefs.background;
        final img = _prefs.hasImage ? File(_prefs.bgImagePath!) : null;
        final dark = bg.computeLuminance() < 0.5;
        return Scaffold(
          backgroundColor: bg,
          body: Stack(
            fit: StackFit.expand,
            children: [
              if (img != null) ...[
                Image.file(img, fit: BoxFit.cover),
                ColoredBox(color: bg.withOpacity(_prefs.bgDim)),
              ],
              GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: () => setState(() => _bars = !_bars),
                child: NotificationListener<ScrollEndNotification>(
                  onNotification: (_) {
                    _saveScroll();
                    return false;
                  },
                  child: FutureBuilder<NovelContent>(
                    future: _future,
                    builder: (context, snap) {
                      if (snap.connectionState != ConnectionState.done) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (snap.hasError) {
                        final locked = snap.error is NovelLockedException;
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(locked ? Icons.lock_outline : Icons.error_outline, color: fg, size: 40),
                                const SizedBox(height: 8),
                                Text('${snap.error}',
                                    textAlign: TextAlign.center, style: TextStyle(color: fg)),
                                const SizedBox(height: 12),
                                if (!locked) FilledButton.tonal(onPressed: _load, child: const Text('Coba lagi')),
                              ],
                            ),
                          ),
                        );
                      }
                      final c = snap.data!;
                      _restore();
                      final top = MediaQuery.paddingOf(context).top + 64;
                      final style = TextStyle(
                        color: fg,
                        fontSize: _prefs.fontSize,
                        height: _prefs.lineHeight,
                        fontFamily: _prefs.fontFamily,
                      );
                      return ListView(
                        controller: _scroll,
                        padding: EdgeInsets.fromLTRB(_prefs.sidePadding, top, _prefs.sidePadding, 120),
                        children: [
                          Text(c.title,
                              style: style.copyWith(fontSize: _prefs.fontSize + 4, fontWeight: FontWeight.w700)),
                          SizedBox(height: _prefs.paragraphSpacing * 1.5),
                          for (final p in c.paragraphs)
                            Padding(
                              padding: EdgeInsets.only(bottom: _prefs.paragraphSpacing),
                              child: Text(
                                p,
                                style: style,
                                textAlign: _prefs.justify ? TextAlign.justify : TextAlign.start,
                              ),
                            ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: _index < widget.novel.chapters.length - 1
                                      ? () => _go(_index + 1)
                                      : null,
                                  child: const Text('Sebelumnya'),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: FilledButton(
                                  onPressed: _index > 0 ? () => _go(_index - 1) : null,
                                  child: const Text('Berikutnya'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
              if (_bars)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: Material(
                    color: (dark ? Colors.black : Colors.white).withOpacity(0.85),
                    child: SafeArea(
                      bottom: false,
                      child: Row(
                        children: [
                          IconButton(
                            icon: Icon(Icons.arrow_back, color: dark ? Colors.white : Colors.black),
                            onPressed: () => Navigator.pop(context),
                          ),
                          Expanded(
                            child: Text(
                              _chapter.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: dark ? Colors.white : Colors.black),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Tampilan',
                            icon: Icon(Icons.text_fields, color: dark ? Colors.white : Colors.black),
                            onPressed: () => showModalBottomSheet<void>(
                              context: context,
                              isScrollControlled: true,
                              builder: (_) => const NovelReaderSettingsSheet(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
