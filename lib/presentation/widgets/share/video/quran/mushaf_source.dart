import 'dart:io';

import '../../../../../core/services/mushaf_pack_service.dart';

class MushafSource {
  MushafSource({
    required this.layout,
    required this.file,
    this.madani = true,
    this.tinted = true,
  });

  factory MushafSource.installed(MushafPackService service) => MushafSource(
    layout: service.layout!,
    file: service.pageFile,
    madani: service.pack != MushafPack.indopak,
    tinted: service.pack.tinted,
  );
  final MushafPackLayout layout;
  final File Function(int page) file;

  final bool madani;

  final bool tinted;

  late final Map<(int, int), List<int>> _pages = () {
    final map = <(int, int), List<int>>{};
    final numbers = layout.pages.keys.toList()..sort();
    for (final n in numbers) {
      for (final r in layout.pages[n]!.ayahs) {
        final list = map.putIfAbsent((r.surah, r.ayah), () => []);
        if (!list.contains(n)) list.add(n);
      }
    }
    return map;
  }();

  List<int> pagesOf(int surah, int ayah) => _pages[(surah, ayah)] ?? const [];
}
