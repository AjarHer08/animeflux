/// Scraper MeioNovels (meionovels.com), situs WordPress berbahasa Indonesia.
///
/// PENTING: struktur HTML situs belum bisa diverifikasi dari luar, jadi parser
/// berlapis dan berbasis POLA URL (`/novel/<slug>/`, `.../chapter-N/`) yang
/// jauh lebih stabil daripada nama class CSS. Hanya chapter gratis yang
/// didukung; chapter berkoin ditandai terkunci dan tidak dilewati.
library;

import 'package:html/dom.dart' as dom;

import '../../../core/utils/html_utils.dart';
import '../../../core/utils/http_client.dart';
import '../../../core/utils/logger.dart';
import '../../../core/utils/web_fetcher.dart';
import '../../models/comic.dart' show ComicGenre, ComicStatusFilter;
import '../../models/novel.dart';
import '../scraper_utils.dart';
import 'novel_scraper.dart';

final _novelHref = RegExp(r'^/novel/([^/?#]+)/?$');
final _chapterHref = RegExp(r'^/(?:novel|baca/arsip)/([^/?#]+)/(?:(mtl|htl)/)?chapter-([^/?#]+)/?$');

const _fallbackGenres = <ComicGenre>[
  ComicGenre('action', 'Action'),
  ComicGenre('adventure', 'Adventure'),
  ComicGenre('comedy', 'Comedy'),
  ComicGenre('drama', 'Drama'),
  ComicGenre('fantasy', 'Fantasy'),
  ComicGenre('harem', 'Harem'),
  ComicGenre('martial-arts', 'Martial Arts'),
  ComicGenre('romance', 'Romance'),
  ComicGenre('school-life', 'School Life'),
  ComicGenre('slice-of-life', 'Slice of Life'),
  ComicGenre('supernatural', 'Supernatural'),
];

class MeioNovelsScraper extends NovelScraper {
  final _http = HttpClient.instance;
  List<ComicGenre>? _genres;

  @override
  NovelSourceId get source => NovelSourceId.meionovels;

  // ---------------------------------------------------------------- daftar

  @override
  Future<List<Novel>> browse({int page = 1, NovelFilter filter = const NovelFilter()}) async {
    final urls = <String>[];
    if (filter.genre != null) {
      final g = filter.genre!.slug;
      urls.add(page <= 1 ? '$baseUrl/novel-genre/$g/' : '$baseUrl/novel-genre/$g/page/$page/');
    }
    final q = <String>[
      if (filter.type.param.isNotEmpty) 'type=${filter.type.param}',
      if (filter.status == ComicStatusFilter.completed) 'status=completed',
      if (filter.status == ComicStatusFilter.ongoing) 'status=ongoing',
      'sort=${filter.sort.param}',
      if (page > 1) 'page=$page',
    ];
    urls.add('$baseUrl/jelajahi?${q.join('&')}');
    if (page > 1) {
      urls.add('$baseUrl/jelajahi/page/$page/?${q.where((e) => !e.startsWith('page=')).join('&')}');
    }
    Object? lastError;
    for (final u in urls) {
      try {
        final list = parseCards(parseHtml(await _http.getHtml(u)), baseUrl);
        if (list.isNotEmpty) return _applyLocalFilter(list, filter);
      } catch (e) {
        lastError = e;
        logger.w('MeioNovels browse gagal ($u): $e');
      }
    }
    if (lastError != null && page <= 1) throw lastError;
    return const [];
  }

  List<Novel> _applyLocalFilter(List<Novel> l, NovelFilter f) {
    if (f.type == NovelType.all) return l;
    // Bila situs mengabaikan parameter, saring kasar lewat label jenis.
    final hit = l.where((n) => (n.type ?? '').toLowerCase().contains(_typeKey(f.type))).toList();
    return hit.isEmpty ? l : hit;
  }

  String _typeKey(NovelType t) {
    switch (t) {
      case NovelType.webChina:
        return 'china';
      case NovelType.lightJepang:
        return 'light';
      case NovelType.webKorea:
        return 'korea';
      case NovelType.webJepang:
        return 'jepang';
      case NovelType.original:
        return 'original';
      case NovelType.all:
        return '';
    }
  }

  @override
  Future<List<ComicGenre>> getGenres() async {
    if (_genres != null) return _genres!;
    try {
      final doc = parseHtml(await _http.getHtml('$baseUrl/jelajahi'));
      final seen = <String>{};
      final out = <ComicGenre>[];
      for (final a in doc.querySelectorAll('a[href*="/novel-genre/"]')) {
        final m = RegExp(r'/novel-genre/([^/?#]+)').firstMatch(a.attributes['href'] ?? '');
        final label = cleanText(a.text);
        if (m == null || label.isEmpty || label.length > 30) continue;
        if (seen.add(m.group(1)!)) out.add(ComicGenre(m.group(1)!, label));
      }
      if (out.isNotEmpty) return _genres = out;
    } catch (e) {
      logger.w('MeioNovels genre gagal: $e');
    }
    return _fallbackGenres;
  }

  @override
  Future<List<Novel>> search(String query, {int page = 1}) async {
    final q = Uri.encodeQueryComponent(query);
    final urls = [
      '$baseUrl/?s=$q&post_type=wp-manga${page > 1 ? '&paged=$page' : ''}',
      '$baseUrl/?s=$q${page > 1 ? '&paged=$page' : ''}',
      '$baseUrl/jelajahi?q=$q${page > 1 ? '&page=$page' : ''}',
    ];
    final words = query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    for (final u in urls) {
      try {
        final list = parseCards(parseHtml(await _http.getHtml(u)), baseUrl);
        final rel = list.where((n) {
          final t = n.title.toLowerCase();
          return words.every(t.contains);
        }).toList();
        if (rel.isNotEmpty) return rel;
      } catch (e) {
        logger.w('MeioNovels search gagal ($u): $e');
      }
    }
    return const [];
  }

  /// Kartu novel dari halaman daftar: tiap anchor `/novel/<slug>/`, naik ke
  /// leluhur terbesar yang hanya memuat SATU slug untuk mengambil cover dll.
  static List<Novel> parseCards(dom.Document doc, String base) {
    final byslug = <String, Novel>{};
    for (final a in doc.querySelectorAll('a[href]')) {
      final path = _pathOf(a.attributes['href'], base);
      final m = path == null ? null : _novelHref.firstMatch(path);
      if (m == null) continue;
      final slug = m.group(1)!;
      if (slug == 'page') continue;

      dom.Element card = a;
      for (var i = 0; i < 5; i++) {
        final p = card.parent;
        if (p == null || p.localName == 'body') break;
        if (_slugsIn(p, base).length > 1) break;
        card = p;
      }
      final img = card.querySelector('img');
      var cover = imageFromElement(img);
      if (cover != null) cover = absoluteUrl(base, cover);
      if (cover != null && cover.isEmpty) cover = null;

      var title = cleanText(a.attributes['title']);
      if (title.isEmpty) title = cleanText(card.querySelector('h1,h2,h3,h4,h5')?.text);
      if (title.isEmpty) title = cleanText(a.text);
      if (title.isEmpty) title = cleanText(img?.attributes['alt']);

      final prev = byslug[slug];
      if (prev != null && prev.title.length >= title.length && prev.cover != null) continue;
      if (title.isEmpty) continue;

      String? latest;
      for (final c in card.querySelectorAll('a[href]')) {
        final cp = _pathOf(c.attributes['href'], base);
        if (cp != null && _chapterHref.hasMatch(cp)) {
          latest = cleanText(c.text);
          break;
        }
      }
      byslug[slug] = Novel(
        id: Novel.makeId(NovelSourceId.meionovels, slug),
        source: NovelSourceId.meionovels,
        title: title,
        slug: slug,
        url: '$base/novel/$slug/',
        cover: cover ?? prev?.cover,
        type: _typeFromText(card.text),
        latestChapter: (latest == null || latest.isEmpty) ? null : latest,
      );
    }
    return byslug.values.toList();
  }

  static Set<String> _slugsIn(dom.Element e, String base) {
    final s = <String>{};
    for (final a in e.querySelectorAll('a[href]')) {
      final p = _pathOf(a.attributes['href'], base);
      final m = p == null ? null : _novelHref.firstMatch(p);
      if (m != null) s.add(m.group(1)!);
    }
    return s;
  }

  static String? _typeFromText(String text) {
    final t = text.toLowerCase();
    if (t.contains('light novel')) return 'Light Novel';
    if (t.contains('web novel china') || t.contains('china')) return 'Web Novel China';
    if (t.contains('korea')) return 'Web Novel Korea';
    if (t.contains('jepang')) return 'Web Novel Jepang';
    return null;
  }

  /// Path (tanpa host) bila URL internal situs, selain itu null.
  static String? _pathOf(String? href, String base) {
    if (href == null || href.isEmpty || href.startsWith('#')) return null;
    final abs = absoluteUrl(base, href);
    final u = Uri.tryParse(abs);
    final b = Uri.tryParse(base);
    if (u == null || b == null) return null;
    if (u.host.replaceFirst('www.', '') != b.host.replaceFirst('www.', '')) return null;
    return u.path;
  }

  // ---------------------------------------------------------------- detail

  @override
  Future<Novel> getDetail(Novel novel) async {
    final html = await _http.getHtml(novel.url);
    var doc = parseHtml(html);
    var chapters = parseChapters(doc, baseUrl, novel.slug);
    // Daftar chapter dimuat lewat JavaScript ("Memuat daftar chapter…"): di HTML
    // statis hanya ada 1-2 tautan. Bila sedikit, coba AJAX lalu render WebView.
    if (chapters.length < 3) {
      final more = await _ajaxChapters(novel, doc);
      if (more.length > chapters.length) chapters = more;
    }
    if (chapters.length < 3) {
      try {
        final renderedHtml = await WebFetcher.fetch(
          novel.url,
          settle: const Duration(seconds: 8),
        );
        final rendered = parseHtml(renderedHtml);
        var rc = parseChapters(rendered, baseUrl, novel.slug);
        if (rc.length < 3) {
          final scanned = scanChapterUrls(renderedHtml, baseUrl, novel.slug);
          if (scanned.length > rc.length) rc = scanned;
        }
        if (rc.length > chapters.length) {
          chapters = rc;
          doc = rendered;
        }
      } catch (e) {
        logger.w('MeioNovels render gagal: $e');
      }
    }

    if (chapters.length < 3) {
      final scanned = scanChapterUrls(html, baseUrl, novel.slug);
      if (scanned.length > chapters.length) chapters = scanned;
    }

    final title = cleanText(doc.querySelector('h1')?.text);
    final cover = _firstNonEmpty([
      doc.querySelector('meta[property="og:image"]')?.attributes['content'],
      () {
        final img = doc.querySelector('.summary_image img, .post-thumbnail img, article img, img');
        final c = imageFromElement(img);
        return c == null ? null : absoluteUrl(baseUrl, c);
      }(),
    ]);
    var synopsis = cleanText(doc
        .querySelector('.summary__content, .description-summary, .synopsis, [itemprop="description"]')
        ?.text);
    if (synopsis.isEmpty) {
      synopsis = cleanText(doc.querySelector('meta[property="og:description"]')?.attributes['content']);
    }
    final genres = <String>{
      for (final a in doc.querySelectorAll('a[href*="/novel-genre/"]'))
        if (cleanText(a.text).isNotEmpty) cleanText(a.text),
    }.toList();

    final body = doc.body?.text ?? '';
    String? status = novel.status;
    final sm = RegExp(r'\b(Tamat|Completed|Ongoing|Berjalan|Hiatus)\b', caseSensitive: false).firstMatch(body);
    if (sm != null) status = sm.group(1);
    final am = RegExp(r'(?:Author|Penulis)\s*[:：]?\s*([^\n\r|•]{2,40})', caseSensitive: false).firstMatch(body);

    return novel.copyWith(
      title: title.isNotEmpty && title.length < 200 ? title : null,
      cover: cover,
      status: status,
      author: am == null ? null : cleanText(am.group(1)),
      synopsis: synopsis.isEmpty ? null : synopsis,
      genres: genres,
      chapters: chapters,
      latestChapter: chapters.isNotEmpty ? chapters.first.title : null,
    );
  }

  static String? _firstNonEmpty(List<String?> l) {
    for (final s in l) {
      if (s != null && s.trim().isNotEmpty) return s.trim();
    }
    return null;
  }

  /// Daftar chapter dari anchor berpola `.../chapter-N/`, urut terbaru dulu.
  static List<NovelChapter> parseChapters(dom.Document doc, String base, String slug) {
    final out = <String, NovelChapter>{};
    for (final a in doc.querySelectorAll('a[href]')) {
      final path = _pathOf(a.attributes['href'], base);
      final m = path == null ? null : _chapterHref.firstMatch(path);
      if (m == null || m.group(1) != slug) continue;
      final kind = m.group(2);
      final num = m.group(3)!;
      var title = cleanText(a.text);
      if (title.isEmpty) title = 'Chapter $num';
      if (title.length > 120) title = 'Chapter $num';
      if (kind != null) title = '$title (${kind.toUpperCase()})';

      final ctx = '${a.className} ${a.parent?.className ?? ''} ${a.parent?.text ?? ''}'.toLowerCase();
      final locked = ctx.contains('lock') || ctx.contains('koin') || ctx.contains('coin') ||
          a.querySelector('[class*="lock"], [class*="coin"]') != null;

      final dm = RegExp(r'(\d{1,2}\s+\w+\s+\d{4}|\w+\s+\d{1,2},\s*\d{4}|\d{4}-\d{2}-\d{2})')
          .firstMatch(a.parent?.text ?? '');
      out['${kind ?? ''}|$num'] = NovelChapter(
        title: title,
        url: absoluteUrl(base, path),
        number: num,
        date: dm?.group(1),
        locked: locked,
      );
    }
    final list = out.values.toList();
    list.sort((a, b) {
      final na = double.tryParse(a.number ?? '') ?? -1;
      final nb = double.tryParse(b.number ?? '') ?? -1;
      return nb.compareTo(na);
    });
    return list;
  }

  /// Cadangan: cari URL chapter di teks mentah HTML (skrip/JSON/atribut data),
  /// untuk daftar yang dipasang oleh JavaScript bukan lewat tautan <a>.
  static List<NovelChapter> scanChapterUrls(String raw, String base, String slug) {
    final text = raw.replaceAll(r'\/', '/');
    final re = RegExp(
      '/(?:novel|baca/arsip)/${RegExp.escape(slug)}/(?:(mtl|htl)/)?chapter-([0-9]+(?:[.-][0-9]+)?)',
    );
    final out = <String, NovelChapter>{};
    for (final m in re.allMatches(text)) {
      final kind = m.group(1);
      final num = m.group(2)!;
      final path = m.group(0)!;
      out['${kind ?? ''}|$num'] = NovelChapter(
        title: kind == null ? 'Chapter $num' : 'Chapter $num (${kind.toUpperCase()})',
        url: absoluteUrl(base, path),
        number: num,
      );
    }
    final list = out.values.toList();
    list.sort((a, b) {
      final na = double.tryParse(a.number ?? '') ?? -1;
      final nb = double.tryParse(b.number ?? '') ?? -1;
      return nb.compareTo(na);
    });
    return list;
  }

  /// Tema Madara memuat daftar chapter lewat POST `<novel>/ajax/chapters/`.
  Future<List<NovelChapter>> _ajaxChapters(Novel novel, dom.Document doc) async {
    try {
      final res = await _http.postForm('${novel.url}ajax/chapters/', const {});
      return parseChapters(parseHtml(res), baseUrl, novel.slug);
    } catch (e) {
      logger.w('MeioNovels ajax chapters gagal: $e');
      return const [];
    }
  }

  // --------------------------------------------------------------- chapter

  @override
  Future<NovelContent> getChapter(NovelChapter chapter) async {
    var doc = parseHtml(await _http.getHtml(chapter.url));
    var content = parseChapterDoc(doc, chapter.title);
    if (content.paragraphs.isEmpty) {
      try {
        doc = parseHtml(await WebFetcher.fetch(chapter.url, settle: const Duration(seconds: 6)));
        content = parseChapterDoc(doc, chapter.title);
      } catch (e) {
        logger.w('MeioNovels chapter render gagal: $e');
      }
    }
    if (content.paragraphs.isEmpty) {
      if (_looksLocked(doc)) throw const NovelLockedException();
      throw Exception('Teks chapter tidak ditemukan (struktur situs mungkin berubah).');
    }
    return content;
  }

  static bool _looksLocked(dom.Document doc) {
    final t = (doc.body?.text ?? '').toLowerCase();
    return t.contains('chapter terkunci') ||
        t.contains('buka kunci') ||
        t.contains('unlock') && t.contains('koin');
  }

  static const _containerSelectors = [
    '#chapter-content',
    '.chapter-content',
    '.reading-content',
    '.text-left',
    '#chr-content',
    '.entry-content',
    '.post-content',
    'article',
  ];

  static const _junkSelectors = [
    'script',
    'style',
    'noscript',
    'iframe',
    'form',
    'nav',
    'ins',
    '.adsbygoogle',
    '[class~="ads"]',
    '[class~="ad"]',
    '[class*="advert"]',
    '[id*="advert"]',
    '[class*="nav-"]',
    '.code-block',
    '.chapter-nav',
    '.comments',
    '#comments',
  ];

  static NovelContent parseChapterDoc(dom.Document doc, String fallbackTitle) {
    dom.Element? box;
    for (final s in _containerSelectors) {
      final e = doc.querySelector(s);
      if (e != null && e.querySelectorAll('p').length >= 2) {
        box = e;
        break;
      }
    }
    if (box == null) {
      var best = 0;
      for (final e in doc.querySelectorAll('div,article,section')) {
        final n = e.children.where((c) => c.localName == 'p').length;
        if (n > best) {
          best = n;
          box = e;
        }
      }
      if (best < 2) box = null;
    }
    box ??= _containerSelectors.map(doc.querySelector).whereType<dom.Element>().firstOrNull;
    if (box == null) return NovelContent(title: fallbackTitle, paragraphs: const []);

    for (final s in _junkSelectors) {
      for (final e in box.querySelectorAll(s)) {
        e.remove();
      }
    }
    var paras = <String>[
      for (final p in box.querySelectorAll('p'))
        if (cleanText(p.text).isNotEmpty) cleanText(p.text),
    ];
    if (paras.length < 2) {
      final raw = box.innerHtml.replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n');
      final text = parseHtml(raw).body?.text ?? '';
      final split = text.split(RegExp(r'\n+')).map(cleanText).where((s) => s.isNotEmpty).toList();
      if (split.length > paras.length) paras = split;
    }
    final heading = cleanText(doc.querySelector('h1, h2.chapter-title, .chapter-title')?.text);
    return NovelContent(
      title: heading.isNotEmpty && heading.length < 160 ? heading : fallbackTitle,
      paragraphs: paras,
    );
  }
}
