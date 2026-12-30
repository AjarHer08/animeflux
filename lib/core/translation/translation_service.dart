/// Penerjemah teks: online (endpoint Google Translate) atau di perangkat (ML Kit).
library;

import 'dart:async';

import 'package:dio/dio.dart';
import 'package:google_mlkit_translation/google_mlkit_translation.dart';

import 'translation_prefs.dart';

class TranslationService {
  TranslationService._();
  static final TranslationService instance = TranslationService._();

  final Dio _dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 12),
    receiveTimeout: const Duration(seconds: 20),
    headers: const {'User-Agent': 'Mozilla/5.0 (Linux; Android 13) AnimeFlux'},
    responseType: ResponseType.json,
  ));

  /// Terjemahkan [texts] (urutan hasil sama dengan masukan). Teks kosong tetap kosong.
  Future<List<String>> translate(List<String> texts) {
    final p = TranslationPrefs.instance;
    return p.engine == TranslationEngine.online
        ? _online(texts, p.source, p.target)
        : _onDevice(texts, p.source, p.target);
  }

  // ----------------------------------------------------------------- online

  /// Batas permintaan serentak ke seluruh aplikasi (menghindari pembatasan 429).
  static final _Gate _gate = _Gate(3);

  Future<List<String>> _online(List<String> texts, String source, String target) async {
    final out = List<String>.filled(texts.length, '');
    // Kelompokkan banyak balon dalam satu permintaan (dipisah baris baru).
    final batches = <List<int>>[];
    var cur = <int>[];
    var len = 0;
    for (var i = 0; i < texts.length; i++) {
      final t = texts[i].trim();
      if (t.isEmpty) continue;
      if (cur.isNotEmpty && (len + t.length + 1 > 1100 || cur.length >= 25)) {
        batches.add(cur);
        cur = <int>[];
        len = 0;
      }
      cur.add(i);
      len += t.length + 1;
    }
    if (cur.isNotEmpty) batches.add(cur);

    var failed = 0;
    Object? lastError;
    await Future.wait([
      for (final batch in batches)
        _gate.run(() async {
          try {
            final res = await _translateBatch([for (final i in batch) texts[i].trim()], source, target);
            for (var k = 0; k < batch.length; k++) {
              out[batch[k]] = res[k];
            }
          } catch (e) {
            failed++;
            lastError = e;
          }
        }),
    ]);
    if (batches.isNotEmpty && failed == batches.length) {
      throw Exception('Terjemahan online gagal: $lastError');
    }
    return out;
  }

  Future<List<String>> _translateBatch(List<String> items, String source, String target) async {
    if (items.length == 1) return [await _onlineOne(items.first, source, target)];
    final joined = items.join('\n');
    if (joined.length <= 1150) {
      final r = await _request(joined, source, target);
      final parts = r.split('\n').map((e) => e.trim()).toList();
      while (parts.isNotEmpty && parts.last.isEmpty) {
        parts.removeLast();
      }
      if (parts.length == items.length) return parts;
    }
    // Jumlah baris tidak cocok: terjemahkan satu-satu.
    return [for (final t in items) await _onlineOne(t, source, target)];
  }

  Future<String> _onlineOne(String text, String source, String target) async {
    final sb = StringBuffer();
    for (final chunk in _chunks(text, 1100)) {
      sb.write(await _request(chunk, source, target));
    }
    return sb.toString().trim();
  }

  /// Satu permintaan dengan ulang otomatis (429/5xx/jaringan) dan jeda bertahap.
  Future<String> _request(String q, String source, String target) async {
    Object? last;
    for (var attempt = 0; attempt < 4; attempt++) {
      try {
        final res = await _dio.get<dynamic>(
          'https://translate.googleapis.com/translate_a/single',
          queryParameters: {'client': 'gtx', 'sl': source, 'tl': target, 'dt': 't', 'q': q},
        );
        final data = res.data;
        final sb = StringBuffer();
        if (data is List && data.isNotEmpty && data[0] is List) {
          for (final seg in data[0] as List) {
            if (seg is List && seg.isNotEmpty && seg[0] is String) sb.write(seg[0]);
          }
        }
        return sb.toString();
      } catch (e) {
        last = e;
        await Future<void>.delayed(Duration(milliseconds: 700 * (attempt + 1)));
      }
    }
    throw last ?? Exception('tidak diketahui');
  }

  /// Pecah teks panjang di batas kalimat/baris agar URL tidak terlalu panjang.
  static List<String> _chunks(String text, int max) {
    if (text.length <= max) return [text];
    final out = <String>[];
    var cur = StringBuffer();
    for (final part in text.split(RegExp(r'(?<=[.!?。！？\n])\s*'))) {
      if (cur.length + part.length + 1 > max && cur.isNotEmpty) {
        out.add(cur.toString());
        cur = StringBuffer();
      }
      if (part.length > max) {
        for (var i = 0; i < part.length; i += max) {
          out.add(part.substring(i, i + max > part.length ? part.length : i + max));
        }
      } else {
        if (cur.isNotEmpty) cur.write(' ');
        cur.write(part);
      }
    }
    if (cur.isNotEmpty) out.add(cur.toString());
    return out;
  }

  // ------------------------------------------------------------- on-device

  TranslateLanguage _lang(String code) =>
      TranslateLanguage.values.firstWhere((l) => l.bcpCode == code, orElse: () => TranslateLanguage.english);

  Future<List<String>> _onDevice(List<String> texts, String source, String target) async {
    // ML Kit tidak mendeteksi bahasa sendiri: 'auto' dianggap Inggris.
    final src = source == 'auto' ? 'en' : source;
    if (src == target) return [for (final t in texts) t.trim()];
    final manager = OnDeviceTranslatorModelManager();
    for (final code in {src, target}) {
      if (!await manager.isModelDownloaded(code)) {
        final ok = await manager.downloadModel(code, isWifiRequired: false);
        if (!ok) throw Exception('Model bahasa "$code" gagal diunduh (cek koneksi).');
      }
    }
    final translator = OnDeviceTranslator(sourceLanguage: _lang(src), targetLanguage: _lang(target));
    try {
      final out = <String>[];
      for (final t in texts) {
        final s = t.trim();
        out.add(s.isEmpty ? '' : (await translator.translateText(s)).trim());
      }
      return out;
    } finally {
      await translator.close();
    }
  }
}

/// Semaphore sederhana.
class _Gate {
  final int max;
  int _running = 0;
  final List<Completer<void>> _waiting = [];
  _Gate(this.max);

  Future<T> run<T>(Future<T> Function() job) async {
    if (_running >= max) {
      final c = Completer<void>();
      _waiting.add(c);
      await c.future;
    }
    _running++;
    try {
      return await job();
    } finally {
      _running--;
      if (_waiting.isNotEmpty) _waiting.removeAt(0).complete();
    }
  }
}
