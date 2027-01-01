import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/film.dart';
import '../../engine/land.dart';
import '../../engine/noise.dart';
import '../../engine/plants.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/sky.dart';
import '../../engine/water.dart';
import '../card_page.dart';

/// The fasts: a great moon over still water, almond trees in flower. The
/// moon follows the card: full for the white days, thin for a new month.
class FastsPage extends CardPage {
  FastsPage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0x89b4b1,
          gleam: 0xf8f4d9,
          ink: 0xf7fbec,
          accent: 0xffdaab,
          sheet: [0x114952, 0x08343e, 0x05192c],
          night: true,
        ),
      );

  /// How much of the moon is lit, card by card.
  static const _phases = {
    '13': .74, // Ashura, the tenth night
    '14': .14, // Muharram begins
    '15': .42, // the sacred months
    '16': .54, // Mondays and Thursdays
    '17': 1.0, // the white days
    '28': .30, // six days of Shawwal
    '29': .86, // Sha'ban, waning
  };
  late final double _phase = _phases[text.entry.id] ?? 1;

  static const _shade = 0x04102a;

  @override
  WordInk get words => const WordInk(
    ink: 0xf8f6ea,
    lit: 0xffdc9c,
    glow: 0xffd08a,
    glowAlpha: .24,
    second: 0xf0f6f5,
    shadow: 16,
    shadowColor: _shade,
  );
  @override
  CardInk get cover => const CardInk(
    ink: 0xfaf6e8,
    second: 0xd6e5e8,
    accent: 0xffd9a0,
    shadow: _shade,
  );
  @override
  (double, double) get coverRoom => (54, 410);
  @override
  (double, double) get ayahRoom => (46, 566);
  @override
  (double, double) get letterRoom => (58, 534);
  @override
  double get coverSize => 122;
  @override
  double get largest => 62;

  @override
  FilmNature get nature => around(NatureSound.shore);

  double get _down => mix(mix(0, 150, rise), 116, back);

  /// Where the water begins, and the moon's radius and place.
  static const _waterline = 716.0, _moon = 82.0, _moonX = 278.0;

  /// The lit windows of the mosque across the water.
  final _lamps = <Offset>[];

  static double _low(double x, double y) =>
      smooth(440, 540, y) * (1 - smooth(620, 676, y));

  @override
  Future<void> prepareWorld() async {
    _lamps.clear();
    await Future.wait([
      washSky(
        'sky',
        box(-10, -200, 560, 960),
        [
          (0, 0x040a28),
          (.30, 0x0a1d4c),
          (.55, 0x17427a),
          (.74, 0x3a7596),
          (.86, 0x79a5a9),
          (.94, 0xc9bda6),
          (1, 0xe9b89a),
        ],
        seed: 26,
        stroke: 0xcfe8ff,
        strokeAlpha: .04,
      ),
      starSheet('stars', box(0, -120, 540, 760), seed: 58, count: 420),
      cloudBank(
        'cloud',
        box(-80, 420, 760, 260),
        seed: 36,
        light: 0xf4dcc6,
        mid: 0x7c9fb8,
        shade: 0x2c5482,
        cover: .565,
        size: .010,
        stretch: 5,
        sun: (0, -1),
        alpha: .62,
        where: _low,
      ),
      moonDisc('moon', _moon, seed: 11),
      mountains(
        'far',
        box(-10, 600, 560, 130),
        seed: 21,
        top: 668,
        peaks: const [Peak(90, 30, 120), Peak(450, 22, 110)],
        light: 0x7e9fb0,
        mid: 0x4a7190,
        shade: 0x2c5078,
        haze: 0x9fb6b4,
        rough: 14,
        sun: 1,
        hazeFrom: 10,
        hazeTo: 60,
      ),
      bake('shore', box(-10, 560, 560, 170), _shore, 2.2),
      layWater(
        'lake',
        300,
        [
          (0, 0xb9b8a6),
          (.05, 0x7fa3aa),
          (.18, 0x3a7492),
          (.45, 0x164a78),
          (.75, 0x0a2c58),
          (1, 0x061d42),
        ],
        light: 0xcfe9ee,
        dark: 0x05193c,
        seed: 63,
        calm: .8,
      ),
      bake('boughs', box(-60, 560, 660, 460), _boughs, 2.2),
      bake('spray', box(-60, -60, 300, 300), _spray, 2.2),
    ]);
  }

  void _shore() {
    final r = Random(31);
    // Woods along the water, a small mosque among them.
    void hill(double y, double amp, int k, int seed) {
      final f = Path()..moveTo(-10, 730);
      for (double x = -10; x <= 550; x += 3) {
        f.lineTo(
          x,
          y -
              amp * exp(-pow((x - 130) / 130, 2)) -
              amp * .8 * exp(-pow((x - 470) / 100, 2)) +
              2 * sin(x * .07 + seed),
        );
      }
      f
        ..lineTo(550, 730)
        ..close();
      path(f, k);
    }

    hill(706, 34, 0x2a4f70, 1);
    for (int i = 0; i < 70; i++) {
      final x = r.nextDouble() * 560 - 10;
      final y =
          710 -
          30 * exp(-pow((x - 130) / 130, 2)) -
          25 * exp(-pow((x - 470) / 100, 2)) +
          r.nextDouble() * 6;
      if (i % 3 == 0) {
        cypress(
          x,
          y,
          26 + r.nextDouble() * 26,
          dark: 0x12304e,
          mid: 0x26506c,
          hi: 0x7fa7ae,
          seed: i,
          side: 1,
        );
      } else {
        roundTree(
          x,
          y,
          22 + r.nextDouble() * 16,
          dark: 0x163654,
          mid: 0x2b5672,
          hi: 0x6f9aa6,
          seed: i,
          wide: 1.1,
          side: 1,
        );
      }
    }
    // The mosque: one dome, one minaret, warm windows.
    rect(388, 686, 74, 34, grad(388, 0, 462, 0, [0x5c7a92, 0x34567a]));
    line(386, 686, 464, 686, 0xf4dcb4, 1.4, .9);
    path(
      'M 404 686 C 398 666 416 660 425 652 C 434 660 452 666 446 686 Z',
      grad(400, 0, 450, 0, [0x9ab4bc, 0x3e6688]),
    );
    line(425, 652, 425, 642, 0xf4dcb4, 1.3);
    crescent(425, 639.5, 2.7, 0xf4dcb4, 1.1);
    rect(470, 628, 9, 92, grad(470, 0, 479, 0, [0x9ab4bc, 0x34567a]));
    rect(467, 650, 15, 3, 0xf4dcb4, .9);
    path('M 469 628 Q 470 618 474.5 611 Q 479 618 480 628 Z', 0x6d8ea2);
    for (final x in const [398.0, 412.0, 426.0, 440.0, 453.0]) {
      path(
        Path()
          ..moveTo(x - 3.4, 713)
          ..lineTo(x - 3.4, 700)
          ..quadraticBezierTo(x - 3.4, 696, x, 694)
          ..quadraticBezierTo(x + 3.4, 696, x + 3.4, 700)
          ..lineTo(x + 3.4, 713)
          ..close(),
        0xffd48a,
      );
      _lamps.add(p(x, 703));
    }
    _lamps.add(p(474.5, 640));
    rect(472.8, 636, 3.4, 8, 0xffd48a);
    for (int i = 0; i < 16; i++) {
      final x = i < 8 ? -4 + i * 26.0 : 330 + (i - 8) * 30.0;
      roundTree(
        x,
        722,
        20 + r.nextDouble() * 14,
        dark: 0x0e2643,
        mid: 0x1e4460,
        hi: 0x5f8d9c,
        seed: 90 + i,
        wide: 1.3,
        side: 1,
      );
    }
    rect(-10, 715, 560, 3, 0x0c2440);
    line(-10, 717.6, 550, 717.6, 0xe9d9bd, .9, .55);
  }

  static const _wood = [
    'M -40 1000 C 0 930 30 900 74 868 C 120 834 176 830 238 846',
    'M 62 876 C 74 840 70 806 98 772',
    'M 128 842 C 150 812 176 796 214 786',
    'M 580 1010 C 552 950 520 920 470 896 C 430 878 396 880 352 892',
    'M 520 922 C 512 884 520 846 498 806',
    'M 462 894 C 446 862 420 848 396 838',
  ];

  static const _petals = [0xc97f9f, 0xf3dfe9, 0xffffff];

  /// A closed bud on a short stalk.
  void _bud(double x, double y, double r, double angle) {
    const cup = 0x5b3148;
    place(x, y, r / 8, angle, () {
      line(0, 4, 0, 10, cup, 1.4);
      path(
        'M 0 5 C -8 2 -6 -7 0 -11 C 6 -7 8 2 0 5 Z',
        grad(-5, 0, 5, 0, const [0xfff0f2, 0xe9a2b8]),
      );
      path('M -4 5 Q -5 0 -2.6 -2 L 0 2 L 2.6 -2 Q 5 0 4 5 Q 0 8 -4 5', cup);
    });
  }

  void _boughs() {
    final r = Random(87);
    final all = <(Offset, double)>[];
    for (final (i, w) in _wood.indexed) {
      all.addAll(
        bough(
          w,
          i % 3 == 0 ? 15 : 6.5,
          1.6,
          dark: 0x0d1734,
          mid: 0x3a3352,
          hi: 0xa8a6bc,
        ),
      );
    }
    for (final (q, a) in all) {
      if (q.dy > 965) continue;
      if (r.nextInt(3) == 0) {
        blade(
          q.dx,
          q.dy,
          14 + r.nextDouble() * 12,
          a + pi / 2 + (r.nextBool() ? 1 : -1) * (.5 + r.nextDouble()),
          dark: 0x164050,
          hi: 0x7fb0a0,
        );
      }
      final n = r.nextInt(3);
      for (int j = 0; j < n; j++) {
        final x = q.dx + (r.nextDouble() - .5) * 34,
            y = q.dy + (r.nextDouble() - .55) * 32;
        line(q.dx, q.dy, x, y, 0x2a2442, 1.3);
        if (r.nextInt(5) == 0) {
          _bud(x, y, 5 + r.nextDouble() * 3, r.nextDouble() * 1.6 - .8);
        } else {
          blossom(
            x,
            y,
            6.5 + pow(r.nextDouble(), 1.6) * 13,
            r.nextDouble() * tau,
            turn: .5 + r.nextDouble() * .38,
            k: _petals,
            heart: 0x9a3560,
          );
        }
      }
    }
  }

  void _spray() {
    final r = Random(19);
    final all = <(Offset, double)>[];
    for (final (i, w) in const [
      'M -50 40 C 0 26 50 16 104 -10',
      'M -50 74 C -26 62 -8 46 6 22',
      'M 14 18 C 50 28 84 24 118 8',
    ].indexed) {
      all.addAll(
        bough(
          w,
          i == 0 ? 10 : 5,
          1.4,
          dark: 0x0a1230,
          mid: 0x332c4c,
          hi: 0x9d9bb4,
        ),
      );
    }
    for (final (q, a) in all) {
      if (r.nextInt(3) == 0) {
        blade(
          q.dx,
          q.dy,
          13 + r.nextDouble() * 10,
          a + pi / 2 + (r.nextBool() ? 1 : -1),
          dark: 0x164050,
          hi: 0x7fb0a0,
        );
      }
      for (int j = 0; j < r.nextInt(3); j++) {
        final x = q.dx + (r.nextDouble() - .5) * 28,
            y = q.dy + (r.nextDouble() - .5) * 28;
        blossom(
          x,
          y,
          6 + pow(r.nextDouble(), 1.5) * 11,
          r.nextDouble() * tau,
          turn: .5 + r.nextDouble() * .38,
          k: _petals,
          heart: 0x9a3560,
        );
      }
    }
  }

  @override
  void paintWorld() {
    final down = _down;
    group(() {
      c.translate(0, down * .45);
      layer('sky');
      stars('stars', .75);
    });
    twinkle(box(10, 14, 520, 460), 14, 15, .8);
    // The moon climbs a little while the ayah is recited.
    final my = 556 + down * .84 - 24 * out(life), full = mix(.55, 1, _phase);
    dot(
      _moonX,
      my,
      360,
      radial(
        _moonX,
        my,
        360,
        [0xfff3d2, 0xbfe0ee, 0x9fd0ea],
        [.50 * full, .14 * full, 0],
      ),
    );
    phasedMoon('moon', _moonX, my, _moon, _phase, left: text.entry.id == '29');
    group(() {
      c.translate(t * 1.5 - 20, down * .7);
      layer('cloud');
    });
    group(() {
      c.translate(0, down * .9);
      layer('far');
    });
    final w = _waterline + down * .96;
    water('lake', w);
    mirrored('shore', foot: 718, y: w, a: .62, rows: 50, squash: .85);
    dot(
      _moonX,
      w + 70,
      230,
      radial(_moonX, w + 70, 230, [0xfff3cf, 0xd8eef2], [.34 * full, 0]),
    );
    lightPath(
      _moonX,
      w,
      250,
      0xfff9e2,
      a: 1.5 * full,
      narrow: 24,
      wide: 60,
      count: 300,
    );
    group(() {
      c.translate(0, down * .96);
      layer('shore');
      for (final (i, l) in _lamps.indexed) {
        dot(
          l.dx,
          l.dy,
          14,
          radial(
            l.dx,
            l.dy,
            14,
            [0xffc868, 0xff9a40],
            [.5 + .08 * sin(t * .9 + i), 0],
          ),
        );
      }
    });
    // Mist lying on the far water.
    for (int i = 0; i < 4; i++) {
      final x = 70 + i * 140.0 + 14 * sin(t * .16 + i * 2),
          y = w + 8 + (i % 2) * 10;
      oval(x, y, 120, 12, radial(x, y, 120, [0xe6eef0, 0xe6eef0], [.26, 0]));
    }
    place(270, 1000, 1, .005 * sin(t * .7), () {
      c.translate(-270, -1000 + down * .62);
      layer('boughs');
    });
    place(-20, 60, 1, .010 * sin(t * .66 + 1), () {
      c.translate(20, -60);
      layer('spray');
    });
    // One petal lets go now and then.
    final q = Random(4);
    for (int i = 0; i < 5; i++) {
      final from = 3 + i * 4.6 + q.nextDouble() * 2, f = (t - from) / 7;
      final x0 = q.nextDouble() * 170 + (i.isEven ? 60 : 350),
          y0 = 800 + q.nextDouble() * 60 + down * .62;
      if (f <= 0 || f >= 1) continue;
      place(
        x0 + 26 * sin(f * 6 + i) + f * 26,
        y0 + f * 160,
        .42,
        f * 5 + i,
        () => path(
          'M 0 0 C -5 -4 -13 -10 -9 -17 C -7 -21 -2 -20 0 -17.5 C 2 -20 7 -21 9 -17 C 13 -10 5 -4 0 0 Z',
          0xfff0f4,
          0,
          min(1, 5 * f * (1 - f)),
        ),
      );
    }
  }
}
