/// Model novel (light novel / web novel).
library;

import 'package:equatable/equatable.dart';

import '../../core/theme/app_theme.dart' show sharedPreferencesInstance;
import 'comic.dart' show ComicGenre, ComicStatusFilter;

enum NovelSourceId { meionovels }

extension NovelSourceIdX on NovelSourceId {
  String get label {
    switch (this) {
      case NovelSourceId.meionovels:
        return 'MeioNovels';
    }
  }

  String get defaultBaseUrl {
    switch (this) {
      case NovelSourceId.meionovels:
        return 'https://meionovels.com';
    }
  }

  String get _prefKey => 'novel_base_$name';

  /// Domain bisa diganti pengguna dari Pengaturan (sama seperti sumber komik).
  String get baseUrl {
    final v = sharedPreferencesInstance.getString(_prefKey);
    if (v != null && v.startsWith('http')) {
      return v.endsWith('/') ? v.substring(0, v.length - 1) : v;
    }
    return defaultBaseUrl;
  }

  Future<void> setBaseUrl(String? url) async {
    if (url == null || url.trim().isEmpty) {
      await sharedPreferencesInstance.remove(_prefKey);
    } else {
      await sharedPreferencesInstance.setString(_prefKey, url.trim());
    }
  }
}

/// Jenis novel (parameter `type` pada halaman jelajah).
enum NovelType { all, webChina, lightJepang, webKorea, webJepang, original }

extension NovelTypeX on NovelType {
  String get label {
    switch (this) {
      case NovelType.all:
        return 'Semua';
      case NovelType.webChina:
        return 'Web Novel China';
      case NovelType.lightJepang:
        return 'Light Novel Jepang';
      case NovelType.webKorea:
        return 'Web Novel Korea';
      case NovelType.webJepang:
        return 'Web Novel Jepang';
      case NovelType.original:
        return 'Original';
    }
  }

  /// Nilai untuk parameter URL (kosong = tanpa filter).
  String get param {
    switch (this) {
      case NovelType.all:
        return '';
      case NovelType.webChina:
        return 'web_novel_china';
      case NovelType.lightJepang:
        return 'light_novel_jepang';
      case NovelType.webKorea:
        return 'web_novel_korea';
      case NovelType.webJepang:
        return 'web_novel_jepang';
      case NovelType.original:
        return 'web_novel_original';
    }
  }
}

enum NovelSort { latest, popular }

extension NovelSortX on NovelSort {
  String get label => this == NovelSort.latest ? 'Terbaru' : 'Populer';
  String get param => this == NovelSort.latest ? 'baru' : 'populer';
}

class NovelFilter extends Equatable {
  final NovelType type;
  final ComicStatusFilter status;
  final NovelSort sort;
  final ComicGenre? genre;

  const NovelFilter({
    this.type = NovelType.all,
    this.status = ComicStatusFilter.all,
    this.sort = NovelSort.latest,
    this.genre,
  });

  /// Filter di luar jenis & urutan (yang ada di tombol filter).
  bool get hasSheetFilters => status != ComicStatusFilter.all || genre != null;

  NovelFilter copyWith({
    NovelType? type,
    ComicStatusFilter? status,
    NovelSort? sort,
    ComicGenre? genre,
    bool clearGenre = false,
  }) =>
      NovelFilter(
        type: type ?? this.type,
        status: status ?? this.status,
        sort: sort ?? this.sort,
        genre: clearGenre ? null : (genre ?? this.genre),
      );

  @override
  List<Object?> get props => [type, status, sort, genre];
}

class NovelChapter extends Equatable {
  final String title;
  final String url;
  final String? number;
  final String? date;

  /// Chapter berkoin / terkunci (hanya penanda; aplikasi tidak melewati kunci).
  final bool locked;

  const NovelChapter({
    required this.title,
    required this.url,
    this.number,
    this.date,
    this.locked = false,
  });

  @override
  List<Object?> get props => [url];
}

class Novel extends Equatable {
  final String id;
  final NovelSourceId source;
  final String title;
  final String slug;
  final String url;
  final String? cover;
  final String? status;
  final String? type;
  final String? author;
  final String? latestChapter;
  final String? synopsis;
  final List<String> genres;

  /// Urutan: terbaru dulu.
  final List<NovelChapter> chapters;

  const Novel({
    required this.id,
    required this.source,
    required this.title,
    required this.slug,
    required this.url,
    this.cover,
    this.status,
    this.type,
    this.author,
    this.latestChapter,
    this.synopsis,
    this.genres = const [],
    this.chapters = const [],
  });

  static String makeId(NovelSourceId s, String slug) => '${s.name}::$slug';

  Novel copyWith({
    String? title,
    String? cover,
    String? status,
    String? type,
    String? author,
    String? latestChapter,
    String? synopsis,
    List<String>? genres,
    List<NovelChapter>? chapters,
  }) {
    return Novel(
      id: id,
      source: source,
      title: title ?? this.title,
      slug: slug,
      url: url,
      cover: cover ?? this.cover,
      status: status ?? this.status,
      type: type ?? this.type,
      author: author ?? this.author,
      latestChapter: latestChapter ?? this.latestChapter,
      synopsis: synopsis ?? this.synopsis,
      genres: genres ?? this.genres,
      chapters: chapters ?? this.chapters,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'source': source.name,
        'title': title,
        'slug': slug,
        'url': url,
        'cover': cover,
        'type': type,
        'latestChapter': latestChapter,
      };

  factory Novel.fromJson(Map<String, dynamic> j) => Novel(
        id: j['id'] as String,
        source: NovelSourceId.values.byName(j['source'] as String),
        title: j['title'] as String,
        slug: j['slug'] as String,
        url: j['url'] as String,
        cover: j['cover'] as String?,
        type: j['type'] as String?,
        latestChapter: j['latestChapter'] as String?,
      );

  @override
  List<Object?> get props => [id];
}
