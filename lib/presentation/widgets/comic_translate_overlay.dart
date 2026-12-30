/// Lapisan terjemahan di atas satu halaman komik: OCR tiap balon teks lalu
/// menimpanya dengan teks terjemahan tepat di posisi balon aslinya.
library;

import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';

import '../../core/translation/ocr_service.dart';
import '../../core/translation/translation_prefs.dart';
import '../../core/translation/translation_service.dart';
import '../../data/models/comic.dart';
import 'comic_image.dart';

class _TBlock {
  final Rect rect;
  final String text;
  const _TBlock(this.rect, this.text);
}

class _TPage {
  final Size size;
  final List<_TBlock> blocks;
  const _TPage(this.size, this.blocks);
}

/// Cache hasil per halaman + pengaturan (hindari OCR & terjemah ulang saat di-scroll).
final Map<String, _TPage> _cache = {};

class ComicTranslateOverlay extends StatefulWidget {
  final ComicSourceId source;
  final String url;
  final String? localPath;
  const ComicTranslateOverlay({super.key, required this.source, required this.url, this.localPath});

  @override
  State<ComicTranslateOverlay> createState() => _ComicTranslateOverlayState();
}

class _ComicTranslateOverlayState extends State<ComicTranslateOverlay> {
  late Future<_TPage> _future = _run();
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  String get _key => '${widget.localPath ?? widget.url}|${TranslationPrefs.instance.signature}';

  Future<String> _file() async {
    final local = widget.localPath;
    if (local != null) return local;
    final u = normalizeImageUrl(widget.url);
    final attempts = <(String, Map<String, String>)>[
      (u, await ComicImageHeaders.build(widget.source, u)),
      (u, ComicImageHeaders.uaOnly()),
      (proxiedImageUrl(u), const <String, String>{}),
    ];
    Object? last;
    for (final a in attempts) {
      try {
        final f = await DefaultCacheManager().getSingleFile(a.$1, headers: a.$2);
        return f.path;
      } catch (e) {
        last = e;
      }
    }
    throw Exception('Gambar tidak bisa diambil: $last');
  }

  Future<_TPage> _run() async {
    try {
      return await _runInner();
    } on OcrCancelled {
      return const _TPage(Size.zero, []);
    }
  }

  Future<_TPage> _runInner() async {
    final key = _key;
    final hit = _cache[key];
    if (hit != null) return hit;
    final prefs = TranslationPrefs.instance;
    final path = await _file();
    final ocr = await OcrService.read(path, prefs.source, cancelled: () => _disposed);
    if (ocr.blocks.isEmpty) {
      final empty = _TPage(ocr.size, const []);
      _cache[key] = empty;
      return empty;
    }
    final tr = await TranslationService.instance.translate([for (final b in ocr.blocks) b.text]);
    final blocks = <_TBlock>[];
    for (var i = 0; i < ocr.blocks.length; i++) {
      final t = tr[i].trim();
      if (t.isEmpty || t == ocr.blocks[i].text) continue;
      blocks.add(_TBlock(ocr.blocks[i].rect, t));
    }
    final page = _TPage(ocr.size, blocks);
    _cache[key] = page;
    return page;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_TPage>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Align(
            alignment: Alignment.topRight,
            child: Padding(
              padding: EdgeInsets.all(8),
              child: _Chip(text: 'Menerjemahkan…', busy: true),
            ),
          );
        }
        if (snap.hasError) {
          return Align(
            alignment: Alignment.topRight,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: GestureDetector(
                onTap: () => setState(() => _future = _run()),
                child: const _Chip(text: 'Gagal menerjemahkan — ketuk untuk ulang'),
              ),
            ),
          );
        }
        final page = snap.data!;
        if (page.size.width <= 0) return const SizedBox.shrink();
        return LayoutBuilder(
          builder: (context, c) {
            final scale = c.maxWidth / page.size.width;
            final dispH = page.size.height * scale;
            final dy = c.maxHeight.isFinite ? ((c.maxHeight - dispH) / 2).clamp(0.0, double.infinity) : 0.0;
            return Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                for (final b in page.blocks)
                  Positioned(
                    left: b.rect.left * scale - 3,
                    top: dy + b.rect.top * scale - 3,
                    width: b.rect.width * scale + 6,
                    height: b.rect.height * scale + 6,
                    child: Container(
                      alignment: Alignment.center,
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.94),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: SizedBox(
                          width: b.rect.width * scale,
                          child: Text(
                            b.text,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.black,
                              fontSize: 15,
                              height: 1.15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }
}

class _Chip extends StatelessWidget {
  final String text;
  final bool busy;
  const _Chip({required this.text, this.busy = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(12)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (busy)
            const SizedBox(
              width: 12,
              height: 12,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
            ),
          if (busy) const SizedBox(width: 6),
          Text(text, style: const TextStyle(color: Colors.white, fontSize: 11)),
        ],
      ),
    );
  }
}
