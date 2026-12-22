/// The seven M9 leaves: Iftar and suhoor, Hajj, Fasts, Journeys, Gratitude,
/// Love and New beginnings.
library;

import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/ink.dart';
import '../../engine/sketch.dart';
import '../card_stage.dart';

part 'flowers.dart';
part 'folio.dart';
part 'land.dart';
part 'objects.dart';
part 'opening.dart';
part 'world.dart';

const _gold = [
  0xc78b51,
  0xb87a34,
  0x89b4b1,
  0x9d6b42,
  0xc9a353,
  0xa45c51,
  0x9c7426,
];
const _gleam = [
  0xffe8ad,
  0xffefaf,
  0xf8f4d9,
  0xffebad,
  0xffefae,
  0xffdea8,
  0xfff4ae,
];
const _ink = [
  0xfff3d9,
  0x412435,
  0xf7fbec,
  0x152735,
  0xfff3da,
  0x422139,
  0x203c29,
];
const _accent = [
  0xffc597,
  0x82321b,
  0xffdaab,
  0x145174,
  0xffc890,
  0x8c2e4d,
  0x645119,
];
const _enamel = [
  0x21606d,
  0x913f27,
  0x275063,
  0x145372,
  0x961f39,
  0x75304f,
  0x286344,
];
const _sheet = [
  [0x69233b, 0x4b182c, 0x29102a],
  [0xfff9e9, 0xf9e3bf, 0xd69f78],
  [0x114952, 0x08343e, 0x05192c],
  [0xf1f8f6, 0xcfe6ea, 0x80a8bb],
  [0x454c20, 0x303918, 0x152311],
  [0xfff3e4, 0xf8d8c9, 0xba7581],
  [0xfffbd9, 0xeaf1bc, 0x9db477],
];

FilmPalette _palette(int id) => FilmPalette(
  gold: _gold[id],
  gleam: _gleam[id],
  ink: _ink[id],
  accent: _accent[id],
  enamel: _enamel[id],
  sheet: _sheet[id],
  night: const [0, 2, 4].contains(id),
);

class M9Stage extends CardStage {
  M9Stage(CardFilmSpec spec) : super(spec, _palette(spec.world.slot));

  /// The card being shown: some families vary the light or the opening per
  /// card (suhoor before dawn, safe travels without the key, the white days'
  /// full moon).
  String get card => spec.cardId;

  @override
  Future<void> prepare() => prepareFolio();

  @override
  void paintFilm() => paintFolio();

  @override
  void signatureFlower(double f) {
    trace(d('M 325 875 Q 353 874 362 846'), f, gold, 1.25);
    leaf(344, 869, 21 * f, -.2);
    leaf(351, 862, 18 * f, 1.42, pale: true);
    bloom(362, 846, 13, -.3, open: e(.32, 1, f));
  }
}
