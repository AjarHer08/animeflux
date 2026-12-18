import 'package:animeflux/data/models/comic.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parseChapterNumber membaca nomor chapter terbaru', () {
    expect(Comic.parseChapterNumber('Chapter 173'), 173);
    expect(Comic.parseChapterNumber('Chapter 15.1'), 15);
    expect(Comic.parseChapterNumber('Ch. 42'), 42);
    expect(Comic.parseChapterNumber('Vol.2 Chapter 40'), 40);
    expect(Comic.parseChapterNumber('End 7'), 7);
    expect(Comic.parseChapterNumber('Tamat'), isNull);
    expect(Comic.parseChapterNumber(''), isNull);
    expect(Comic.parseChapterNumber(null), isNull);
  });

  test('ComicChapterRange memisahkan chapter sedikit dan banyak', () {
    expect(ComicChapterRange.all.matches(1), isTrue);
    expect(ComicChapterRange.upTo20.matches(20), isTrue);
    expect(ComicChapterRange.upTo20.matches(21), isFalse);
    expect(ComicChapterRange.from21to50.matches(21), isTrue);
    expect(ComicChapterRange.from21to50.matches(50), isTrue);
    expect(ComicChapterRange.from21to50.matches(51), isFalse);
    expect(ComicChapterRange.from51to100.matches(51), isTrue);
    expect(ComicChapterRange.from51to100.matches(100), isTrue);
    expect(ComicChapterRange.over100.matches(100), isFalse);
    expect(ComicChapterRange.over100.matches(173), isTrue);
  });

  test('ComicFilter: chapters ikut isDefault, copyWith, dan perbandingan', () {
    const f = ComicFilter();
    expect(f.isDefault, isTrue);
    final g = f.copyWith(chapters: ComicChapterRange.over100);
    expect(g.isDefault, isFalse);
    expect(g == f, isFalse);
    expect(g.copyWith(chapters: ComicChapterRange.all).isDefault, isTrue);
  });

  test('Comic.latestChapterNumber dari teks chapter terbaru', () {
    const c = Comic(
      id: 'komiku::x',
      source: ComicSourceId.komiku,
      title: 'X',
      slug: 'x',
      url: 'https://komiku.org/manga/x/',
      latestChapter: 'Chapter 53',
    );
    expect(c.latestChapterNumber, 53);
  });
}
