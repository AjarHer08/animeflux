import 'package:animeflux/data/models/comic.dart' show ComicStatusFilter;
import 'package:animeflux/data/models/novel.dart';
import 'package:animeflux/data/scrapers/novel/meionovels_scraper.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' show parse;

const _base = 'https://meionovels.com';

void main() {
  test('parseCards: kartu novel dari pola URL', () {
    final doc = parse('''
<div class="grid">
  <div class="item"><a href="/novel/judul-satu/"><img src="/c1.jpg" alt="Judul Satu"></a>
    <h3><a href="/novel/judul-satu/">Judul Satu</a></h3>
    <a href="/novel/judul-satu/chapter-10/">Chapter 10</a></div>
  <div class="item"><a href="https://meionovels.com/novel/judul-dua/"><img data-src="/c2.jpg"></a>
    <h3><a href="https://meionovels.com/novel/judul-dua/">Judul Dua</a></h3></div>
</div>''');
    final l = MeioNovelsScraper.parseCards(doc, _base);
    expect(l.map((e) => e.slug), containsAll(['judul-satu', 'judul-dua']));
    final a = l.firstWhere((e) => e.slug == 'judul-satu');
    expect(a.title, 'Judul Satu');
    expect(a.cover, '$_base/c1.jpg');
    expect(a.latestChapter, 'Chapter 10');
  });

  test('parseChapters: urut terbaru dulu + tag MTL', () {
    final doc = parse('''
<ul>
  <li><a href="/novel/x/chapter-1/">Chapter 1</a></li>
  <li><a href="/novel/x/chapter-3/">Chapter 3</a></li>
  <li><a href="/novel/x/mtl/chapter-2/">Chapter 2</a></li>
  <li><a href="/novel/lain/chapter-9/">Lain</a></li>
</ul>''');
    final c = MeioNovelsScraper.parseChapters(doc, _base, 'x');
    expect(c.map((e) => e.number), ['3', '2', '1']);
    expect(c[1].title, contains('MTL'));
  });

  test('parseChapters: pola /baca/arsip/ dan scanChapterUrls', () {
    final doc = parse('<a href="/baca/arsip/x/chapter-1">Chapter 1</a><a href="/novel/x/chapter-0/">Mulai</a>');
    final c = MeioNovelsScraper.parseChapters(doc, _base, 'x');
    expect(c.map((e) => e.number), ['1', '0']);
    final s = MeioNovelsScraper.scanChapterUrls(
        '{"u":"\\/baca\\/arsip\\/x\\/chapter-2"} /baca/arsip/x/chapter-3', _base, 'x');
    expect(s.map((e) => e.number), ['3', '2']);
  });

  test('parseChapterDoc: ambil paragraf, buang iklan', () {
    final doc = parse('''
<h1>Chapter 5</h1>
<div class="reading-content"><p>Satu.</p><p>Dua.</p><ins>iklan</ins><p>Tiga.</p></div>''');
    final c = MeioNovelsScraper.parseChapterDoc(doc, 'x');
    expect(c.paragraphs, ['Satu.', 'Dua.', 'Tiga.']);
    expect(c.title, 'Chapter 5');
  });

  test('NovelFilter', () {
    const f = NovelFilter();
    expect(f.hasSheetFilters, isFalse);
    expect(f.copyWith(status: ComicStatusFilter.completed).hasSheetFilters, isTrue);
    expect(NovelType.webChina.param, 'web_novel_china');
  });
}
