/// OCR teks balon di gambar halaman komik (ML Kit, di perangkat).
library;

import 'dart:io';
import 'dart:ui' as ui;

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

  static Future<OcrPage> read(String path, String lang) {
    final run = _tail.then((_) => _read(path, lang));
    _tail = run.then((_) {}, onError: (_) {});
    return run;
  }

  static final _hasLetter = RegExp(r'[\p{L}]', unicode: true);

  static Future<OcrPage> _read(String path, String lang) async {
    final bytes = await File(path).readAsBytes();
    final buf = await ui.ImmutableBuffer.fromUint8List(bytes);
    final desc = await ui.ImageDescriptor.encoded(buf);
    final size = Size(desc.width.toDouble(), desc.height.toDouble());
    desc.dispose();
    buf.dispose();

    final cjk = lang == 'ja' || lang == 'zh';
    final recognizer = TextRecognizer(script: _script(lang));
    try {
      final res = await recognizer.processImage(InputImage.fromFilePath(path));
      final blocks = <OcrBlock>[];
      for (final b in res.blocks) {
        final text = b.text.replaceAll(RegExp(r'\s*\n\s*'), cjk ? '' : ' ').trim();
        if (text.length < 2 || !_hasLetter.hasMatch(text)) continue;
        blocks.add(OcrBlock(b.boundingBox, text));
      }
      return OcrPage(size, blocks);
    } finally {
      await recognizer.close();
    }
  }
}
