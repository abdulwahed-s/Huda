import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/film.dart';
import '../../engine/lanterns.dart';
import '../../engine/noise.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/sky.dart';
import '../card_page.dart';
import '../card_stage.dart';
import '../card_world.dart';
import '../m7/m7.dart';

/// The first evening of Ramadan: a thin new moon over the roofs, windows that
/// light up one by one, lanterns strung from minaret to minaret.
class RamadanPage extends CardPage {
  RamadanPage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xd19453,
          gleam: 0xffde91,
          ink: 0xffefce,
          accent: 0xffc884,
          sheet: [0x432545, 0x321836, 0x1a0e2d],
          night: true,
        ),
      );

  static const _shade = 0x1c0d33;

  @override
  WordInk get words => const WordInk(
    ink: 0xfff4e0,
    lit: 0xffd27c,
    glow: 0xffb45e,
    glowAlpha: .30,
    second: 0xf6e2d6,
    shadow: 18,
    shadowColor: _shade,
  );
  @override
  CardInk get cover => const CardInk(
    ink: 0xfff3da,
    second: 0xf3dcd2,
    accent: 0xffcf83,
    shadow: _shade,
  );
  @override
  (double, double) get coverRoom => (70, 440);
  @override
  (double, double) get ayahRoom => (60, 610);
  @override
  (double, double) get letterRoom => (48, 566);
  @override
  double get coverSize => 128;

  @override
  FilmNature get nature => around(NatureSound.night);

  /// The roofs of the approved Ramadan card, in that card's own units.
  late final _roofs = borrow(
    M7Stage(const CardFilmSpec.pieces(CardWorld.ramadan, '05')),
  );
  static const _zoom = 1.5, _foot = Offset(270, 448);

  /// How far the picture has gone down under the words.
  double get _down => mix(mix(0, 172, rise), 150, back);

  /// A place among the roofs, on the leaf.
  Offset _at(double x, double y) =>
      p(270 + (x - _foot.dx) * _zoom, 960 - (_foot.dy - y) * _zoom + _down);

  /// Dusk turns to night while the ayah is recited.
  double get _dark => e(2, duration * .8);

  static double _overRoofs(double x, double y) =>
      smooth(330, 520, y) * (1 - smooth(640, 710, y));

  @override
  Future<void> prepareWorld() async {
    const all = Rect.fromLTWH(40, 56, 460, 400);
    final s = _roofs..lights.clear();
    await Future.wait([
      s.bake('hills', all, () {
        s
          ..ridges(0x91425d, 2, 270)
          ..distantCity(291, 0x61334e);
      }, 3.1),
      s.bake('main', all, s.rooftops, 3.1),
      washSky(
        'dusk',
        box(-10, -240, 560, 1080),
        const [
          (0, 0x160f38), (.30, 0x2f1c55), (.50, 0x592c6c), (.66, 0x923f74),
          (.78, 0xd8606c), (.87, 0xff9a66), (.95, 0xffc989), (1, 0xffd9a0), //
        ],
        seed: 12,
        stroke: 0xffd9c4,
        strokeAlpha: .045,
      ),
      washSky(
        'night',
        box(-10, -240, 560, 1080),
        const [
          (0, 0x0b0a2a), (.34, 0x17133f), (.58, 0x2d1e56),
          (.76, 0x5b2f66), (.88, 0xa14d69), (1, 0xe08a63), //
        ],
        seed: 14,
        stroke: 0xffd9c4,
        strokeAlpha: .04,
      ),
      starSheet('stars', box(0, -200, 540, 700), seed: 77, count: 300),
      cloudBank(
        'cloud',
        box(-80, 300, 760, 420),
        seed: 19,
        light: 0xffb184,
        mid: 0xc85a78,
        shade: 0x5a2c64,
        cover: .56,
        size: .010,
        stretch: 4.6,
        sun: (0, 1),
        alpha: .8,
        where: _overRoofs,
      ),
      for (final (i, glass) in _glass.indexed)
        bake(
          'lamp$i',
          box(-40, -4, 80, 130),
          () => fanoos(rim: 0x2a1024, glass: glass),
          2.6,
        ),
      bake('ledge', box(-10, 0, 560, 140), _ledge, 2.2),
    ]);
  }

  static const _glass = [
    [0xd6362a, 0xf6a21d, 0x1b8a7a, 0xf6a21d, 0xd6362a],
    [0x2a7fa0, 0xffc04a, 0xb5307a, 0xffc04a, 0x2a7fa0],
    [0xf08a1d, 0xffd05a, 0xd6362a, 0xffd05a, 0xf08a1d],
  ];

  /// The parapet of the roof we stand on, pierced with stars.
  void _ledge() {
    final wall = grad(0, 0, 0, 140, [0x6b2f57, 0x3a1a42, 0x1c0f2e]);
    rect(-10, 22, 560, 120, wall);
    rect(-10, 12, 560, 13, grad(0, 12, 0, 25, [0xf0a06c, 0x8d4163, 0x4a2150]));
    line(-10, 12.6, 550, 12.6, 0xffcf8f, 1.6, .9);
    for (int i = 0; i < 10; i++) {
      final x = 14 + i * 57.0;
      place(x, 66, 1, 0, () {
        path(star(20, 8, .72), 0x140a26);
        path(star(20, 8, .72), 0xc4668b, 1.1, .8);
        path(star(9, 8, .6), 0x8d4163, 0, .9);
      });
      if (i < 9) {
        place(x + 28.5, 66, 1, 0, () {
          path('M 0 -13 L 6 0 L 0 13 L -6 0 Z', 0x140a26);
          path('M 0 -13 L 6 0 L 0 13 L -6 0 Z', 0xc4668b, 1, .7);
        });
      }
    }
    line(-10, 98, 550, 98, 0xc4668b, 1, .55);
  }

  static final _newMoon = Path.combine(
    PathOperation.difference,
    Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: 1)),
    Path()
      ..addOval(Rect.fromCircle(center: const Offset(-.30, -.24), radius: .93)),
  );

  /// The new moon after sunset: lit from below on the right, where the sun
  /// went.
  void _moon(double x, double y, double r) {
    dot(
      x,
      y,
      r * 4.4,
      radial(x, y, r * 4.4, [0xffe3b0, 0xffc58d, 0xffb184], [.42, .13, 0]),
    );
    // The dark side, just visible.
    dot(x, y, r, 0xffe0c0, .07);
    place(
      x,
      y,
      r,
      0,
      () => path(_newMoon, grad(1, -1, 0, 1, [0xffe9b8, 0xfffbe6])),
    );
  }

  @override
  void paintWorld() {
    final down = _down, dark = _dark;
    group(() {
      c.translate(0, down * .5);
      layer('dusk');
      layer('night', dark);
      stars('stars', .35 + .65 * dark);
    });
    twinkle(box(10, 20, 520, 420), 5, 16, .4 + .6 * dark);
    group(() {
      c.translate(t * 1.3 - 10, down * .62);
      layer('cloud', 1 - .45 * dark);
    });
    _moon(286, 520 + down * .56 + 16 * life, 35);
    within(_roofs, _zoom, _foot, down * .88, () => _roofs.layer('hills'));
    within(_roofs, _zoom, _foot, down, () {
      _roofs.layer('main');
      // Night settles on the walls, and the windows answer it.
      final n = _roofs.lights.length;
      for (final (i, Offset(dx: x, dy: y)) in _roofs.lights.indexed) {
        final on = clamp((dark * 1.5 + .35) - ((i * 7) % n) / n);
        if (on <= 0) continue;
        final q = on * (.75 + .25 * sin(t * 1.07 + i));
        dot(x, y, 15, radial(x, y, 14, [0xffb338, 0xff5c1d], [.5 * q, 0]));
        oval(x, y, 1.5, 3, 0xffedaf, 0, q);
      }
    });
    // From minaret to minaret.
    const cord = 0x2a1230;
    void lamp(
      int kind,
      double x,
      double y,
      double z,
      double swing,
      double on,
      double phase,
    ) => place(x, y, z, .055 * sin(swing), () {
      layer('lamp$kind');
      lanternLight(on, phase);
    });
    final a = _at(182, 238), b = _at(359, 232);
    swag(a.dx + 4, a.dy, b.dx - 3, b.dy, 62, 5, (i, x, y, _) {
      lamp(
        i % 3,
        x,
        y,
        i.isEven ? .56 : .44,
        t * .9 + i * 1.3,
        clamp(.55 + dark * 1.6 - i * .10),
        i * 1.7,
      );
    }, cord: cord);
    swag(-30, _at(0, 262).dy, a.dx - 4, a.dy, 30, 2, (i, x, y, _) {
      lamp((i + 1) % 3, x, y, .44, t * .85 + i * 2 + 4, .9, i * 2.7 + 1);
    }, cord: cord);
    swag(b.dx + 3, b.dy, 570, _at(0, 256).dy, 30, 2, (i, x, y, _) {
      lamp(i % 3, x, y, .44, t * .8 + i * 2 + 1, .9, i * 1.9 + 3);
    }, cord: cord);
    // The roof we stand on, and its own lantern.
    final ly = 868 + down * .55;
    group(() {
      c.translate(0, ly);
      layer('ledge');
    });
    place(438, ly + 14 - 119 * 1.32, 1.32, 0, () {
      oval(0, 119, 40, 6, 0x140820, 0, .55);
      layer('lamp1');
      lanternLight(1, .4);
    });
    // Its light on the stone.
    oval(
      438,
      ly + 20,
      150,
      26,
      radial(
        438,
        ly + 20,
        150,
        [0xffb562, 0xff8a45],
        [.42 + .04 * sin(t * 3.1), 0],
      ),
    );
  }
}
