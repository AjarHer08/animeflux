import 'package:animeflux/core/theme/app_theme.dart' show initSharedPreferences;
import 'package:animeflux/data/models/comic.dart';
import 'package:animeflux/data/repositories/comic_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final comic = Comic(
    id: Comic.makeId(ComicSourceId.komikstation, 'mob-kousei'),
    source: ComicSourceId.komikstation,
    title: 'Mob Kousei',
    slug: 'mob-kousei',
    url: 'https://komikstation.org/manga/mob-kousei/',
    cover: 'https://img.example/cover.jpg',
  );
  const ch28 = ComicChapter(title: 'Chapter 28', url: 'https://komikstation.org/ch-28/');
  const ch29 = ComicChapter(title: 'Chapter 29', url: 'https://komikstation.org/ch-29/');

  test('ComicHistoryEntry bisa disimpan & dibaca lagi (JSON)', () {
    final e = ComicHistoryEntry(
      comic: comic,
      chapterUrl: ch29.url,
      chapterTitle: ch29.title,
      at: DateTime.utc(2026, 12, 18, 12, 30),
    );
    final back = ComicHistoryEntry.fromJson(e.toJson());
    expect(back.comic.id, comic.id);
    expect(back.comic.title, 'Mob Kousei');
    expect(back.comic.cover, 'https://img.example/cover.jpg');
    expect(back.chapterTitle, 'Chapter 29');
    expect(back.at, DateTime.utc(2026, 12, 18, 12, 30));
  });

  test('markRead mencatat riwayat (satu entri per komik) & bisa dihapus', () async {
    SharedPreferences.setMockInitialValues({});
    initSharedPreferences(await SharedPreferences.getInstance());
    final lib = ComicLibrary.instance;

    await lib.markRead(comic.id, ch28, comic: comic);
    await lib.markRead(comic.id, ch29, comic: comic);
    expect(lib.history.length, 1);
    expect(lib.history.first.chapterTitle, 'Chapter 29');

    // markRead tanpa objek komik tidak mengubah riwayat.
    await lib.markRead('lain::x', ch28);
    expect(lib.history.length, 1);

    // Tersimpan di SharedPreferences.
    final raw = (await SharedPreferences.getInstance()).getStringList('comic_history_v1');
    expect(raw, isNotNull);
    expect(raw!.length, 1);

    await lib.removeHistory(comic.id);
    expect(lib.history, isEmpty);

    await lib.markRead(comic.id, ch28, comic: comic);
    await lib.clearHistory();
    expect(lib.history, isEmpty);
    // Tanda sudah dibaca tetap ada.
    expect(lib.isRead(comic.id, ch28.url), isTrue);
  });

  test('bookmark komik tersimpan & tampil di daftar', () async {
    SharedPreferences.setMockInitialValues({});
    initSharedPreferences(await SharedPreferences.getInstance());
    final lib = ComicLibrary.instance;
    if (lib.isBookmarked(comic.id)) await lib.toggleBookmark(comic);

    await lib.toggleBookmark(comic);
    expect(lib.isBookmarked(comic.id), isTrue);
    expect(lib.bookmarks.first.title, 'Mob Kousei');
    await lib.toggleBookmark(comic);
    expect(lib.isBookmarked(comic.id), isFalse);
  });
}
