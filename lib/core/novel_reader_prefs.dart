/// Pengaturan tampilan pembaca novel: ukuran huruf, font, dan LATAR yang bisa
/// dikustom (tema siap pakai, warna sendiri, atau gambar dari galeri).
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'theme/app_theme.dart' show sharedPreferencesInstance;

class NovelTheme {
  final String id;
  final String label;
  final Color bg;
  final Color fg;
  const NovelTheme(this.id, this.label, this.bg, this.fg);
}

const kNovelThemes = <NovelTheme>[
  NovelTheme('putih', 'Putih', Color(0xFFFFFFFF), Color(0xFF1B1B1B)),
  NovelTheme('krem', 'Krem', Color(0xFFF6EFDD), Color(0xFF3A3226)),
  NovelTheme('sepia', 'Sepia', Color(0xFFE9D8B4), Color(0xFF4B3A21)),
  NovelTheme('abu', 'Abu terang', Color(0xFFE6E6E6), Color(0xFF222222)),
  NovelTheme('gelap', 'Abu gelap', Color(0xFF2B2B2B), Color(0xFFD8D8D8)),
  NovelTheme('hitam', 'Hitam', Color(0xFF000000), Color(0xFFBDBDBD)),
  NovelTheme('mint', 'Hijau mint', Color(0xFFDDEEDD), Color(0xFF1F3A25)),
  NovelTheme('malam', 'Biru malam', Color(0xFF14213D), Color(0xFFE0E6F5)),
];

/// Pilihan font. Null = font bawaan sistem.
const kNovelFonts = <String, String?>{
  'Bawaan': null,
  'Serif': 'serif',
  'Mono': 'monospace',
};

class NovelReaderPrefs extends ChangeNotifier {
  NovelReaderPrefs._() {
    _load();
  }
  static final NovelReaderPrefs instance = NovelReaderPrefs._();

  static const _k = 'novel_reader_v1_';

  double fontSize = 18;
  double lineHeight = 1.7;
  double paragraphSpacing = 12;
  double sidePadding = 18;
  bool justify = false;
  String fontLabel = 'Bawaan';

  /// id tema, atau 'kustom' bila memakai warna sendiri.
  String themeId = 'krem';
  Color customBg = const Color(0xFFF6EFDD);
  Color customFg = const Color(0xFF222222);

  /// Gambar latar (path file di penyimpanan app) + redaman 0..0.9 agar teks terbaca.
  String? bgImagePath;
  double bgDim = 0.45;

  String? get fontFamily => kNovelFonts[fontLabel];

  Color get background {
    if (themeId == 'kustom') return customBg;
    return kNovelThemes.firstWhere((t) => t.id == themeId, orElse: () => kNovelThemes[1]).bg;
  }

  Color get foreground {
    if (themeId == 'kustom') return customFg;
    return kNovelThemes.firstWhere((t) => t.id == themeId, orElse: () => kNovelThemes[1]).fg;
  }

  bool get hasImage => bgImagePath != null && File(bgImagePath!).existsSync();

  /// Dengan gambar latar, warna teks mengikuti terang/gelapnya warna redaman.
  Color get effectiveForeground => foreground;

  void _load() {
    final p = sharedPreferencesInstance;
    fontSize = p.getDouble('${_k}fs') ?? fontSize;
    lineHeight = p.getDouble('${_k}lh') ?? lineHeight;
    paragraphSpacing = p.getDouble('${_k}ps') ?? paragraphSpacing;
    sidePadding = p.getDouble('${_k}sp') ?? sidePadding;
    justify = p.getBool('${_k}just') ?? justify;
    final f = p.getString('${_k}font');
    if (f != null && kNovelFonts.containsKey(f)) fontLabel = f;
    themeId = p.getString('${_k}theme') ?? themeId;
    final bg = p.getInt('${_k}bg');
    final fg = p.getInt('${_k}fg');
    if (bg != null) customBg = Color(bg);
    if (fg != null) customFg = Color(fg);
    bgImagePath = p.getString('${_k}img');
    bgDim = p.getDouble('${_k}dim') ?? bgDim;
  }

  Future<void> _save() async {
    final p = sharedPreferencesInstance;
    await p.setDouble('${_k}fs', fontSize);
    await p.setDouble('${_k}lh', lineHeight);
    await p.setDouble('${_k}ps', paragraphSpacing);
    await p.setDouble('${_k}sp', sidePadding);
    await p.setBool('${_k}just', justify);
    await p.setString('${_k}font', fontLabel);
    await p.setString('${_k}theme', themeId);
    await p.setInt('${_k}bg', customBg.value);
    await p.setInt('${_k}fg', customFg.value);
    await p.setDouble('${_k}dim', bgDim);
    if (bgImagePath == null) {
      await p.remove('${_k}img');
    } else {
      await p.setString('${_k}img', bgImagePath!);
    }
  }

  void update(void Function() change) {
    change();
    notifyListeners();
    _save();
  }

  /// Salin gambar pilihan ke folder app supaya awet, lalu pakai sebagai latar.
  Future<void> setImageFrom(String pickedPath) async {
    final dir = await getApplicationDocumentsDirectory();
    final dot = pickedPath.lastIndexOf('.');
    final ext = (dot > pickedPath.lastIndexOf('/') && dot != -1) ? pickedPath.substring(dot) : '.jpg';
    final dest = '${dir.path}/novel_bg_${DateTime.now().millisecondsSinceEpoch}$ext';
    await File(pickedPath).copy(dest);
    final old = bgImagePath;
    update(() => bgImagePath = dest);
    if (old != null && old.startsWith(dir.path)) {
      try {
        await File(old).delete();
      } catch (_) {}
    }
  }

  Future<void> clearImage() async {
    final old = bgImagePath;
    update(() => bgImagePath = null);
    if (old != null) {
      try {
        await File(old).delete();
      } catch (_) {}
    }
  }
}
