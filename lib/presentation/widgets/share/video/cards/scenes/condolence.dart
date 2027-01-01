import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/film.dart';
import '../../engine/noise.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/sky.dart';
import '../card_page.dart';
import '../card_stage.dart';
import '../card_world.dart';
import '../m6/m6.dart';

/// Condolence: a garden at night. Nothing opens and nothing hurries; only the
/// water moves, and one window stays lit.
class CondolencePage extends CardPage {
  CondolencePage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xb9a274,
          gleam: 0xffecc0,
          ink: 0xf2f3f7,
          accent: 0xe6d3a4,
          sheet: [0x172f44, 0x0e2239, 0x09172b],
          night: true,
        ),
      );

  static const _shade = 0x07142a;

  @override
  bool get messageFirst => true;
  @override
  WordInk get words => const WordInk(
    ink: 0xf6f0e2,
    lit: 0xf7d9a0,
    glow: 0xe8c890,
    glowAlpha: .20,
    second: 0xd9dfe4,
    shadow: 16,
    shadowColor: _shade,
  );
  @override
  CardInk get cover => const CardInk(
    ink: 0xf6efe0,
    second: 0xd9dde2,
    accent: 0xd9c08c,
    shadow: _shade,
  );
  @override
  (double, double) get coverRoom => letterRoom;
  @override
  (double, double) get ayahRoom => (52, 596);
  @override
  (double, double) get letterRoom => (44, 596);

  @override
  FilmNature get nature => around(NatureSound.shore);

  /// The garden and the pool of the approved condolence card, in that card's
  /// own units.
  late final _garden = borrow(
    M6Stage(const CardFilmSpec.pieces(CardWorld.condolence, '21')),
  );
  static const _zoom = 1.5, _foot = Offset(270, 434);

  double get _down => 14 * e(0, duration);

  static double _onWater(double x, double y) =>
      smooth(520, 590, y) * (1 - smooth(660, 735, y));

  @override
  Future<void> prepareWorld() async {
    const all = Rect.fromLTWH(42, 65, 460, 385);
    final s = _garden;
    await Future.wait([
      s.bake('distance', all, s.distance, 3.1),
      s.bake('water', all, s.pool, 3.1),
      s.bake('buildings', all, s.garden, 3.1),
      s.bake('bank', all, s.bank, 3.1),
      washSky(
        'sky',
        box(-10, -40, 560, 900),
        [
          (0, 0x071326),
          (.30, 0x0d2340),
          (.55, 0x1b3b5c),
          (.74, 0x3a5d78),
          (.88, 0x64808f),
          (1, 0x7d9399),
        ],
        seed: 33,
        stroke: 0xd4e3f2,
        strokeAlpha: .035,
      ),
      starSheet('stars', box(0, -20, 540, 640), seed: 44, count: 340),
      cloudBank(
        'mist',
        box(-160, 520, 880, 220),
        seed: 12,
        light: 0xdbe6ea,
        mid: 0xa9bfc9,
        shade: 0x7d98a8,
        cover: .50,
        size: .014,
        stretch: 5,
        sun: (0, -1),
        alpha: .5,
        soft: .16,
        where: _onWater,
      ),
    ]);
  }

  @override
  void paintWorld() {
    final down = _down, s = _garden;
    layer('sky');
    stars('stars');
    twinkle(box(10, 10, 520, 520), 3, 9, .55);
    within(s, _zoom, _foot, down * .7, () => s.layer('distance'));
    group(() {
      c.translate(t * 1.5 - 60, down * .8);
      layer('mist', .75);
    });
    within(s, _zoom, _foot, down, () {
      s
        ..layer('water')
        ..reflection(296)
        ..layer('buildings');
      // One window, steady.
      final v = .82 + .05 * sin(t * .7);
      dot(
        393,
        306,
        42,
        radial(393, 306, 42, [0xffd58f, 0xf0a85c], [.36 * v, 0]),
      );
    });
    within(s, _zoom, _foot, down * 1.2, () => s.layer('bank'));
  }
}
