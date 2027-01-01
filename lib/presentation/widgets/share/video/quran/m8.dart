/// The M8 Quran films: the recitation (High pass, Caravanserai, Sunflowers
/// at dusk), the Mushaf follow-along (Iznik, Damask) and the single-ayah
/// loop (Rose fountain).
library;

import 'dart:io';
import 'dart:math' hide e;
import 'dart:ui' as ui;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import 'package:huda/core/services/mushaf_pack_service.dart';

import '../engine/film.dart';
import '../engine/ink.dart';
import '../engine/sketch.dart';
import 'passage.dart';

part 'book.dart';
part 'land.dart';
part 'ornament.dart';
part 'pool.dart';
part 'reading.dart';
part 'sunflowers.dart';

/// The six approved looks, in the order the mocks numbered them.
enum QuranLook {
  highPass,
  caravanserai,
  sunflowers,
  iznik,
  damask,
  roseFountain;

  bool get recitation => index < 3;
  bool get mushaf => index == 3 || index == 4;
  bool get loop => this == roseFountain;
}

const _gold = [0xaf7326, 0xd3a158, 0xb36536, 0xc8903f, 0xdfb99e, 0xc3aa61];
const _gleam = [0xfff3b6, 0xffdf8c, 0xffe6ad, 0xffe8a0, 0xffecd5, 0xffefad];
const _ink = [0x11363a, 0xfff4d5, 0x482038, 0x132536, 0xfff2df, 0xfff5d8];
const _accent = [0x93351b, 0xf8c87c, 0x982f45, 0x9e251b, 0xfdd2a0, 0xf6cc7d];
const _enamel = [0x1c5960, 0x252b58, 0x832546, 0x123b74, 0x482442, 0x034442];
const _sheet = [
  [0xfffbdf, 0xe9efd6, 0x88b6a5],
  [0x242f5b, 0x101c40, 0x060c27],
  [0xfff6e2, 0xffe4cf, 0xe2a08c],
  [0xfffbde, 0xfbeac8, 0xd69e61],
  [0x351e37, 0x25182b, 0x0f0d1d],
  [0x104844, 0x063331, 0x032022],
];

FilmPalette _palette(int id) => FilmPalette(
  gold: _gold[id],
  gleam: _gleam[id],
  ink: _ink[id],
  accent: _accent[id],
  enamel: _enamel[id],
  sheet: _sheet[id],
  night: id == 1 || id == 4 || id == 5,
);

/// Shared state of the three Quran film types.
class QuranStage extends FilmStage {
  QuranStage({
    required this.look,
    required this.passage,
    required this.labels,
    required this.base,
    required this.duration,
    this.silent = false,
    this.closingFrame = true,
    this.partIndex = 0,
    this.partCount = 1,
    this.mushaf,
  }) : super(_palette(look.index)) {
    double at = base;
    cues = [at];
    for (final v in passage.verses) {
      cues.add(at += v.seconds);
    }
  }

  void shade(
    Path shape,
    double dx,
    double dy,
    double blur, [
    double opacity = .4,
    int col = 0x0c0d16,
  ]) {
    group(() {
      c.translate(dx, dy);
      c.drawPath(
        shape,
        brush(col, 0, opacity)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur),
      );
    });
  }

  final QuranLook look;
  final QuranPassage passage;
  final QuranFilmLabels labels;

  /// The first ayah's recording starts here.
  final double base;
  final double duration;

  /// The loop without a recording.
  final bool silent;
  final bool closingFrame;
  final int partIndex, partCount;

  /// The installed Mushaf pack (Mushaf looks only).
  final MushafSource? mushaf;

  /// Start of each ayah's recording, then the end of the last.
  late final List<double> cues;

  int get id => look.index;
  List<QuranVerse> get rows => passage.verses;
  List<double> get clips => [for (final v in rows) v.seconds];
  String get title => passage.title;
  bool get continuation => partIndex > 0;

  /// The loop's phase: every motion closes after a whole number of turns.
  double get cycle => tau * t / duration;

  @override
  double get grainOpacity => look.mushaf ? .37 : .68;

  // Recitation leaves.
  final leaves = <List<Section>>[];
  final shortLeaves = <int, ShortLeaf>{};

  // Mushaf pages.
  final plates = <int, ui.Image>{};
  final beats = <Beat>[];

  /// Translations are set in Amiri, which covers Latin, Cyrillic, Arabic
  /// and Urdu; scripts it lacks fall back to the platform faces.
  String translationFont(String text) => FilmFonts.regular;
  bool translationRtl(String text) => arabicScript(text);

  Future<void> prepare() async {
    t = 0;
    if (look.mushaf) {
      releasePages();
      await prepareBook();
      return;
    }
    if (!look.loop) await layoutReadings();
    await bake('paper', box(0, 0, 540, 960), paper);
    if (look.loop) {
      await preparePool();
      return;
    }
    await prepareLand();
  }

  void paintFilm() {
    if (look.mushaf) {
      book();
      return;
    }
    layer('paper');
    if (look.loop) {
      pool();
      return;
    }
    landscape();
    reading();
    if (!continuation) opening();
  }

  void dispose() {
    releasePages();
    disposeLayers();
  }

  void releasePages() {
    for (final im in plates.values) {
      im.dispose();
    }
    plates.clear();
  }
}
