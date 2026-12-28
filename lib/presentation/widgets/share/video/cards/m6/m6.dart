/// The two M6 folios: Friday (Salawat) and Condolences.
library;

import 'dart:math' hide e;
import 'dart:typed_data';
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/ink.dart';
import '../../engine/sketch.dart';
import '../card_stage.dart';

part 'case.dart';
part 'flowers.dart';
part 'folio.dart';
part 'world.dart';

FilmPalette _palette(bool night) => FilmPalette(
  gold: night ? 0xb7a074 : 0xb47731,
  gleam: night ? 0xe7d7a8 : 0xffecab,
  ink: night ? 0xfff3d3 : 0x133a3e,
  accent: night ? 0xd6b888 : 0x96412b,
  sheet: night
      ? const [0x172f44, 0x0e2239, 0x09172b]
      : const [0xfff5dc, 0xfcecc9, 0xeac582],
  night: night,
);

class M6Stage extends CardStage {
  M6Stage(CardFilmSpec spec) : super(spec, _palette(spec.world.slot == 1));

  @override
  Future<void> prepare() => prepareFolio();

  @override
  void paintFilm() => paintFolio();

  @override
  List<int> get foldColors => night
      ? const [0x0a192b, 0x233a51, 0x354c60, 0x243f51, 0x0b192d]
      : const [0xc19868, 0xffe7b5, 0xfffadd, 0xfce9be, 0xd2a26a];

  @override
  void signatureFlower(double f) {
    trace(d('M 325 875 Q 353 874 362 846'), f, gold, 1.25);
    leaf(344, 869, 21 * f, -.2);
    leaf(351, 862, 18 * f, 1.42, pale: true);
    bloom(362, 846, 13, -.3, kind: night ? 1 : 0, open: e(.32, 1, f));
  }
}
