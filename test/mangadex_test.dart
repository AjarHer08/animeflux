import 'package:animeflux/data/scrapers/comic/mangadex_scraper.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parseManga: judul, cover, penulis, genre', () {
    final c = MangaDexScraper.parseManga({
      'id': 'abc-123',
      'attributes': {
        'title': {'ja-ro': 'Romaji', 'en': 'English Title'},
        'lastChapter': '12',
        'tags': [
          {
            'attributes': {
              'group': 'genre',
              'name': {'en': 'Action'}
            }
          },
          {
            'attributes': {
              'group': 'format',
              'name': {'en': 'Long Strip'}
            }
          },
        ],
      },
      'relationships': [
        {
          'type': 'cover_art',
          'attributes': {'fileName': 'x.jpg'}
        },
        {
          'type': 'author',
          'attributes': {'name': 'Pak Penulis'}
        },
      ],
    });
    expect(c.title, 'English Title');
    expect(c.slug, 'abc-123');
    expect(c.cover, contains('/covers/abc-123/x.jpg'));
    expect(c.author, 'Pak Penulis');
    expect(c.genres, ['Action']);
    expect(c.latestChapter, 'Chapter 12');
  });

  test('buildChapters: satu per nomor, prioritas bahasa, terbaru dulu', () {
    Map<String, dynamic> ch(String id, String n, String lang) => {
          'id': id,
          'attributes': {
            'chapter': n,
            'translatedLanguage': lang,
            'publishAt': '2026-12-18T10:00:00+00:00',
          },
        };
    final list = MangaDexScraper.buildChapters(
      [ch('a', '1', 'en'), ch('b', '1', 'id'), ch('c', '2', 'en')],
      ['id', 'en'],
    );
    expect(list.length, 2);
    expect(list.first.number, '2');
    expect(list.last.url, endsWith('/chapter/b'));
  });
}
