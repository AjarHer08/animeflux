/// Repository novel + perpustakaan lokal (bookmark, progres, riwayat).
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../core/theme/app_theme.dart' show sharedPreferencesInstance;
import '../models/novel.dart';
import '../scrapers/novel/meionovels_scraper.dart';
import '../scrapers/novel/novel_scraper.dart';

class NovelRepository {
  final Map<NovelSourceId, NovelScraper> _scrapers = {
    NovelSourceId.meionovels: MeioNovelsScraper(),
  };

  NovelScraper scraperFor(NovelSourceId id) => _scrapers[id]!;
}

final novelRepository = NovelRepository();

class NovelHistoryEntry {
  final Novel novel;
  final String chapterUrl;
  final String chapterTitle;
  final DateTime at;

  const NovelHistoryEntry({
    required this.novel,
    required this.chapterUrl,
    required this.chapterTitle,
    required this.at,
  });

  Map<String, dynamic> toJson() => {
        'novel': novel.toJson(),
        'chapterUrl': chapterUrl,
        'chapterTitle': chapterTitle,
        'at': at.toIso8601String(),
      };

  factory NovelHistoryEntry.fromJson(Map<String, dynamic> j) => NovelHistoryEntry(
        novel: Novel.fromJson(Map<String, dynamic>.from(j['novel'] as Map)),
        chapterUrl: j['chapterUrl'] as String,
        chapterTitle: (j['chapterTitle'] as String?) ?? '',
        at: DateTime.tryParse((j['at'] as String?) ?? '') ?? DateTime.now(),
      );
}

class NovelLibrary extends ChangeNotifier {
  NovelLibrary._() {
    _load();
  }
  static final NovelLibrary instance = NovelLibrary._();

  static const _bmKey = 'novel_bookmarks_v1';
  static const _progKey = 'novel_progress_v1';
  static const _histKey = 'novel_history_v1';
  static const _histMax = 200;

  final List<Novel> _bookmarks = [];
  final Map<String, Map<String, dynamic>> _progress = {};
  final List<NovelHistoryEntry> _history = [];

  List<Novel> get bookmarks => List.unmodifiable(_bookmarks);
  List<NovelHistoryEntry> get history => List.unmodifiable(_history);
  bool isBookmarked(String id) => _bookmarks.any((n) => n.id == id);

  void _load() {
    final prefs = sharedPreferencesInstance;
    for (final s in prefs.getStringList(_bmKey) ?? const <String>[]) {
      try {
        _bookmarks.add(Novel.fromJson(jsonDecode(s) as Map<String, dynamic>));
      } catch (_) {}
    }
    try {
      final raw = prefs.getString(_progKey);
      if (raw != null) {
        (jsonDecode(raw) as Map<String, dynamic>).forEach((k, v) {
          _progress[k] = Map<String, dynamic>.from(v as Map);
        });
      }
    } catch (_) {}
    for (final s in prefs.getStringList(_histKey) ?? const <String>[]) {
      try {
        _history.add(NovelHistoryEntry.fromJson(jsonDecode(s) as Map<String, dynamic>));
      } catch (_) {}
    }
  }

  Future<void> toggleBookmark(Novel n) async {
    final i = _bookmarks.indexWhere((e) => e.id == n.id);
    if (i >= 0) {
      _bookmarks.removeAt(i);
    } else {
      _bookmarks.insert(0, n);
    }
    await sharedPreferencesInstance
        .setStringList(_bmKey, _bookmarks.map((e) => jsonEncode(e.toJson())).toList());
    notifyListeners();
  }

  ({String url, String title})? lastRead(String novelId) {
    final p = _progress[novelId];
    if (p == null || p['last'] == null) return null;
    return (url: p['last'] as String, title: (p['title'] as String?) ?? '');
  }

  bool isRead(String novelId, String chapterUrl) {
    final read = (_progress[novelId]?['read'] as List?)?.cast<String>() ?? const <String>[];
    return read.contains(chapterUrl);
  }

  Future<void> markRead(String novelId, NovelChapter ch, {Novel? novel}) async {
    final p = _progress.putIfAbsent(novelId, () => <String, dynamic>{});
    final read = ((p['read'] as List?)?.cast<String>() ?? <String>[]).toList();
    if (!read.contains(ch.url)) read.add(ch.url);
    if (read.length > 800) read.removeRange(0, read.length - 800);
    p['read'] = read;
    p['last'] = ch.url;
    p['title'] = ch.title;
    await sharedPreferencesInstance.setString(_progKey, jsonEncode(_progress));
    if (novel != null) await _recordHistory(novel, ch);
    notifyListeners();
  }

  Future<void> _recordHistory(Novel novel, NovelChapter ch) async {
    _history.removeWhere((e) => e.novel.id == novel.id);
    _history.insert(
      0,
      NovelHistoryEntry(novel: novel, chapterUrl: ch.url, chapterTitle: ch.title, at: DateTime.now()),
    );
    if (_history.length > _histMax) _history.removeRange(_histMax, _history.length);
    await _persistHistory();
  }

  Future<void> _persistHistory() => sharedPreferencesInstance
      .setStringList(_histKey, _history.map((e) => jsonEncode(e.toJson())).toList());

  Future<void> removeHistory(String novelId) async {
    _history.removeWhere((e) => e.novel.id == novelId);
    await _persistHistory();
    notifyListeners();
  }

  Future<void> clearHistory() async {
    _history.clear();
    await sharedPreferencesInstance.remove(_histKey);
    notifyListeners();
  }

  /// Fraksi scroll 0..1 pada chapter [chapterUrl] (null bila bukan chapter yang tersimpan).
  double? scrollFraction(String novelId, String chapterUrl) {
    final pos = _progress[novelId]?['pos'];
    if (pos is! Map || pos['url'] != chapterUrl) return null;
    return ((pos['frac'] as num?)?.toDouble() ?? 0.0).clamp(0.0, 1.0).toDouble();
  }

  /// Simpan posisi baca (tanpa notifyListeners agar UI tidak dibangun ulang saat scroll).
  Future<void> saveScroll(String novelId, NovelChapter ch, double frac) async {
    final p = _progress.putIfAbsent(novelId, () => <String, dynamic>{});
    p['pos'] = {'url': ch.url, 'frac': double.parse(frac.toStringAsFixed(3))};
    p['last'] = ch.url;
    p['title'] = ch.title;
    await sharedPreferencesInstance.setString(_progKey, jsonEncode(_progress));
  }
}
