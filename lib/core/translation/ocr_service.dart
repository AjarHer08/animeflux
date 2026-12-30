/// OCR teks balon di gambar halaman komik (ML Kit, di perangkat).
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:path_provider/path_provider.dart';

import 'package:flutter/painting.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

class OcrBlock {
  final Rect rect; // dalam piksel gambar asli
  final String text;
  const OcrBlock(this.rect, this.text);
}

class OcrPage {
  final Size size;
  final List<OcrBlock> blocks;
  const OcrPage(this.size, this.blocks);
}

class OcrCancelled implements Exception {
  const OcrCancelled();
}

class OcrService {
  OcrService._();

  /// Satu OCR sekali jalan agar memori tidak melonjak saat banyak halaman.
  static Future<void> _tail = Future.value();

  static TextRecognitionScript _script(String lang) {
    switch (lang) {
      case 'ja':
        return TextRecognitionScript.japanese;
      case 'ko':
        return TextRecognitionScript.korean;
      case 'zh':
        return TextRecognitionScript.chinese;
      default:
        return TextRecognitionScript.latin;
    }
  }

  /// [cancelled] dicek sebelum mulai: halaman yang sudah di-scroll jauh dilewati.
  static Future<OcrPage> read(String path, String lang, {bool Function()? cancelled}) {
    final run = _tail.then((_) {
      if (cancelled != null && cancelled()) throw const OcrCancelled();
      return _read(path, lang);
    });
    _tail = run.then((_) {}, onError: (_) {});
    return run;
  }

  static final _hasLetter = RegExp(r'[\p{L}]', unicode: true);

  /// Tinggi maksimum satu potongan. Gambar webtoon yang sangat tinggi dipotong
  /// agar ML Kit tidak mengecilkannya sampai teks tak terbaca.
  static const _tileH = 1500;
  static const _overlap = 160;

  static Future<OcrPage> _read(String path, String lang) async {
    final bytes = await File(path).readAsBytes();
    final buf = await ui.ImmutableBuffer.fromUint8List(bytes);
    final desc = await ui.ImageDescriptor.encoded(buf);
    final w = desc.width;
    final h = desc.height;
    desc.dispose();
    buf.dispose();
    final size = Size(w.toDouble(), h.toDouble());

    final cjk = lang == 'ja' || lang == 'zh';
    final recognizer = TextRecognizer(script: _script(lang));
    try {
      final blocks = <OcrBlock>[];

      void collect(RecognizedText res, double dy, double keepTop, double keepBottom) {
        for (final b in res.blocks) {
          final r = b.boundingBox;
          final cy = r.center.dy;
          if (cy < keepTop || cy >= keepBottom) continue;
          final text = b.text.replaceAll(RegExp(r'\s*\n\s*'), cjk ? '' : ' ').trim();
          if (text.length < 2 || !_hasLetter.hasMatch(text)) continue;
          blocks.add(OcrBlock(r.shift(Offset(0, dy)), text));
        }
      }

      if (h <= _tileH + _overlap) {
        final res = await recognizer.processImage(InputImage.fromFilePath(path));
        collect(res, 0, -1e9, 1e9);
      } else {
        final codec = await ui.instantiateImageCodec(bytes);
        final frame = await codec.getNextFrame();
        final img = frame.image;
        final tmp = await getTemporaryDirectory();
        try {
          var y = 0;
          var idx = 0;
          while (y < h) {
            final th = (y + _tileH > h) ? h - y : _tileH;
            final last = y + th >= h;
            final rec = ui.PictureRecorder();
            ui.Canvas(rec).drawImageRect(
              img,
              Rect.fromLTWH(0, y.toDouble(), w.toDouble(), th.toDouble()),
              Rect.fromLTWH(0, 0, w.toDouble(), th.toDouble()),
              ui.Paint()..filterQuality = ui.FilterQuality.high,
            );
            final pic = rec.endRecording();
            final tile = await pic.toImage(w, th);
            final data = await tile.toByteData(format: ui.ImageByteFormat.png);
            tile.dispose();
            pic.dispose();
            if (data != null) {
              final f = File('${tmp.path}/ocr_tile_${DateTime.now().microsecondsSinceEpoch}_$idx.png');
              await f.writeAsBytes(data.buffer.asUint8List(), flush: true);
              try {
                final res = await recognizer.processImage(InputImage.fromFilePath(f.path));
                collect(
                  res,
                  y.toDouble(),
                  idx == 0 ? -1e9 : _overlap / 2,
                  last ? 1e9 : th - _overlap / 2,
                );
              } finally {
                try {
                  await f.delete();
                } catch (_) {}
              }
            }
            if (last) break;
            y += _tileH - _overlap;
            idx++;
          }
        } finally {
          img.dispose();
          codec.dispose();
        }
      }
      return OcrPage(size, blocks);
    } finally {
      await recognizer.close();
    }
  }
}
