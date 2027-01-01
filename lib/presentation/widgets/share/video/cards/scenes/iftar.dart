import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/film.dart';
import '../../engine/land.dart';
import '../../engine/lanterns.dart';
import '../../engine/noise.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/sky.dart';
import '../card_page.dart';

/// The table at sunset: dates, water and a lamp on the roof, with the city
/// below. For suhoor it is the same table in the blue before _dawn.
class IftarPage extends CardPage {
  IftarPage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xd99a55,
          gleam: 0xffe8ad,
          ink: 0xfff3d9,
          accent: 0xffc597,
          sheet: [0x69233b, 0x4b182c, 0x29102a],
          night: true,
        ),
      );

  /// Suhoor.
  late final bool _dawn = text.entry.id == '23';

  @override
  WordInk get words => _dawn
      ? const WordInk(
          ink: 0xf6f3ea,
          lit: 0xffd68e,
          glow: 0xffc070,
          glowAlpha: .26,
          second: 0xdde6ee,
          shadow: 16,
          shadowColor: 0x0b1436,
        )
      : const WordInk(
          ink: 0xfff4e2,
          lit: 0xffd884,
          glow: 0xffba62,
          glowAlpha: .30,
          second: 0xfff1e4,
          shadow: 18,
          shadowColor: 0x31123c,
        );

  /// The sky burns low over the city.
  @override
  int? footInk(double y) => !_dawn && y > 505 ? 0x43102f : null;
  @override
  CardInk get cover => _dawn
      ? const CardInk(
          ink: 0xf8f3e6,
          second: 0xdbe5ee,
          accent: 0xf6d694,
          shadow: 0x0b1436,
        )
      : const CardInk(
          ink: 0xfff4de,
          second: 0xfff0e2,
          accent: 0xffd487,
          shadow: 0x31123c,
        );
  @override
  (double, double) get coverRoom => (70, 440);
  @override
  (double, double) get ayahRoom => (54, 570);
  @override
  (double, double) get letterRoom => (56, 580);
  @override
  double get coverSize => 124;

  @override
  FilmNature get nature => around(NatureSound.pour);

  double get _down => mix(mix(0, 86, rise), 74, back);

  /// The night, which comes at sunset and goes before _dawn.
  double get _night => _dawn ? 1 - e(1, duration) : e(.5, duration * .85);

  /// The lit windows of the city.
  final _windows = <Offset>[];

  static final _lastMoon = Path.combine(
    PathOperation.difference,
    Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: 22)),
    Path()
      ..addOval(Rect.fromCircle(center: const Offset(7.5, -4.5), radius: 21)),
  );

  static double _overCity(double x, double y) =>
      smooth(330, 470, y) * (1 - smooth(600, 655, y));
  static double _beforeDawn(double x, double y) =>
      smooth(360, 500, y) *
      (1 - smooth(600, 660, y)) *
      mix(.3, 1, smooth(60, 220, (x - 270).abs()));

  @override
  Future<void> prepareWorld() async {
    _windows.clear();
    final air = box(-10, -140, 560, 900);
    await Future.wait([
      if (_dawn) ...[
        washSky(
          'sky',
          air,
          const [
            (0, 0x070d2c), (.30, 0x10214f), (.54, 0x274a80), (.72, 0x5587ab),
            (.83, 0xa6c4c4), (.90, 0xf0dcb4), (1, 0xf6b98c), //
          ],
          seed: 5,
          stroke: 0xcfe0ff,
          strokeAlpha: .04,
        ),
        starSheet('stars', box(0, -60, 540, 620), seed: 23, count: 330),
        cloudBank(
          'cloud',
          box(-80, 340, 760, 330),
          seed: 9,
          light: 0xf7d6bd,
          mid: 0x8fa3c0,
          shade: 0x3f5b8c,
          cover: .57,
          size: .010,
          stretch: 5,
          sun: (0, 1),
          alpha: .8,
          where: _beforeDawn,
        ),
      ] else ...[
        washSky(
          'sky',
          air,
          const [
            (0, 0x2a1a52), (.26, 0x4c2261), (.46, 0x8b2f67), (.62, 0xcd4a5e),
            (.74, 0xf57a50), (.84, 0xffb060), (.93, 0xffdb8c), (1, 0xffe7a6), //
          ],
          seed: 5,
          stroke: 0xffd0b0,
          strokeAlpha: .05,
        ),
        washSky(
          'late',
          air,
          const [
            (0, 0x170f3c), (.30, 0x2e1a56), (.52, 0x5a2766), (.68, 0x98385f),
            (.80, 0xd85c50), (.90, 0xf79a5e), (1, 0xffc27c), //
          ],
          seed: 6,
          stroke: 0xffc0a8,
          strokeAlpha: .045,
        ),
        starSheet('stars', box(0, -60, 540, 480), seed: 23, count: 170),
        cloudBank(
          'cloud',
          box(-80, 300, 760, 360),
          seed: 71,
          light: 0xffcf86,
          mid: 0xee7460,
          shade: 0x8c3466,
          cover: .56,
          size: .0095,
          stretch: 4.6,
          sun: (.2, 1),
          alpha: .86,
          where: _overCity,
        ),
      ],
      _city(),
      bake('table', box(-10, 0, 560, 260), _table, 2.2),
      bake(
        'lamp',
        box(-40, -4, 80, 130),
        () => fanoos(
          rim: 0x2a1024,
          glass: const [0x1b7a86, 0xffbf4a, 0xc8322e, 0xffbf4a, 0x1b7a86],
        ),
        4,
      ),
      bake(
        'under lamp',
        box(20, 50, 196, 84),
        () => _shadow(118, 92, 130, 24, .5, 7),
      ),
      bake('bowl', box(-130, -90, 260, 190), _bowl, 2.6),
      bake('glass', box(-50, -140, 100, 160), _glass, 2.8),
      bake('few', box(-60, -40, 120, 80), () {
        _date(-16, 4, .98, -.32, 3);
        _date(22, 8, .92, .42, 8);
      }, 2.6),
    ]);
  }

  /// The soft shadow under something on the table.
  void _shadow(double x, double y, double w, double h, double a, double blur) =>
      c.drawOval(
        Rect.fromCenter(center: p(x, y), width: w, height: h),
        brush(0x16040f, 0, a)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur),
      );

  /// The roofs in three rows, each darker than the one behind it.
  Future<void> _city() async {
    final [far, middle, near] = _dawn
        ? const [
            (0x4a679a, 0x35507f, 0xf4d9b8),
            (0x24386a, 0x15214a, 0xb9cbd6),
            (0x111b41, 0x090f2a, 0x7f97bd),
          ]
        : const [
            (0xe0705a, 0xb04a5e, 0xffdf9a),
            (0x8f2f55, 0x5a1d47, 0xffb873),
            (0x4c1840, 0x2b0f30, 0xf08a5a),
          ];
    await Future.wait([
      bake(
        'far',
        box(-10, 520, 560, 260),
        () => oldCity(
          4,
          652,
          wall: far.$1,
          dark: far.$2,
          rim: far.$3,
          z: .8,
          tall: .8,
          lit: _dawn ? .12 : .1,
          domes: const [(96, 62), (414, 50)],
          minarets: const [(142, 92), (52, 84), (452, 80)],
        ),
        2.2,
      ),
      bake(
        'middle',
        box(-10, 500, 560, 300),
        () => oldCity(
          8,
          700,
          wall: middle.$1,
          dark: middle.$2,
          rim: middle.$3,
          z: 1.05,
          lit: .30,
          lamps: _windows,
          domes: const [(236, 92)],
          minarets: const [(178, 148), (296, 132)],
        ),
        2.2,
      ),
      bake(
        'near',
        box(-10, 560, 560, 300),
        () => oldCity(
          15,
          742,
          wall: near.$1,
          dark: near.$2,
          rim: near.$3,
          z: 1.35,
          tall: .62,
          lit: .34,
          lamps: _windows,
        ),
        2.2,
      ),
    ]);
  }

  // ---- the table ------------------------------------------------------------

  void _table() {
    // The low wall we lean on.
    rect(
      -10,
      0,
      560,
      260,
      grad(
        0,
        0,
        0,
        60,
        _dawn ? [0x50618f, 0x26335f, 0x171f45] : [0xd9704f, 0x7c2a4a, 0x3f1636],
      ),
    );
    line(-10, 1, 550, 1, _dawn ? 0xd9e2e8 : 0xffd592, 2.2, .95);
    // The runner: woven bands that grow towards us.
    const red = 0x8b1d34,
        deep = 0x5d1230,
        gold0 = 0xe6ae55,
        cream = 0xf6deb0,
        teal = 0x1d5964;
    final cloth = Path()
      ..moveTo(34, 24)
      ..lineTo(506, 24)
      ..lineTo(570, 262)
      ..lineTo(-30, 262)
      ..close();
    path(cloth.shift(p(0, 5)), 0x180818, 0, .45);
    path(cloth, grad(0, 24, 0, 250, [blend(red, 0xf08a5a, .30), red, deep]));
    mask(cloth, () {
      double y = 27, z = .78;
      for (int j = 0; j < 9; j++) {
        final h = (j % 3 == 1 ? 30 : 15) * z;
        if (j % 3 == 1) {
          rect(-40, y, 620, h, teal, .92);
          for (int i = -14; i <= 14; i++) {
            place(270 + i * 33 * z, y + h / 2, z, 0, () {
              path('M 0 -13 L 14 0 L 0 13 L -14 0 Z', red);
              path('M 0 -13 L 14 0 L 0 13 L -14 0 Z', gold0, 1.5);
              path(star(7.5, 8, .6), cream);
              dot(0, 0, 2, red);
              path(
                'M 16.5 -13 L 21 -7 L 12 -7 Z M 16.5 13 L 21 7 L 12 7 Z',
                gold0,
              );
            });
          }
        } else {
          final up = j % 3 == 0;
          for (int i = -34; i <= 34; i++) {
            place(270 + i * 14 * z, y + h / 2, z, 0, () {
              path(
                up ? 'M -7 6 L 0 -6 L 7 6 Z' : 'M -7 -6 L 0 6 L 7 -6 Z',
                i.isEven ? gold0 : cream,
                0,
                .92,
              );
              dot(0, up ? 2.5 : -2.5, 1.5, red);
            });
          }
        }
        line(-40, y, 580, y, gold0, 1.6 * z);
        line(-40, y + h, 580, y + h, gold0, 1.6 * z);
        line(-40, y + h + 2.6 * z, 580, y + h + 2.6 * z, cream, .7 * z, .7);
        y += h + 6 * z;
        z *= 1.10;
      }
      // The weave itself.
      final r = Random(3);
      for (int i = 0; i < 1500; i++) {
        final x = r.nextDouble() * 580 - 20, yy = 24 + r.nextDouble() * 236;
        line(
          x,
          yy,
          x + 3 + r.nextDouble() * 9,
          yy,
          i.isEven ? 0x2a0818 : 0xffd9a8,
          .7,
          .16,
        );
      }
    });
    line(34, 24, -30, 262, gold0, 2.2);
    line(506, 24, 570, 262, gold0, 2.2);
  }

  /// One date: long, glossy, creased along its length.
  void _date(double x, double y, double z, double angle, int seed) {
    final r = Random(seed * 31 + 7);
    final amber = r.nextDouble();
    final base = blend(0x3a1212, 0x8c3f1a, amber),
        lit = blend(0x9c4a24, 0xe39a48, amber),
        deep = blend(0x1a070c, 0x4a1a10, amber);
    place(x, y, z, angle, () {
      const body =
          'M -21 0 C -22 -8 -11 -11 1 -10.5 C 13 -10 21 -6 21.5 0 C 21.5 7 12 11 0 11 C -12 11 -20 7.5 -21 0 Z';
      group(() {
        c.translate(1.5, 5);
        path(body, 0x1a0512, 0, .42);
      });
      path(body, grad(-4, -11, 3, 12, [lit, base, deep]));
      mask(d(body), () {
        for (int i = 0; i < 9; i++) {
          final v = -9.0 + i * 2.35 + r.nextDouble();
          final w = Path()
            ..moveTo(-20, v * .35)
            ..cubicTo(
              -9,
              v * 1.05 + r.nextDouble() * 2 - 1,
              5,
              v * 1.1 + r.nextDouble() * 2.4 - 1.2,
              20,
              v * .30,
            );
          path(w, deep, 1.15, .62);
          path(w.shift(p(0, -1)), blend(lit, 0xffe2a8, .35), .6, .55);
        }
        path('M -15 -5 Q -4 -10.5 11 -7.2 Q -2 -7.4 -15 -5', 0xfff0cf, 0, .85);
        path('M -9 -2.4 Q 2 -5.4 13 -3.2', 0xffd99a, 1.5, .5);
        path('M -13 8.6 Q 1 12 14 7.4', blend(lit, 0xffb070, .5), 1.4, .5);
      });
      path(body, deep, .7, .8);
      oval(-20.6, -.2, 2.5, 4.4, 0xc98f4a);
      oval(-21.2, -.2, 1.2, 2.4, 0x5a3218);
    });
  }

  void _bowl() {
    // Shadow, inside, the heap, then the glazed front.
    _shadow(8, 64, 236, 40, .55, 9);
    oval(0, 0, 116, 25, grad(0, -25, 0, 25, [0x123f4c, 0x2c7a80]));
    final r = Random(17);
    void row(int n, double half, double y, double z, int seed) {
      for (int i = 0; i < n; i++) {
        final f = n == 1 ? .5 : i / (n - 1);
        _date(
          mix(-half, half, f) + r.nextDouble() * 5 - 2.5,
          y + 9 * pow((f - .5) * 2, 2) + r.nextDouble() * 4 - 2,
          z * (.95 + r.nextDouble() * .12),
          (f - .5) * 1.1 + (r.nextDouble() - .5) * .75,
          seed + i,
        );
      }
    }

    row(5, 78, -17, .94, 1);
    row(4, 54, -32, .94, 20);
    row(2, 21, -47, .93, 40);
    row(6, 90, -2, 1.0, 50);
    row(5, 66, 11, 1.02, 70);
    // Leaves tucked behind the rim.
    for (final (x, y, a, l) in const [
      (-96.0, -6.0, -1.1, 40.0),
      (-84.0, -14.0, -.55, 44.0),
      (98.0, -8.0, 1.05, 42.0),
    ]) {
      _mint(x, y, l, a);
    }
    const front =
        'M -116 0 C -112 34 -72 58 -34 64 L -34 72 L 34 72 L 34 64 C 72 58 112 34 116 0 C 100 18 52 26 0 26 C -52 26 -100 18 -116 0 Z';
    path(
      front,
      grad(-116, 0, 116, 0, [0xbfd8d2, 0xfffbef, 0xeaf2ea, 0x9fbfc4, 0x5f8a9a]),
    );
    mask(d(front), () {
      // A band of leaves and stars in cobalt, turquoise and red.
      path('M -116 4 C -98 24 -52 33 0 33 C 52 33 98 24 116 4', 0x1c4f8f, 2.4);
      path(
        'M -104 26 C -84 46 -44 54 0 54 C 44 54 84 46 104 26',
        0x1c4f8f,
        2.0,
      );
      for (int i = -6; i <= 6; i++) {
        final f = i / 6.6,
            x = 104 * sin(f * 1.25),
            y = 44 - 29 * f * f,
            sq = cos(f * 1.2);
        group(() {
          c.translate(x, y);
          c.scale(max(.25, sq), 1);
          if (i.isEven) {
            path(star(8.5, 8, .55), 0x1c4f8f);
            dot(0, 0, 3.2, 0xd8432f);
          } else {
            path('M 0 9 C -8 4 -6 -4 0 -9 C 6 -4 8 4 0 9', 0x1f9a96);
            line(0, 7, 0, -6, 0xeafaf2, .9);
          }
        });
      }
      path('M -116 0 C -112 34 -72 58 -34 64', 0xffffff, 5, .35);
    });
    path('M -116 0 C -100 18 -52 26 0 26 C 52 26 100 18 116 0', 0xe9b45c, 3.4);
    path(
      'M -116 0 C -100 18 -52 26 0 26 C 52 26 100 18 116 0',
      0xfff3cf,
      1.1,
      .9,
    );
    path(
      Path()..addArc(
        Rect.fromCenter(center: Offset.zero, width: 232, height: 50),
        .12,
        pi - .24,
      ),
      0xe9b45c,
      1.3,
      .55,
    );
    path('M -34 72 Q 0 80 34 72', 0x4d7384, 2);
    path('M -74 40 Q -60 52 -40 58', 0xffffff, 3.4, .7);
  }

  void _mint(double x, double y, double l, double a) {
    place(x, y, l / 40, a, () {
      const blade = 'M 0 0 C -13 -10 -12 -28 0 -40 C 12 -28 13 -10 0 0 Z';
      path(blade, grad(-10, 0, 10, 0, [0x7fbb5a, 0x3f8a4e, 0x1f5a40]));
      path(
        'M 0 0 L 0 -36 M 0 -8 L -8 -15 M 0 -8 L 8 -15 M 0 -17 L -8 -24 M 0 -17 L 8 -24 M 0 -26 L -5 -31 M 0 -26 L 5 -31',
        0xd6e9a0,
        .9,
        .75,
      );
      path(blade, 0x173f30, .7, .8);
    });
  }

  void _glass() {
    _shadow(7, 4, 84, 20, .5, 6);
    const shape = 'M -33 -122 L -25 -4 Q -23 6 0 6 Q 23 6 25 -4 L 33 -122 Z';
    path(shape, 0xfff1d8, 0, .12);
    mask(d(shape), () {
      // Water turns the evening upside down.
      rect(
        -34,
        -98,
        68,
        104,
        _dawn
            ? grad(0, -98, 0, 4, [0xf3d3b2, 0x8fb4c4, 0x2f5488, 0x152a5c])
            : grad(0, -98, 0, 4, [0xffdc92, 0xf5895a, 0xa03a63, 0x4a1c52]),
        .82,
      );
      rect(-34, -98, 13, 104, 0x1b0d2e, .20);
      rect(19, -98, 15, 104, 0x1b0d2e, .26);
      path(
        'M -14 -98 Q -9 -50 -12 4 L -4 4 Q -1 -50 -5 -98 Z',
        0xfffdf0,
        0,
        .28,
      );
      oval(0, 0, 25, 6, 0xffe2a8, 0, .5);
      oval(0, -98, 31, 6.4, _dawn ? 0xdbeaf0 : 0xffe9bf, 0, .85);
      oval(0, -98, 31, 6.4, 0xffffff, 1.2, .9);
      for (final (y, w) in const [(-82.0, 1.8), (-20.0, 1.5), (-14.0, .9)]) {
        oval(0, y, 31 + (y + 82) * -.07, 6, 0xecb95f, w, .95);
      }
      for (int i = -4; i <= 4; i++) {
        place(
          i * 7.4,
          -48 + 1.2 * i.abs(),
          1,
          0,
          () => path('M 0 -8 Q 5 -2 0 6 Q -5 -2 0 -8', 0xecb95f, 1, .85),
        );
      }
    });
    path('M -28 -116 L -21.5 -18', 0xffffff, 3.4, .72);
    path('M 27 -112 L 22 -40', 0xffffff, 1.5, .55);
    path(shape, 0xfff2da, 1.2, .75);
    oval(0, -122, 33, 7, 0xffffff, 1.5, .9);
    path('M -33 -122 Q 0 -108 33 -122', 0xecb95f, 1.4, .9);
  }

  // ---- the film ---------------------------------------------------------------

  @override
  void paintWorld() {
    final down = _down, n = _night;
    group(() {
      c.translate(0, down * .5);
      layer('sky');
      if (!_dawn) layer('late', n);
      stars('stars', _dawn ? .25 + .75 * n : .9 * n);
    });
    if (_dawn) {
      twinkle(box(10, 20, 520, 380), 8, 14, n);
      // The last thin moon, lit from below on the left, where the sun will rise.
      final mx = 458.0, my = 512 + down * .5 - 26 * life;
      dot(mx, my, 110, radial(mx, my, 110, [0xfff2d0, 0xfff2d0], [.26, 0]));
      place(mx, my, 1, 0, () => path(_lastMoon, 0xfffbe8));
      final y = 640 + down * .8, q = .35 + .65 * (1 - n);
      dot(
        200,
        y,
        420,
        radial(
          200,
          y,
          420,
          [0xfff4d6, 0xffdcb0, 0xffdcb0],
          [.62 * q, .20 * q, 0],
        ),
      );
    } else {
      // The sun goes down behind the city while the ayah is recited.
      final sy = 556 + 112 * e(0, duration * .92) + down * .72;
      dot(
        372,
        sy,
        340,
        radial(
          372,
          sy,
          340,
          [0xffe9a0, 0xffb25e, 0xff8a54],
          [.80 - .35 * n, .24, 0],
        ),
      );
      dot(372, sy, 34, radial(372, sy, 34, [0xfffbd8, 0xffef9e, 0xffd070]));
    }
    group(() {
      c.translate(t * 1.2 - 14, down * .6);
      layer('cloud', _dawn ? .9 : 1 - .35 * n);
    });
    farBirds(
      140 + t * 5,
      486 + down * .6 + under(537),
      k: _dawn ? 0x1c2a58 : 0x4d1a44,
      a: .75,
      away: away,
    );
    group(() {
      c.translate(0, down * .78);
      layer('far');
    });
    // Evening air between the roofs.
    rect(
      0,
      600 + down * .8,
      540,
      150,
      _dawn
          ? grad(
              0,
              600 + down * .8,
              0,
              750 + down * .8,
              [0xc9d6d8, 0xe9c9ae],
              null,
              [0, .30],
            )
          : grad(
              0,
              600 + down * .8,
              0,
              750 + down * .8,
              [0xffc988, 0xff9a6a],
              null,
              [0, .34],
            ),
    );
    group(() {
      c.translate(0, down * .88);
      layer('middle');
      layer('near');
      for (final (i, w) in _windows.indexed) {
        final on = _dawn ? 1.0 : clamp(n * 1.7 - (i * 7 % 23) / 23 * .8);
        if (on <= 0) continue;
        final q = on * (.72 + .28 * sin(t * 1.1 + i));
        dot(
          w.dx,
          w.dy,
          11,
          radial(w.dx, w.dy, 11, [0xffc05a, 0xff8a3a], [.55 * q, 0]),
        );
      }
    });
    group(() {
      c.translate(0, 736 + down);
      layer('table');
      // The lamp's light on the cloth.
      final lit = _dawn ? .9 : .35 + .65 * n;
      oval(
        104,
        92,
        330,
        120,
        radial(
          104,
          92,
          330,
          [0xffbf6a, 0xff9a4e, 0xff9a4e],
          [(.46 + .03 * sin(t * 3.1)) * lit, .16 * lit, 0],
        ),
      );
      layer('under lamp');
      place(104, 88 - 119 * 1.62, 1.62, 0, () {
        layer('lamp');
        lanternLight(lit, .4);
      });
      place(432, 116, 1.02, 0, () => layer('glass'));
      place(278, 88, 1, 0, () => layer('bowl'));
      place(418, 182, 1.12, 0, () => layer('few'));
      // Small light on the water.
      final v = .5 + .5 * sin(t * 1.4);
      oval(
        428 + 3 * sin(t * .8),
        116 - 98 * 1.02,
        13 + 4 * v,
        2.2,
        0xffffff,
        0,
        .35 + .4 * v,
      );
      // Warm edges from the lamp.
      dot(
        214,
        78,
        90,
        radial(214, 78, 90, [0xffc070, 0xffa050], [.30 * lit, 0]),
      );
    });
  }
}
