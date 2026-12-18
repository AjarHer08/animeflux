/// Provider untuk favorites & history.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart' show sharedPreferencesInstance;
import '../../data/models/anime.dart';
import '../../data/models/watch_history.dart';
import '../../data/repositories/favorites_repository.dart';
import '../../data/repositories/history_repository.dart';
import 'shared_prefs_provider.dart';

// === Favorites ===
final favoritesRepositoryProvider = FutureProvider<FavoritesRepository>(
  (ref) async {
    final prefs = await ref.watch(sharedPreferencesProvider.future);
    return FavoritesRepository(prefs);
  },
);

final favoritesListProvider =
    FutureProvider<List<Anime>>((ref) async {
  final repo = await ref.watch(favoritesRepositoryProvider.future);
  return repo.getAll();
});

class FavoriteStatusNotifier extends StateNotifier<bool> {
  FavoriteStatusNotifier(this.repo, this.animeId, this.onChanged)
      : super(repo.isFavorite(animeId));
  final FavoritesRepository repo;
  final String animeId;

  /// Dipanggil setelah favorit berubah, supaya tab Favorit memuat ulang daftarnya.
  final void Function() onChanged;

  Future<void> toggle(Anime anime) async {
    await repo.toggle(anime);
    state = repo.isFavorite(animeId);
    onChanged();
  }
}

final favoriteStatusProvider = StateNotifierProvider.autoDispose
    .family<FavoriteStatusNotifier, bool, String>((ref, animeId) {
  // Langsung dari SharedPreferences yang sudah dimuat saat aplikasi start, jadi
  // status bookmark benar sejak frame pertama (tanpa repo "kosong" sementara).
  final repo = FavoritesRepository(sharedPreferencesInstance);
  return FavoriteStatusNotifier(repo, animeId, () {
    try {
      ref.invalidate(favoritesListProvider);
    } catch (_) {
      // Layar detail sudah ditutup sebelum penyimpanan selesai; daftar akan
      // dimuat ulang saat tab Favorit dibuka lagi.
    }
  });
});

// === History ===
final historyRepositoryProvider = FutureProvider<HistoryRepository>(
  (ref) async {
    final prefs = await ref.watch(sharedPreferencesProvider.future);
    return HistoryRepository(prefs);
  },
);

final historyListProvider = FutureProvider<List<WatchHistoryEntry>>((ref) async {
  final repo = await ref.watch(historyRepositoryProvider.future);
  return repo.getAll();
});
