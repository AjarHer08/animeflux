/// Sheet pengaturan baca novel: huruf, font, dan latar kustom.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/novel_reader_prefs.dart';

class NovelReaderSettingsSheet extends StatelessWidget {
  const NovelReaderSettingsSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final prefs = NovelReaderPrefs.instance;
    return SafeArea(
      child: ListenableBuilder(
        listenable: prefs,
        builder: (context, _) {
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Tampilan baca', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                _slider('Ukuran huruf', prefs.fontSize, 12, 32, (v) => prefs.update(() => prefs.fontSize = v)),
                _slider('Jarak baris', prefs.lineHeight, 1.1, 2.4, (v) => prefs.update(() => prefs.lineHeight = v)),
                _slider('Jarak paragraf', prefs.paragraphSpacing, 0, 32,
                    (v) => prefs.update(() => prefs.paragraphSpacing = v)),
                _slider('Margin samping', prefs.sidePadding, 6, 40, (v) => prefs.update(() => prefs.sidePadding = v)),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final f in kNovelFonts.keys)
                      ChoiceChip(
                        label: Text(f),
                        selected: prefs.fontLabel == f,
                        onSelected: (_) => prefs.update(() => prefs.fontLabel = f),
                      ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Teks rata kiri-kanan'),
                  value: prefs.justify,
                  onChanged: (v) => prefs.update(() => prefs.justify = v),
                ),
                const Divider(),
                const Text('Latar belakang', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final t in kNovelThemes)
                      GestureDetector(
                        onTap: () => prefs.update(() => prefs.themeId = t.id),
                        child: Container(
                          width: 64,
                          height: 44,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: t.bg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: prefs.themeId == t.id
                                  ? Theme.of(context).colorScheme.primary
                                  : Colors.grey,
                              width: prefs.themeId == t.id ? 3 : 1,
                            ),
                          ),
                          child: Text('Aa', style: TextStyle(color: t.fg, fontWeight: FontWeight.w700)),
                        ),
                      ),
                    GestureDetector(
                      onTap: () => prefs.update(() => prefs.themeId = 'kustom'),
                      child: Container(
                        width: 64,
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: prefs.customBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: prefs.themeId == 'kustom'
                                ? Theme.of(context).colorScheme.primary
                                : Colors.grey,
                            width: prefs.themeId == 'kustom' ? 3 : 1,
                          ),
                        ),
                        child: Text('Kustom',
                            style: TextStyle(color: prefs.customFg, fontSize: 11, fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ],
                ),
                if (prefs.themeId == 'kustom') ...[
                  const SizedBox(height: 8),
                  const Text('Warna latar'),
                  ..._rgb(prefs.customBg, (c) => prefs.update(() => prefs.customBg = c)),
                  const Text('Warna teks'),
                  ..._rgb(prefs.customFg, (c) => prefs.update(() => prefs.customFg = c)),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.image_outlined),
                        label: Text(prefs.hasImage ? 'Ganti gambar latar' : 'Gambar latar dari galeri'),
                        onPressed: () async {
                          final picked = await ImagePicker().pickImage(
                            source: ImageSource.gallery,
                            imageQuality: 85,
                          );
                          if (picked != null) await prefs.setImageFrom(picked.path);
                        },
                      ),
                    ),
                    if (prefs.hasImage)
                      IconButton(
                        tooltip: 'Hapus gambar',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: prefs.clearImage,
                      ),
                  ],
                ),
                if (prefs.hasImage) ...[
                  if (File(prefs.bgImagePath!).existsSync())
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.file(File(prefs.bgImagePath!), height: 70, width: double.infinity, fit: BoxFit.cover),
                      ),
                    ),
                  _slider('Redaman gambar', prefs.bgDim, 0, 0.9, (v) => prefs.update(() => prefs.bgDim = v)),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _slider(String label, double v, double min, double max, ValueChanged<double> onChanged) {
    return Row(
      children: [
        SizedBox(width: 110, child: Text(label, style: const TextStyle(fontSize: 13))),
        Expanded(child: Slider(value: v.clamp(min, max).toDouble(), min: min, max: max, onChanged: onChanged)),
      ],
    );
  }

  List<Widget> _rgb(Color c, ValueChanged<Color> onChanged) {
    int r = c.red, g = c.green, b = c.blue;
    Widget s(String l, int v, Color active, void Function(int) set) => Row(
          children: [
            SizedBox(width: 18, child: Text(l)),
            Expanded(
              child: Slider(
                value: v.toDouble(),
                min: 0,
                max: 255,
                activeColor: active,
                onChanged: (x) {
                  set(x.round());
                  onChanged(Color.fromARGB(255, r, g, b));
                },
              ),
            ),
          ],
        );
    return [
      s('R', r, Colors.red, (x) => r = x),
      s('G', g, Colors.green, (x) => g = x),
      s('B', b, Colors.blue, (x) => b = x),
    ];
  }
}
