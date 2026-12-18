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

  test('ComicChapterRange = minimal jumlah chapter', () {
    expect(ComicChapterRange.all.matches(1), isTrue);
    expect(ComicChapterRange.min20.matches(19), isFalse);
    expect(ComicChapterRange.min20.matches(20), isTrue);
    expect(ComicChapterRange.min50.matches(49), isFalse);
    expect(ComicChapterRange.min50.matches(50), isTrue);
    expect(ComicChapterRange.min50.matches(173), isTrue);
    expect(ComicChapterRange.min100.matches(99), isFalse);
    expect(ComicChapterRange.min100.matches(100), isTrue);
    expect(ComicChapterRange.min100.label, '100+');
  });

  test('ComicFilter: chapters ikut isDefault, copyWith, dan perbandingan', () {
    const f = ComicFilter();
    expect(f.isDefault, isTrue);
    final g = f.copyWith(chapters: ComicChapterRange.min100);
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
