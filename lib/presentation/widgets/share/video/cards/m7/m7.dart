/// The six M7 windows: Eid al-Fitr, Ramadan begins, the last ten nights,
/// Wedding, New baby and Get well soon.
library;

import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/ink.dart';
import '../../engine/sketch.dart';
import '../card_stage.dart';

part 'architecture.dart';
part 'flowers.dart';
part 'folio.dart';
part 'nature.dart';
part 'opening.dart';
part 'world.dart';

const _gold = [0xb5701a, 0xd19453, 0xaaa584, 0xcf9e55, 0xb57149, 0x818252];
const _gleam = [0xffef98, 0xffde91, 0xffebbf, 0xffdda0, 0xffedb1, 0xfaf1b1];
const _ink = [0x49282b, 0xffefce, 0xf2f3f7, 0xfff0d8, 0x423047, 0x123d41];
const _accent = [0x982e18, 0xffc884, 0xedda9e, 0xffc796, 0x863b41, 0x484376];
const _enamel = [0x89291d, 0x592958, 0x224379, 0x932747, 0x497f88, 0x295c5a];
const _sheet = [
  [0xfff6db, 0xffe9ae, 0xe8a54c],
  [0x432545, 0x321836, 0x1a0e2d],
  [0x132e56, 0x091b40, 0x050e29],
  [0x12463f, 0x07362f, 0x02231f],
  [0xfff7e6, 0xffe3cd, 0xe4a391],
  [0xf4fae9, 0xe0efe2, 0x92bfb9],
];
const _night = [false, true, true, true, false, false];

FilmPalette _palette(int id) => FilmPalette(
  gold: _gold[id],
  gleam: _gleam[id],
  ink: _ink[id],
  accent: _accent[id],
  enamel: _enamel[id],
  sheet: _sheet[id],
  night: _night[id],
);

class M7Stage extends CardStage {
  M7Stage(CardFilmSpec spec) : super(spec, _palette(spec.world.slot));

  /// Window lights on the Ramadan roofs, collected while baking.
  final lights = <Offset>[];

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
