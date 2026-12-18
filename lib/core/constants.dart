/// Konstanta global aplikasi AnimeFlux
library;

import 'theme/app_theme.dart' show sharedPreferencesInstance;

/// Versi aplikasi
const String kAppVersion = '1.1.14';
const String kAppName = 'AnimeFlux';

/// Dukungan pengguna / donasi (Saweria).
const String kSaweriaUrl = 'https://saweria.co/Rezium';
const String kSaweriaHandle = 'Saweria.co/Rezium';

/// Daftar sumber anime yang didukung.
/// User bisa memilih sumber per anime di detail page (parallel mode).
enum SourceId { otakudesu, hidoristream, lendrive }

extension SourceIdX on SourceId {
  String get label {
    switch (this) {
      case SourceId.otakudesu:
        return 'Otakudesu';
      case SourceId.hidoristream:
        return 'Hidoristream';
      case SourceId.lendrive:
        return 'Lendrive';
    }
  }

  /// Domain bawaan (dipakai bila pengguna belum mengubahnya di Pengaturan).
  String get defaultBaseUrl {
    switch (this) {
      case SourceId.otakudesu:
        return 'https://otakudesu.show';
      case SourceId.hidoristream:
        return 'https://v10.hidoristream.online';
      case SourceId.lendrive:
        return 'https://lendrive.web.id';
    }
  }

  String get _prefKey => 'anime_base_$name';

  /// Domain situs anime sering pindah. Pengguna bisa menggantinya dari
  /// Pengaturan -> Domain sumber anime tanpa menunggu pembaruan aplikasi.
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

  String get id => name;
}

/// Resolusi video yang didukung player.
enum VideoQuality {
  q360('360p', 360),
  q480('480p', 480),
  q720('720p', 720),
  q1080('1080p', 1080),
  q1080hevc('1080p HEVC', 1080);

  final String label;
  final int height;
  const VideoQuality(this.label, this.height);

  static VideoQuality? fromLabel(String label) {
    for (final q in values) {
      if (label.toLowerCase().contains(q.label.toLowerCase()) ||
          label.contains('${q.height}')) {
        return q;
      }
    }
    return null;
  }
}

/// Storage keys
class StorageKeys {
  static const favorites = 'favorites_v1';
  static const history = 'history_v1';
  static const settings = 'settings_v1';
  static const resumePositions = 'resume_v1';
}

/// User-Agent spoofing agar tidak di-block Cloudflare / WAF.
/// Pakai UA Chrome desktop modern — server biasanya whitelist browser populer.
const List<String> kDesktopUserAgents = [
  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/127.0.0.0 Safari/537.36',
  'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/127.0.0.0 Safari/537.36',
  'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/127.0.0.0 Safari/537.36',
];

/// Headers umum untuk request HTTP ke sumber scraping.
const Map<String, String> kDefaultHeaders = {
  'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,*/*;q=0.8',
  'Accept-Language': 'id,en-US;q=0.9,en;q=0.8',
  'Upgrade-Insecure-Requests': '1',
  'Sec-Fetch-Dest': 'document',
  'Sec-Fetch-Mode': 'navigate',
  'Sec-Fetch-Site': 'none',
  'Sec-Fetch-User': '?1',
};

/// Akun admin lokal: masuk dengan nama [kAdminName] dan kode [kAdminCode]
/// di layar Akun & Login. GANTI kode ini sebelum dibagikan ke orang lain.
const String kAdminName = 'admin';
const String kAdminCode = 'animeflux-admin';
