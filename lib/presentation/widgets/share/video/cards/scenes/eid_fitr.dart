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
import '../m7/m7.dart';
import 'eid_garland.dart';

/// The morning of Eid al-Fitr: a garlanded gate with the sun coming up behind
/// it, flowers and small lanterns strung over the street.
class EidFitrPage extends CardPage with EidGarland {
  EidFitrPage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xb5701a,
          gleam: 0xffef98,
          ink: 0x49282b,
          accent: 0x982e18,
          sheet: [0xfff6db, 0xffe9ae, 0xe8a54c],
          night: false,
        ),
      );

  static const _second = 0x553023;

  @override
  WordInk get words => const WordInk(
    ink: 0x471a19,
    lit: 0xb5360f,
    glow: 0xfffbe4,
    glowAlpha: .9,
    second: _second,
  );
  @override
  CardInk get cover =>
      const CardInk(ink: 0x4b1a1a, second: _second, accent: 0xa3360f);
  @override
  (double, double) get coverRoom => (96, 520);
  @override
  (double, double) get ayahRoom => (96, 660);
  @override
  (double, double) get letterRoom => (92, 640);
  @override
  double get coverSize => 128;

  @override
  FilmNature get nature => around(NatureSound.birds);

  /// The street and the gate of the approved Eid card, in that card's own
  /// units.
  @override
  late final street = borrow(
    M7Stage(const CardFilmSpec.pieces(CardWorld.eid, '11')),
  );
  static const _zoom = 1.52, _foot = Offset(253, 431);

  double get _down => mix(mix(0, 205, rise), 178, back);

  static double _x(double x) => 270 + (x - _foot.dx) * _zoom;
  static double _y(double y) => 960 - (_foot.dy - y) * _zoom;

  static double _aroundWords(double x, double y) =>
      smooth(60, 200, y) *
      (1 - smooth(500, 620, y)) *
      smooth(120, 330, (x - 270).abs() + 70);

  @override
  Future<void> prepareWorld() async {
    const all = Rect.fromLTWH(40, 56, 460, 400);
    final s = street;
    await Future.wait([
      s.bake('hills', all, () {
        s
          ..ridges(0xe98d46, 2, 224)
          ..distantCity(243, 0xad5a37);
      }, 3.1),
      s.bake('main', all, s.eidTown, 3.1),
      s.bake('bushes', all, () {
        for (int i = 0; i < 4; i++) {
          s.bush(64 + i * 23.0, 380, 31, 0x1c5841, flowers: true);
          s.bush(361 + i * 33.0, 378, 30, 0x196756, flowers: true);
        }
      }, 3.1),
      s.bake(
        'palmA',
        box(-10, 200, 260, 160),
        () => s.palm(125, 346, .97, 0x225c46, .16),
        3.1,
      ),
      s.bake(
        'palmB',
        box(300, 200, 260, 180),
        () => s.palm(414, 368, 1.06, 0x105648, -.17),
        3.1,
      ),
      washSky('sky', box(-10, -260, 560, 1080), [
        (0, 0x62b9bd),
        (.34, 0x93d1c9),
        (.56, 0xd6e8c9),
        (.72, 0xfdeabb),
        (.86, 0xffcf80),
        (1, 0xffa85c),
      ], seed: 8),
      cloudBank(
        'cloud',
        box(-80, 60, 760, 560),
        seed: 31,
        light: 0xfffbe6,
        mid: 0xffe2ae,
        shade: 0xf3b585,
        cover: .575,
        size: .0074,
        stretch: 3.4,
        sun: (.4, .9),
        alpha: .85,
        where: _aroundWords,
      ),
      bakeGarland(),
      for (int i = 0; i < 6; i++)
        s.bake('flower$i', box(-22, -22, 44, 44), () {
          s.bloom(0, 0, _flower(i), 0, second: i.isOdd);
        }, 3.1),
    ]);
  }

  static double _flower(int i) => (i.isEven ? 13 : 16) * (.31 + i * .099);

  /// What moves in the street: six flowers that open beside the road, and
  /// petals in a light breeze. It is the street's own `morning()`, but an open
  /// flower is painted once and then only sways.
  void _morning() {
    final s = street;
    for (int i = 0; i < 6; i++) {
      final f = .31 + i * .099,
          x = s.road(f) + 17 + 84 * f,
          y = 297 + 136 * f * f,
          sway = sin(s.t * 1.43 - i) * 2 * f;
      final open = s.e(3.6 + .56 * i, 7.1 + .74 * i);
      s
        ..line(x, y + 3, x + sway, y - 14 * f, 0x21503d, 1.5)
        ..leaf(x, y + 1, 17 * f, 1 + sway * .09);
      s.place(x + sway, y - 14 * f, 1, .37 + sway * .06, () {
        open == 1
            ? s.layer('flower$i')
            : s.bloom(
                0,
                0,
                _flower(i),
                0,
                open: .27 + .73 * open,
                second: i.isOdd,
              );
      });
    }
    for (int i = 0; i < 10; i++) {
      final q = (s.t * (.091 + .004 * (i % 3)) + .38197 * i) % 1,
          f = .36 + .047 * i,
          h = sin(pi * q);
      s.fallenPetal(
        s.road(f) + (q - .5) * (20 + f * 66),
        297 + 136 * f * f,
        1.23 * f * s.e(0, .15, q) * s.e(1, .82, q),
        .68 * sin(12 * q + i),
        petalInk[i % 5],
        lift: h * h * (19 + 11 * cos(9 * q + i)),
      );
    }
  }

  @override
  void paintWorld() {
    final down = _down;
    group(() {
      c.translate(0, down * .52);
      layer('sky');
    });
    // The sun clears the wall while the ayah is recited.
    final up = out(life) * 92;
    final sunX = _x(336), sunY = _y(222) + down * .86 + 46 - up;
    beams(sunX, sunY, 620, 0xfff0b8, .16);
    sunOrb(sunX, sunY, 40, core: 0xfffce6, halo: 0xffdf8c, glow: .95);
    group(() {
      c.translate(-t * 1.6, down * .62);
      layer('cloud');
    });
    farBirds(_x(330) - t * 6, _y(150) + down * .7, k: 0x6d4636, away: away);
    final s = street;
    within(s, _zoom, _foot, down * .9, () => s.layer('hills'));
    within(s, _zoom, _foot, down, () {
      s.layer('main');
      // The gate breathes light.
      dot(
        253,
        276,
        46,
        radial(
          253,
          276,
          46,
          [0xfff3bf, 0xffd77c],
          [.42 + .06 * sin(t * .9), 0],
        ),
      );
      _morning();
    }, t + 4);
    within(s, _zoom, _foot, down * 1.18, () {
      place(125, 346, 1, .012 * sin(t * .8), () {
        c.translate(-125, -346);
        s.layer('palmA');
      });
      place(414, 368, 1, .013 * sin(t * .74 + 2), () {
        c.translate(-414, -368);
        s.layer('palmB');
      });
      s.layer('bushes');
    });
    paintGarland();
  }
}
