/// Pengaturan terjemahan: mesin (online / di perangkat), bahasa tujuan & asal.
library;

import 'package:flutter/foundation.dart';

import '../theme/app_theme.dart' show sharedPreferencesInstance;

enum TranslationEngine { online, onDevice }

extension TranslationEngineX on TranslationEngine {
  String get label =>
      this == TranslationEngine.online ? 'Online (Google Translate)' : 'Di perangkat (ML Kit, offline)';
}

/// Bahasa tujuan yang tersedia (kode BCP-47 yang juga dikenal ML Kit).
const Map<String, String> kTargetLanguages = {
  'id': 'Indonesia',
  'en': 'Inggris',
  'ja': 'Jepang',
  'ko': 'Korea',
  'zh': 'Mandarin',
  'es': 'Spanyol',
  'fr': 'Prancis',
  'de': 'Jerman',
  'pt': 'Portugis',
  'ru': 'Rusia',
  'ar': 'Arab',
  'hi': 'Hindi',
  'th': 'Thai',
  'vi': 'Vietnam',
};

/// Bahasa asal teks di gambar/novel. 'auto' = OCR Latin + deteksi otomatis.
const Map<String, String> kSourceLanguages = {
  'auto': 'Otomatis (Latin / Inggris)',
  'en': 'Inggris',
  'ja': 'Jepang',
  'ko': 'Korea',
  'zh': 'Mandarin',
};

class TranslationPrefs extends ChangeNotifier {
  TranslationPrefs._() {
    final p = sharedPreferencesInstance;
    final e = p.getString('tr_engine');
    engine = TranslationEngine.values.firstWhere((x) => x.name == e, orElse: () => TranslationEngine.online);
    final t = p.getString('tr_target');
    if (t != null && kTargetLanguages.containsKey(t)) target = t;
    final s = p.getString('tr_source');
    if (s != null && kSourceLanguages.containsKey(s)) source = s;
  }
  static final TranslationPrefs instance = TranslationPrefs._();

  TranslationEngine engine = TranslationEngine.online;
  String target = 'id';
  String source = 'auto';

  /// Berubah bila pengaturan berubah -> dipakai sebagai kunci cache hasil terjemahan.
  String get signature => '${engine.name}|$source|$target';

  void setEngine(TranslationEngine v) {
    engine = v;
    sharedPreferencesInstance.setString('tr_engine', v.name);
    notifyListeners();
  }

  void setTarget(String v) {
    target = v;
    sharedPreferencesInstance.setString('tr_target', v);
    notifyListeners();
  }

  void setSource(String v) {
    source = v;
    sharedPreferencesInstance.setString('tr_source', v);
    notifyListeners();
  }
}
