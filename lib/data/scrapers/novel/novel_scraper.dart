/// Kontrak scraper novel.
library;

import '../../models/comic.dart' show ComicGenre;
import '../../models/novel.dart';

/// Isi satu chapter novel: judul + daftar paragraf.
class NovelContent {
  final String title;
  final List<String> paragraphs;
  const NovelContent({required this.title, required this.paragraphs});
}

/// Chapter berkoin/terkunci. Aplikasi TIDAK melewati kunci tersebut.
class NovelLockedException implements Exception {
  final String message;
  const NovelLockedException([this.message = 'Chapter ini terkunci (berkoin) di situs sumber.']);
  @override
  String toString() => message;
}

abstract class NovelScraper {
  NovelSourceId get source;
  String get baseUrl => source.baseUrl;

  Map<String, String> get imageHeaders => {'Referer': '$baseUrl/'};

  Future<List<Novel>> browse({int page = 1, NovelFilter filter = const NovelFilter()});
  Future<List<ComicGenre>> getGenres();
  Future<List<Novel>> search(String query, {int page = 1});
  Future<Novel> getDetail(Novel novel);
  Future<NovelContent> getChapter(NovelChapter chapter);
}
