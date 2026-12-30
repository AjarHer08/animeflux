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

  Future<List<String>> _online(List<String> texts, String source, String target) async {
    final out = List<String>.filled(texts.length, '');
    var next = 0;
    Object? firstError;

    Future<void> worker() async {
      while (true) {
        final i = next++;
        if (i >= texts.length || firstError != null) return;
        final t = texts[i].trim();
        if (t.isEmpty) continue;
        try {
          out[i] = await _onlineOne(t, source, target);
        } catch (e) {
          firstError ??= e;
        }
      }
    }

    await Future.wait([for (var k = 0; k < 4; k++) worker()]);
    if (firstError != null) throw Exception('Terjemahan online gagal: $firstError');
    return out;
  }

  Future<String> _onlineOne(String text, String source, String target) async {
    final sb = StringBuffer();
    for (final chunk in _chunks(text, 1200)) {
      final res = await _dio.get<dynamic>(
        'https://translate.googleapis.com/translate_a/single',
        queryParameters: {
          'client': 'gtx',
          'sl': source == 'auto' ? 'auto' : source,
          'tl': target,
          'dt': 't',
          'q': chunk,
        },
      );
      final data = res.data;
      if (data is List && data.isNotEmpty && data[0] is List) {
        for (final seg in data[0] as List) {
          if (seg is List && seg.isNotEmpty && seg[0] is String) sb.write(seg[0]);
        }
      }
    }
    return sb.toString().trim();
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
