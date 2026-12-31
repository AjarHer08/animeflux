/// MangaDex lewat API resmi (https://api.mangadex.org/docs/) — bukan scraping HTML.
///
/// - Daftar & pencarian: `GET /manga` (+ `includes[]=cover_art|author`)
/// - Genre: `GET /manga/tag`
/// - Chapter: `GET /manga/{id}/feed` (bahasa dipilih pengguna di Pengaturan)
/// - Halaman: `GET /at-home/server/{chapterId}` -> `{baseUrl}/data/{hash}/{file}`
library;

import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';

import '../../../core/theme/app_theme.dart' show sharedPreferencesInstance;
import '../../models/comic.dart';
import 'comic_scraper.dart';

const String _kUploads = 'https://uploads.mangadex.org';

/// MangaDex mewajibkan User-Agent sendiri (tidak boleh meniru browser).
const String _kUserAgent = 'AnimeFlux/1.2 (+https://github.com/AjarHer08/animeflux)';

/// Sama dengan bawaan situs MangaDex: tanpa konten pornografi.
const List<String> _kRatings = ['safe', 'suggestive', 'erotica'];

const List<String> _kMonths = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
];

/// Pengaturan bahasa chapter MangaDex.
class MangaDexPrefs {
  MangaDexPrefs._();
  static const _key = 'mangadex_langs';

  /// Kode bahasa -> nama tampil. Urutan = prioritas bila satu chapter tersedia
  /// dalam beberapa bahasa (yang paling atas dipilih).
  static const Map<String, String> languages = {
    'id': 'Indonesia',
    'en': 'Inggris',
    'ja': 'Jepang (raw)',
    'ko': 'Korea (raw)',
    'zh': 'Mandarin (raw)',
  };

  /// Bahasa terpilih (bawaan: Indonesia + Inggris), urut sesuai prioritas.
  static List<String> get selected {
    final saved = sharedPreferencesInstance.getStringList(_key);
    final list = <String>[
      for (final l in languages.keys)
        if (saved == null ? (l == 'id' || l == 'en') : saved.contains(l)) l,
    ];
    return list.isEmpty ? const ['id', 'en'] : list;
  }

  static Future<void> setSelected(List<String> langs) =>
      sharedPreferencesInstance.setStringList(_key, langs);
}

class MangaDexScraper extends ComicScraper {
  MangaDexScraper()
      : _dio = Dio(BaseOptions(
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 30),
          headers: {'User-Agent': _kUserAgent, 'Accept': 'application/json'},
          validateStatus: (s) => s != null,
        )) {
    // Bila koneksi biasa gagal (mis. DNS diblokir ISP), pakai alamat IP dari
    // DNS-over-HTTPS (Cloudflare) tetapi tetap berbicara TLS ke nama host asli.
    _dio.httpClientAdapter = IOHttpClientAdapter(createHttpClient: () {
      final c = HttpClient();
      c.connectionFactory = (Uri uri, String? proxyHost, int? proxyPort) async {
        if (proxyHost != null && proxyPort != null) {
          return Socket.startConnect(proxyHost, proxyPort);
        }
        if (_useDoh) {
          try {
            final ips = await _resolveDoh(uri.host);
            if (ips.isNotEmpty) {
              return Socket.startConnect(ips.first, uri.port == 0 ? 443 : uri.port);
            }
          } catch (_) {}
        }
        return Socket.startConnect(uri.host, uri.port == 0 ? 443 : uri.port);
      };
      return c;
    });
  }

  /// Aktif setelah koneksi biasa gagal; bertahan selama aplikasi berjalan.
  static bool _useDoh = false;
  static final Map<String, (List<InternetAddress>, DateTime)> _dohCache = {};

  static Future<List<InternetAddress>> _resolveDoh(String host) async {
    final hit = _dohCache[host];
    if (hit != null && DateTime.now().difference(hit.$2) < const Duration(minutes: 10)) {
      return hit.$1;
    }
    final d = Dio(BaseOptions(
      connectTimeout: const Duration(seconds: 6),
      receiveTimeout: const Duration(seconds: 6),
      responseType: ResponseType.plain,
      headers: const {'accept': 'application/dns-json'},
    ));
    final r = await d.get<String>(
      'https://1.1.1.1/dns-query',
      queryParameters: {'name': host, 'type': 'A'},
    );
    final j = jsonDecode(r.data ?? '{}');
    final out = <InternetAddress>[];
    if (j is Map && j['Answer'] is List) {
      for (final a in j['Answer'] as List) {
        if (a is Map && a['type'] == 1 && a['data'] is String) {
          final ip = InternetAddress.tryParse(a['data'] as String);
          if (ip != null) out.add(ip);
        }
      }
    }
    _dohCache[host] = (out, DateTime.now());
    return out;
  }

  final Dio _dio;
  List<ComicGenre>? _genres;

  @override
  ComicSourceId get source => ComicSourceId.mangadex;

  @override
  Map<String, String> get imageHeaders => const {'User-Agent': _kUserAgent};

  // ------------------------------------------------------------------ HTTP

  Future<Map<String, dynamic>> _get(
    String path, [
    List<MapEntry<String, String>> query = const [],
  ]) async {
    final qs = query
        .map((e) => '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}')
        .join('&');
    final url = '$baseUrl$path${qs.isEmpty ? '' : '?$qs'}';
    Object? last;
    var unreachable = false;
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        final res = await _dio.get<dynamic>(url);
        final code = res.statusCode ?? 0;
        final data = res.data;
        if (code == 200 && data is Map) return Map<String, dynamic>.from(data);
        last = 'HTTP $code';
        // Selain 429 (rate limit) dan 5xx, mengulang tidak ada gunanya.
        if (code != 429 && code < 500) break;
      } on DioException catch (e) {
        last = e.message ?? e.type.name;
        final net = e.type == DioExceptionType.connectionTimeout ||
            e.type == DioExceptionType.connectionError;
        if (net) {
          unreachable = true;
          _useDoh = true; // percobaan berikutnya lewat DNS-over-HTTPS
        }
      }
      await Future<void>.delayed(Duration(milliseconds: 700 * (attempt + 1)));
    }
    if (unreachable) {
      throw Exception('Tidak bisa terhubung ke MangaDex. Kemungkinan diblokir ISP: '
          'aktifkan DNS Pribadi (Pengaturan Android > Jaringan > DNS pribadi: '
          'one.one.one.one) atau pakai VPN, lalu coba lagi.');
    }
    throw Exception('MangaDex gagal dimuat ($last)');
  }

  List<MapEntry<String, String>> _listParams(int page) {
    const limit = 24;
    return [
      MapEntry('limit', '$limit'),
      MapEntry('offset', '${(page - 1) * limit}'),
      MapEntry('includes[]', 'cover_art'),
      MapEntry('includes[]', 'author'),
      for (final r in _kRatings) MapEntry('contentRating[]', r),
      // Hanya judul yang punya chapter dalam bahasa pilihan pengguna.
      for (final l in MangaDexPrefs.selected) MapEntry('availableTranslatedLanguage[]', l),
    ];
  }

  List<Comic> _parseList(Map<String, dynamic> json) {
    final data = json['data'];
    if (data is! List) return const [];
    return [
      for (final m in data)
        if (m is Map) parseManga(Map<String, dynamic>.from(m)),
    ];
  }

  // ---------------------------------------------------------------- daftar

  @override
  Future<List<Comic>> browse({int page = 1, ComicFilter filter = const ComicFilter()}) async {
    final q = _listParams(page);
    if (filter.category == ComicCategory.manga) {
      q.add(MapEntry('originalLanguage[]', 'ja'));
    } else if (filter.category == ComicCategory.manhwa) {
      q.add(MapEntry('originalLanguage[]', 'ko'));
    } else if (filter.category == ComicCategory.manhua) {
      q.add(MapEntry('originalLanguage[]', 'zh'));
      q.add(MapEntry('originalLanguage[]', 'zh-hk'));
    }
    if (filter.status == ComicStatusFilter.ongoing) q.add(MapEntry('status[]', 'ongoing'));
    if (filter.status == ComicStatusFilter.completed) q.add(MapEntry('status[]', 'completed'));
    final g = filter.genre;
    if (g != null) q.add(MapEntry('includedTags[]', g.slug));
    switch (filter.order) {
      case ComicOrder.latest:
        q.add(MapEntry('order[latestUploadedChapter]', 'desc'));
      case ComicOrder.popular:
        q.add(MapEntry('order[followedCount]', 'desc'));
      case ComicOrder.az:
        q.add(MapEntry('order[title]', 'asc'));
      case ComicOrder.added:
        q.add(MapEntry('order[createdAt]', 'desc'));
    }
    return _parseList(await _get('/manga', q));
  }

  @override
  Future<List<Comic>> search(String query, {int page = 1}) async {
    final q = _listParams(page)
      ..add(MapEntry('title', query.trim()))
      ..add(MapEntry('order[relevance]', 'desc'));
    return _parseList(await _get('/manga', q));
  }

  /// Genre = tag MangaDex (slug berisi id tag, dipakai sebagai `includedTags[]`).
  @override
  Future<List<ComicGenre>> getGenres() async {
    final cached = _genres;
    if (cached != null) return cached;
    try {
      final json = await _get('/manga/tag');
      final out = <ComicGenre>[];
      final data = json['data'];
      if (data is List) {
        for (final t in data) {
          if (t is! Map) continue;
          final a = t['attributes'];
          if (a is! Map) continue;
          final group = a['group'];
          if (group != 'genre' && group != 'theme') continue;
          final name = a['name'];
          Object? label;
          if (name is Map) {
            label = name['en'] ?? (name.values.isEmpty ? null : name.values.first);
          }
          if (label is String && label.isNotEmpty) out.add(ComicGenre('${t['id']}', label));
        }
      }
      out.sort((a, b) => a.label.compareTo(b.label));
      _genres = out;
      return out;
    } catch (_) {
      return const [];
    }
  }

  // ---------------------------------------------------------------- detail

  @override
  Future<Comic> getDetail(Comic comic) async {
    final json = await _get('/manga/${comic.slug}', [
      MapEntry('includes[]', 'cover_art'),
      MapEntry('includes[]', 'author'),
      MapEntry('includes[]', 'artist'),
    ]);
    final data = json['data'];
    final base = data is Map ? parseManga(Map<String, dynamic>.from(data)) : comic;
    final chapters = await _chapters(comic.slug);

    double? rating;
    try {
      final st = await _get('/statistics/manga/${comic.slug}');
      final stats = st['statistics'];
      final entry = stats is Map ? stats[comic.slug] : null;
      final avg = entry is Map && entry['rating'] is Map ? (entry['rating'] as Map)['average'] : null;
      if (avg is num) rating = double.parse(avg.toStringAsFixed(1));
    } catch (_) {
      // skor opsional
    }

    return comic.copyWith(
      title: base.title,
      cover: base.cover,
      status: base.status,
      type: base.type,
      author: base.author,
      synopsis: base.synopsis,
      genres: base.genres,
      rating: rating,
      chapters: chapters,
    );
  }

  Future<List<ComicChapter>> _chapters(String mangaId) async {
    final langs = MangaDexPrefs.selected;
    final raw = <Map<String, dynamic>>[];
    var offset = 0;
    while (offset < 5000) {
      final json = await _get('/manga/$mangaId/feed', [
        MapEntry('limit', '500'),
        MapEntry('offset', '$offset'),
        for (final l in langs) MapEntry('translatedLanguage[]', l),
        for (final r in _kRatings) MapEntry('contentRating[]', r),
        // Chapter hosting eksternal (MangaPlus dsb.) tidak punya halaman di MangaDex.
        MapEntry('includeExternalUrl', '0'),
        MapEntry('order[chapter]', 'desc'),
      ]);
      final data = json['data'];
      if (data is! List || data.isEmpty) break;
      for (final c in data) {
        if (c is Map) raw.add(Map<String, dynamic>.from(c));
      }
      final total = (json['total'] as num?)?.toInt() ?? 0;
      offset += data.length;
      if (offset >= total) break;
    }
    return buildChapters(raw, langs);
  }

  // -------------------------------------------------------------- halaman

  @override
  Future<List<String>> getChapterPages(ComicChapter chapter) async {
    final id = chapter.url.split('/').where((s) => s.isNotEmpty).last;
    final json = await _get('/at-home/server/$id');
    final host = json['baseUrl'];
    final ch = json['chapter'];
    if (host is! String || ch is! Map) {
      throw Exception('Server gambar MangaDex tidak mengembalikan data.');
    }
    final hash = ch['hash'];
    var files = ch['data'];
    if (files is! List || files.isEmpty) files = ch['dataSaver'];
    final mode = (ch['data'] is List && (ch['data'] as List).isNotEmpty) ? 'data' : 'data-saver';
    if (files is! List || files.isEmpty) {
      throw Exception('Chapter ini tidak punya halaman di MangaDex (mungkin hosting eksternal).');
    }
    return [for (final f in files) '$host/$mode/$hash/$f'];
  }

  // ------------------------------------------------------------- parsing

  /// Ubah satu objek `manga` dari API menjadi [Comic].
  static Comic parseManga(Map<String, dynamic> m) {
    final id = '${m['id']}';
    final a = m['attributes'] is Map ? Map<String, dynamic>.from(m['attributes'] as Map) : <String, dynamic>{};

    String? cover;
    String? author;
    final rel = m['relationships'];
    if (rel is List) {
      for (final r in rel) {
        if (r is! Map) continue;
        final attrs = r['attributes'];
        if (attrs is! Map) continue;
        if (r['type'] == 'cover_art' && cover == null) {
          final f = attrs['fileName'];
          if (f is String && f.isNotEmpty) cover = '$_kUploads/covers/$id/$f.512.jpg';
        } else if (r['type'] == 'author' && author == null) {
          final n = attrs['name'];
          if (n is String && n.isNotEmpty) author = n;
        }
      }
    }

    final genres = <String>[];
    final tags = a['tags'];
    if (tags is List) {
      for (final t in tags) {
        if (t is! Map || t['attributes'] is! Map) continue;
        final ta = t['attributes'] as Map;
        if (ta['group'] != 'genre' && ta['group'] != 'theme') continue;
        final name = ta['name'];
        if (name is Map && name['en'] is String) genres.add(name['en'] as String);
      }
    }

    final last = (a['lastChapter'] is String ? a['lastChapter'] as String : '').trim();
    return Comic(
      id: Comic.makeId(ComicSourceId.mangadex, id),
      source: ComicSourceId.mangadex,
      title: pickTitle(a),
      slug: id,
      url: 'https://mangadex.org/title/$id',
      cover: cover,
      status: _statusLabel(a['status']),
      type: _typeLabel(a['originalLanguage']),
      author: author,
      latestChapter: last.isEmpty ? null : 'Chapter $last',
      synopsis: _pickText(a['description']),
      genres: genres,
    );
  }

  static String pickTitle(Map<String, dynamic> a) {
    String? firstOf(dynamic map) {
      if (map is! Map || map.isEmpty) return null;
      final en = map['en'];
      if (en is String && en.isNotEmpty) return en;
      for (final v in map.values) {
        if (v is String && v.isNotEmpty) return v;
      }
      return null;
    }

    final t = firstOf(a['title']);
    if (t != null) return t;
    final alts = a['altTitles'];
    if (alts is List) {
      for (final alt in alts) {
        final s = firstOf(alt);
        if (s != null) return s;
      }
    }
    return 'Tanpa judul';
  }

  static String? _pickText(dynamic map) {
    if (map is! Map || map.isEmpty) return null;
    final v = map['id'] ?? map['en'] ?? map.values.first;
    return v is String && v.trim().isNotEmpty ? v.trim() : null;
  }

  static String? _statusLabel(dynamic s) {
    switch (s) {
      case 'ongoing':
        return 'Berjalan';
      case 'completed':
        return 'Tamat';
      case 'hiatus':
        return 'Hiatus';
      case 'cancelled':
        return 'Dibatalkan';
    }
    return null;
  }

  static String _typeLabel(dynamic lang) {
    switch (lang) {
      case 'ja':
        return 'Manga';
      case 'ko':
        return 'Manhwa';
      case 'zh':
      case 'zh-hk':
        return 'Manhua';
    }
    return 'Komik';
  }

  static String? _formatDate(dynamic iso) {
    final d = DateTime.tryParse('$iso');
    if (d == null) return null;
    final l = d.toLocal();
    return '${_kMonths[l.month - 1]} ${l.day}, ${l.year}';
  }

  /// Gabungkan hasil feed: satu entri per nomor chapter (bila ada di beberapa
  /// bahasa/grup, ambil bahasa berprioritas tertinggi), terbaru dulu.
  static List<ComicChapter> buildChapters(List<Map<String, dynamic>> raw, List<String> langs) {
    int rank(Map<String, dynamic> c) {
      final a = c['attributes'];
      final l = a is Map ? a['translatedLanguage'] : null;
      final i = langs.indexOf('$l');
      return i < 0 ? 99 : i;
    }

    final best = <String, Map<String, dynamic>>{};
    for (final c in raw) {
      final a = c['attributes'];
      if (a is! Map) continue;
      final n = a['chapter'] is String ? (a['chapter'] as String).trim() : '';
      final key = n.isEmpty ? 'id:${c['id']}' : 'n:$n';
      final cur = best[key];
      if (cur == null || rank(c) < rank(cur)) best[key] = c;
    }

    double numOf(Map<String, dynamic> c) {
      final a = c['attributes'] as Map;
      final n = a['chapter'];
      return (n is String ? double.tryParse(n) : null) ?? -1;
    }

    final items = best.values.toList()
      ..sort((x, y) {
        final byNum = numOf(y).compareTo(numOf(x));
        if (byNum != 0) return byNum;
        final dx = '${(x['attributes'] as Map)['publishAt']}';
        final dy = '${(y['attributes'] as Map)['publishAt']}';
        return dy.compareTo(dx);
      });

    final multi = langs.length > 1;
    return [
      for (final c in items)
        () {
          final a = c['attributes'] as Map;
          final n = a['chapter'] is String ? (a['chapter'] as String).trim() : '';
          final t = a['title'] is String ? (a['title'] as String).trim() : '';
          var title = n.isEmpty ? (t.isEmpty ? 'Oneshot' : t) : 'Chapter $n${t.isEmpty ? '' : ' - $t'}';
          if (multi) {
            final lang = '${a['translatedLanguage']}'.toUpperCase();
            title = '$title [$lang]';
          }
          return ComicChapter(
            title: title,
            url: 'https://mangadex.org/chapter/${c['id']}',
            number: n.isEmpty ? null : n,
            date: _formatDate(a['readableAt'] ?? a['publishAt']),
          );
        }(),
    ];
  }
}
