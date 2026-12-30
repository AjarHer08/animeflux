/// Pemilih Anime / Komik untuk tab Favorit dan Riwayat.
library;

import 'package:flutter/material.dart';

enum MediaKind { anime, comic, novel }

class MediaKindToggle extends StatelessWidget {
  final MediaKind value;
  final ValueChanged<MediaKind> onChanged;
  const MediaKindToggle({super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<MediaKind>(
      showSelectedIcon: false,
      segments: const [
        ButtonSegment(
          value: MediaKind.anime,
          icon: Icon(Icons.movie_outlined),
          label: Text('Anime'),
        ),
        ButtonSegment(
          value: MediaKind.comic,
          icon: Icon(Icons.menu_book_outlined),
          label: Text('Komik'),
        ),
        ButtonSegment(
          value: MediaKind.novel,
          icon: Icon(Icons.auto_stories_outlined),
          label: Text('Novel'),
        ),
      ],
      selected: {value},
      onSelectionChanged: (s) => onChanged(s.first),
    );
  }
}
