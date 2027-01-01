/// The two M6 folios: Friday (Salawat) and Condolences.
library;

import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/sketch.dart';
import '../card_stage.dart';

part 'flowers.dart';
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
}
