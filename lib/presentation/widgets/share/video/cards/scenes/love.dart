import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/film.dart';
import '../../engine/noise.dart';
import '../../engine/plants.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/sky.dart';
import '../card_page.dart';

/// Love, and for parents: a window at night with a lamp and two glasses of
/// tea. Across the valley one other window is lit, and the sky turns to dawn.
class LovePage extends CardPage {
  LovePage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xa45c51,
          gleam: 0xffdea8,
          ink: 0xfff3ea,
          accent: 0xffc2a8,
          sheet: [0x4a2a55, 0x33204a, 0x1c1536],
          night: true,
        ),
      );

  static const _shade = 0x1a1038;

  @override
  WordInk get words => const WordInk(
    ink: 0xfff4ea,
    lit: 0xffd08a,
    glow: 0xffb070,
    glowAlpha: .28,
    second: 0xf3dfe0,
    shadow: 18,
    shadowColor: _shade,
  );
  @override
  CardInk get cover => const CardInk(
    ink: 0xfff5e8,
    second: 0xf1dde0,
    accent: 0xffcf9c,
    shadow: _shade,
  );
  @override
  (double, double) get coverRoom => (128, 470);
  @override
  (double, double) get ayahRoom => (70, 612);
  @override
  (double, double) get letterRoom => (70, 600);
  @override
  double get coverSize => 122;
  @override
  double get coverWide => 414;

  @override
  FilmNature get nature => around(NatureSound.pour);

  /// We come closer to the window until its frame is out of sight.
  double get _near => mix(mix(0, 1, rise), .86, back);
  double get _dawn => e(2.5, duration * .96);
  static const _board = 742.0;

  static double _low(double x, double y) =>
      smooth(390, 510, y) * (1 - smooth(610, 672, y));

  /// The soft shadow under something on the sill.
  void _shadow(double x, double y, double w, double h, double a, double blur) =>
      c.drawOval(
        Rect.fromCenter(center: p(x, y), width: w, height: h),
        brush(0x12081c, 0, a)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur),
      );

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      washSky(
        'night',
        box(-10, -60, 560, 860),
        [
          (0, 0x0c0d2e),
          (.30, 0x1b1a4a),
          (.55, 0x3a2b66),
          (.74, 0x6d4279),
          (.88, 0xa8607f),
          (1, 0xd98a84),
        ],
        seed: 67,
        stroke: 0xe0c8ff,
        strokeAlpha: .035,
      ),
      washSky(
        'dawn',
        box(-10, -60, 560, 860),
        [
          (0, 0x1f2255),
          (.30, 0x3c3169),
          (.54, 0x64427c),
          (.67, 0x935680),
          (.76, 0xd4747e),
          (.84, 0xfaa27b),
          (.92, 0xffcf92),
          (1, 0xffe6b0),
        ],
        seed: 68,
        stroke: 0xffd9d0,
        strokeAlpha: .045,
      ),
      starSheet('stars', box(0, 0, 540, 640), seed: 91, count: 330),
      cloudBank(
        'cloud',
        box(-80, 360, 760, 330),
        seed: 57,
        light: 0xffc9a4,
        mid: 0xc0708c,
        shade: 0x5a3a72,
        cover: .56,
        size: .0095,
        stretch: 4.6,
        sun: (.1, 1),
        alpha: .85,
        where: _low,
      ),
      bake('valley', box(-10, 540, 560, 260), _valley, 2.2),
      bake('frame', box(-90, -90, 720, 940), _frame, 1.9),
      bake('sill', box(-90, 0, 720, 320), _sill, 1.9),
      bake('pot', box(-90, -120, 190, 150), _pot, 2.2),
      bake('lamp', box(-70, -160, 140, 180), _lamp, 2.6),
      bake('tray', box(-110, -110, 220, 150), _tray, 2.6),
      bake('leaves', box(-90, -570, 200, 560), _leaves, 2.4),
      bake('bud', box(-15, -15, 30, 30), () => _petals(0), 3),
      bake('flower', box(-15, -15, 30, 30), () => _petals(1), 3),
    ]);
  }

  void _valley() {
    void ridge(double y0, double amp, double f0, double ph, List<int> k) {
      final f = Path()..moveTo(-10, 810);
      for (double x = -10; x <= 550; x += 3) {
        f.lineTo(x, y0 - amp * sin(x * f0 + ph) + 2.4 * sin(x * .06 + ph));
      }
      f
        ..lineTo(550, 810)
        ..close();
      path(f, grad(0, y0 - amp, 0, y0 + 90, k));
    }

    ridge(640, 20, .013, .6, [0x7a4a7c, 0xb8708a]);
    ridge(668, 18, .010, 2.4, [0x4f3568, 0x85507c]);
    // The other house, small and lit.
    final r = Random(5);
    for (final (i, x) in const [352.0, 366.0, 380.0, 432.0, 446.0].indexed) {
      cypress(
        x,
        668,
        34 + (i % 3) * 9,
        dark: 0x241c46,
        mid: 0x3f2f62,
        hi: 0x8a5a86,
        seed: i,
        side: 1,
      );
    }
    rect(386, 640, 34, 28, grad(386, 0, 420, 0, [0x4a3466, 0x7a4c78]));
    rect(394, 628, 18, 13, grad(394, 0, 412, 0, [0x4a3466, 0x7a4c78]));
    line(385, 640, 421, 640, 0xe8a48c, 1.1, .9);
    line(393, 628, 413, 628, 0xe8a48c, 1, .9);
    rect(399, 647, 7, 11, 0xffd88c);
    line(402.5, 647, 402.5, 658, 0x7a4c40, 1);
    rect(401, 632, 3.6, 5, 0xffc873);
    ridge(700, 12, .012, 4.4, [0x35274f, 0x5a3a68]);
    for (int i = 0; i < 44; i++) {
      final x = r.nextDouble() * 560 - 10, y = 702 - 12 * sin(x * .012 + 4.4);
      roundTree(
        x,
        y + 6,
        17 + r.nextDouble() * 15,
        dark: 0x1f183c,
        mid: 0x3a2a58,
        hi: 0x7a4f7e,
        seed: i,
        wide: 1.25,
        side: 1,
      );
    }
  }

  Path _arch(double grow) => Path()
    ..moveTo(24 - grow, _board + 40)
    ..lineTo(24 - grow, 236)
    ..cubicTo(24 - grow, 120, 150, 62 - grow, 270, 26 - grow * 1.25)
    ..cubicTo(390, 62 - grow, 516 + grow, 120, 516 + grow, 236)
    ..lineTo(516 + grow, _board + 40)
    ..close();

  void _frame() {
    final wall = Path()..addRect(box(-90, -90, 720, 940));
    final hole = _arch(0);
    // Plaster, darker than the night outside.
    path(
      Path.combine(PathOperation.difference, wall, hole),
      grad(0, -90, 0, 850, [0x2a1836, 0x3a1f40, 0x4c2a42]),
    );
    final r = Random(33);
    // Carved ground of the spandrels.
    mask(Path.combine(PathOperation.difference, wall, _arch(17)), () {
      for (int j = -2; j < 24; j++) {
        for (int i = -3; i < 18; i++) {
          final x = i * 38.0 + (j.isOdd ? 19 : 0), y = j * 33.0 - 60;
          place(x, y, 1, 0, () {
            path(star(17, 8, .74), 0x7a4450, 1.5, .9);
            path(star(9, 8, .62), 0xa8645a, 0, .55);
            dot(0, 0, 2, 0x2a1836);
            path('M 19 -8 L 23 0 L 19 8 L 15 0 Z', 0x7a4450, 1, .9);
          });
        }
      }
      for (int i = 0; i < 240; i++) {
        line(
          r.nextDouble() * 720 - 90,
          r.nextDouble() * 900 - 90,
          r.nextDouble() * 720 - 90,
          r.nextDouble() * 900 - 90,
          0x1c0f28,
          .4,
          .05,
        );
      }
    });
    // Three mouldings round the opening.
    final band = Path.combine(PathOperation.difference, _arch(17), hole);
    path(band, grad(0, 0, 540, 0, [0x5d3140, 0x8f5348, 0x5d3140]));
    path(_arch(17), 0xe0a070, 2.2);
    path(_arch(12), 0x3a1c30, 1.4);
    path(_arch(4), 0xb87456, 1.2, .9);
    path(hole, 0xffcf96, 2.0, .9);
    for (final m in _arch(8.4).computeMetrics()) {
      for (double l = 6; l < m.length; l += 13) {
        final q = m.getTangentForOffset(l)!.position;
        dot(q.dx, q.dy, 2.3, 0xe8b07a);
        dot(q.dx - .6, q.dy - .7, .9, 0xfff0cf);
      }
    }
  }

  void _sill() {
    rect(-90, 0, 720, 320, grad(0, 0, 0, 300, [0xb0694a, 0x6a3a40, 0x331c34]));
    line(-90, 1.4, 630, 1.4, 0xffcf96, 2.8);
    // Boards.
    final r = Random(8);
    for (int j = 0; j < 4; j++) {
      final y = 22.0 + j * j * 10 + j * 22;
      line(-90, y, 630, y, 0x2c1628, 1.6 + j * .4, .75);
      line(-90, y + 2, 630, y + 2, 0xe09a68, .9, .45);
    }
    for (int i = 0; i < 520; i++) {
      final y = 4 + r.nextDouble() * 200, x = r.nextDouble() * 720 - 90;
      line(
        x,
        y,
        x + 14 + r.nextDouble() * 60,
        y + (r.nextDouble() - .5) * 1.4,
        i.isEven ? 0x2c1628 : 0xf0b080,
        .6 + r.nextDouble(),
        .10 + r.nextDouble() * .12,
      );
    }
  }

  void _pot() {
    _shadow(4, 24, 116, 20, .6, 6);
    path(
      'M -42 -44 C -50 -10 -34 16 -24 24 L 24 24 C 34 16 50 -10 42 -44 Z',
      grad(-44, 0, 44, 0, [0x1c5c78, 0x3f98a8, 0x1a4e6c, 0x123450]),
    );
    mask(
      d('M -42 -44 C -50 -10 -34 16 -24 24 L 24 24 C 34 16 50 -10 42 -44 Z'),
      () {
        for (int i = -3; i <= 3; i++) {
          place(i * 14.0, -14, 1 - .06 * i.abs(), 0, () {
            path(star(7.4, 8, .58), 0xf4e6c8);
            dot(0, 0, 2.3, 0xd8553c);
          });
        }
        line(-50, -28, 50, -28, 0xf4e6c8, 1.6, .9);
        line(-50, 0, 50, 0, 0xf4e6c8, 1.6, .9);
        path('M -34 -40 C -40 -14 -30 8 -22 18', 0xffffff, 4, .28);
      },
    );
    path(
      'M -46 -50 L 46 -50 L 44 -42 L -44 -42 Z',
      grad(-46, 0, 46, 0, [0x3f98a8, 0x8fd0d0, 0x1a4e6c]),
    );
    line(-46, -50, 46, -50, 0xffe9c0, 1.4);
  }

  static const _jasmine = [
    'M 0 -48 C 30 -96 66 -150 60 -230 C 56 -290 74 -330 66 -390 C 62 -430 72 -470 64 -520',
    'M 2 -48 C -14 -90 -8 -130 -30 -160',
    'M 34 -118 C 10 -150 14 -186 -8 -214',
    'M 60 -240 C 34 -262 30 -290 8 -306',
    'M 66 -350 C 44 -372 44 -396 26 -414',
  ];

  void _lamp() {
    _shadow(6, 4, 116, 20, .6, 6);
    final metal = grad(-46, 0, 46, 0, [
      0x5c2c16,
      0xd98f3a,
      0xffeaae,
      0xc27a30,
      0xf4c878,
      0x6a3418,
    ]);
    path(
      'M -40 4 Q -38 -6 -20 -10 Q -9 -14 -10 -26 L 10 -26 Q 9 -14 20 -10 Q 38 -6 40 4 Q 0 12 -40 4 Z',
      metal,
    );
    path('M -40 4 Q 0 12 40 4', 0xffeaae, 1.3);
    oval(0, -20, 11, 3, 0x7a4420, 1.2);
    path(
      'M -36 -50 C -36 -30 -18 -25 0 -25 C 18 -25 36 -30 36 -50 C 24 -58 -24 -58 -36 -50 Z',
      metal,
    );
    for (int i = -4; i <= 4; i++) {
      path('M ${i * 7.6} -52 Q ${i * 8.2} -38 ${i * 4.4} -27', 0x7a4420, 1, .7);
    }
    path('M -36 -50 C -24 -58 24 -58 36 -50', 0xffeaae, 1.2);
    rect(-13, -66, 26, 12, metal);
    line(-13, -66, 13, -66, 0xffeaae, 1.2);
    oval(26, -61, 5, 5, metal);
    // The glass.
    const glass =
        'M -12 -66 C -28 -84 -26 -104 -13 -118 L -11 -150 L 11 -150 L 13 -118 C 26 -104 28 -84 12 -66 Z';
    path(glass, 0xfff0d0, 0, .16);
    path(glass, 0xffe9c4, 1.3, .8);
    path('M -20 -88 C -20 -102 -12 -112 -8 -122 L -7 -144', 0xffffff, 2.2, .6);
    oval(0, -150, 11, 2.6, 0xffe9c4, 1.2, .9);
  }

  void _tray() {
    _shadow(4, 14, 214, 30, .55, 7);
    oval(
      0,
      4,
      98,
      17,
      grad(-98, 0, 98, 0, [0x7a4420, 0xe0a04c, 0xffeaae, 0xc27a30, 0x7a4420]),
    );
    oval(
      0,
      1.4,
      90,
      14,
      grad(-90, 0, 90, 0, [0xa86a30, 0xf4cc80, 0xffe6a8, 0xb87a3a]),
    );
    for (int i = 0; i < 26; i++) {
      final a = tau * i / 26;
      oval(80 * cos(a), 1.4 + 11.8 * sin(a), 2.6, 1.1, 0x7a4420, 0, .7);
    }
    for (final x in const [-38.0, 40.0]) {
      place(x, 2, 1, 0, () {
        oval(2, 2, 25, 6, 0x5c2c16, 0, .5);
        oval(0, 0, 25, 6, grad(-25, 0, 25, 0, [0xf6ead6, 0xffffff, 0xcbb8b4]));
        oval(0, 0, 18, 4, 0xc8482f, 1.1);
        const glass =
            'M -17 -64 C -16 -50 -10 -44 -10 -34 C -10 -24 -16 -18 -13 -5 Q 0 2 13 -5 C 16 -18 10 -24 10 -34 C 10 -44 16 -50 17 -64 Z';
        path(glass, 0xfff4e2, 0, .20);
        mask(d(glass), () {
          rect(
            -20,
            -54,
            40,
            56,
            grad(0, -54, 0, 2, [0xff9a34, 0xd2511c, 0x8a2412]),
          );
          path(
            'M -6 -54 C -6 -46 -3 -40 -3 -34 C -3 -24 -8 -18 -7 -4 L -1 -4 C -2 -18 2 -24 2 -34 C 2 -40 0 -46 1 -54 Z',
            0xffd07a,
            0,
            .55,
          );
          oval(0, -54, 16.4, 3.6, 0xffc56a);
          oval(0, -54, 16.4, 3.6, 0xfff0c4, .9);
          line(-18, -59, 18, -59, 0xe9b45c, 1.8);
        });
        path(glass, 0xffffff, 1.1, .75);
        path('M -13 -60 C -12 -50 -7 -44 -7 -36', 0xffffff, 2, .75);
        oval(0, -64, 17, 3.8, 0xffffff, 1.2, .9);
      });
    }
    // Sugar, and a leaf of mint.
    for (final (x, y) in const [(0.0, 4.0), (8.0, 7.0)]) {
      rect(x - 4, y - 7, 8, 7, 0xffffff);
      rect(x + 4, y - 7, 2.4, 7, 0xd8c4c4);
    }
    blade(-8, 8, 19, -1.2, dark: 0x2f6a40, hi: 0x9ccc6a, wide: 1.4);
    blade(-9, 8, 15, -2.0, dark: 0x2f6a40, hi: 0x9ccc6a, wide: 1.4);
  }

  /// Strokes in one another, each as wide and as faint as a soft edge needs:
  /// a blur that moves costs far more.
  static const _soft = [
    (15.2, .031),
    (12.8, .045),
    (10.6, .081),
    (8.6, .124),
    (6.6, .159),
    (4.4, .160),
  ];

  void _steam(double x, double y, double phase) {
    for (int k = 0; k < 2; k++) {
      final f = Path();
      for (int i = 0; i <= 18; i++) {
        final v = i / 18,
            xx =
                x +
                (k * 7 - 3) +
                (3 + 9 * v) * sin(v * 5.2 - t * .85 + phase + k * 2.1),
            yy = y - v * 74;
        i == 0 ? f.moveTo(xx, yy) : f.lineTo(xx, yy);
      }
      final light = grad(
        0,
        y,
        0,
        y - 74,
        [0xfff3e4, 0xfff3e4, 0xfff3e4],
        null,
        [0, .42, 0],
      );
      for (final (wide, faint) in _soft) {
        path(f, light, wide, faint);
      }
    }
  }

  @override
  void paintWorld() {
    final q = _near, w = _dawn;
    // Outside moves less than the window as we come closer.
    group(() {
      c.translate(270, 430);
      c.scale(1 + .03 * q);
      c.translate(-270, -430 + 62 * q);
      group(() {
        c.translate(0, -30 * q);
        layer('night');
        layer('dawn', w);
      });
      stars('stars', 1 - .75 * w);
      twinkle(box(30, 60, 480, 420), 17, 14, 1 - .7 * w);
      dot(
        300,
        690,
        340,
        radial(
          300,
          690,
          340,
          [0xffd69a, 0xff9a80, 0xff9a80],
          [.16 + .42 * w, .05 + .10 * w, 0],
        ),
      );
      group(() {
        c.translate(t * 1.3 - 14, 0);
        layer('cloud', .75);
      });
      layer('valley');
      final v = .85 + .10 * sin(t * .9);
      dot(
        402.5,
        652,
        26,
        radial(402.5, 652, 26, [0xffd070, 0xff9a4a], [.75 * v, 0]),
      );
    });
    final z = 1 + .27 * q, down = 34 * q;
    group(() {
      c.translate(270, 430 + down);
      c.scale(z);
      c.translate(-270, -430);
      group(() {
        c.translate(0, _board);
        layer('sill');
      });
      layer('frame');
      // Lamp light on the frame and the boards.
      final f = .92 + .05 * sin(t * 3.0) + .03 * sin(t * 7.1);
      dot(
        116,
        704,
        300,
        radial(
          116,
          704,
          300,
          [0xffb45e, 0xff8a46, 0xff8a46],
          [.42 * f, .14 * f, 0],
        ),
      );
      oval(
        150,
        800,
        330,
        74,
        radial(150, 800, 330, [0xffbe6a, 0xff8f4a], [.42 * f, 0]),
      );
      place(116, 812, 1.02, 0, () {
        layer('lamp');
        place(0, -70, 1, .03 * sin(t * 2.4), () {
          path(
            'M 0 0 C -9 -8 -4 -20 0 -34 C 5 -20 9 -8 0 0',
            grad(0, -34, 0, 0, [0xffd66a, 0xfff6cc, 0xffa840]),
          );
          path('M 0 -2 C -4 -7 -2 -13 0 -20 C 3 -13 4 -7 0 -2', 0xffffff);
        }, 1 + .05 * sin(t * 5.3));
        dot(
          0,
          -86,
          92,
          radial(
            0,
            -86,
            92,
            [0xffe9a0, 0xffb050, 0xff9040],
            [.72 * f, .22 * f, 0],
          ),
        );
      });
      place(268, 846, 1.14, 0, () => layer('tray'));
      _steam(268 - 43, 846 - 74, 0);
      _steam(268 + 46, 846 - 74, 2.2);
      // Jasmine up the side of the window.
      place(452, 822, 1, 0, () {
        _vines(e(.6, duration * .8));
        layer('pot');
      });
    });
  }

  /// One jasmine flower, 0 a bud and 1 wide open. The five petals lie folded
  /// round each other and turn outwards one after another.
  void _petals(double open) {
    // Out of the bud's foot, which is where the open flower has its heart.
    c.translate(0, mix(5, 0, s(open)));
    if (open < 1) line(0, 1, 0, 5, 0x6a8a58, 2.2, 1 - open);
    for (final (k, i) in const [-2, 2, -1, 1, 0].indexed) {
      final f = s(clamp(open * 1.45 - k * .09));
      place(0, 0, 1, tau / 5 * i * f, () {
        c.scale(mix(.50 + .10 * k / 4, 1, f), mix(1.02, 1, f));
        path(
          'M 0 0 C -5.5 -4 -5 -10 0 -13 C 5 -10 5.5 -4 0 0 Z',
          grad(0, -13, 0, 0, [
            blend(0xffdfe2, 0xffffff, f),
            blend(0xe9a9b8, 0xfff3ec, f),
            blend(0xb97a93, 0xf0b8b4, f),
          ]),
        );
      });
    }
    dot(0, 0, 1.8 * smooth(.35, .9, open), 0xf4c860);
  }

  void _bloom(double x, double y, double z, double turn, double open) => place(
    x,
    y,
    z / 11 * mix(.92, 1, open),
    turn,
    () => switch (open) {
      0 => layer('bud'),
      1 => layer('flower'),
      _ => _petals(open),
    },
  );

  /// Where the leaves and the flowers of the jasmine sit.
  (List<(Offset, double, double, bool)>, List<(Offset, double, double, double)>)
  get _twigs => memo(#jasmine, () {
    final r = Random(44);
    final leaves = <(Offset, double, double, bool)>[],
        stars = <(Offset, double, double, double)>[];
    for (final w in _jasmine) {
      for (final m in d(w).computeMetrics()) {
        for (double l = 8; l < m.length; l += 10) {
          final q = m.getTangentForOffset(l)!, s = r.nextBool() ? 1.0 : -1.0;
          leaves.add((
            q.position,
            q.vector.direction + pi / 2 + s * (.7 + r.nextDouble() * .7),
            17 + r.nextDouble() * 12,
            r.nextBool(),
          ));
          if (r.nextInt(5) < 3) {
            stars.add((
              q.position +
                  p((r.nextDouble() - .5) * 30, (r.nextDouble() - .5) * 26),
              7 + r.nextDouble() * 5,
              r.nextDouble() * tau,
              r.nextDouble() * .7,
            ));
          }
        }
      }
    }
    return (leaves, stars);
  });

  void _leaves() {
    for (final w in _jasmine) {
      path(w, 0x3a2430, 3);
      path(w, 0xa87a5a, 1);
    }
    for (final (o, a, l, hi) in _twigs.$1) {
      blade(
        o.dx,
        o.dy,
        l,
        a,
        dark: 0x1f4a44,
        hi: hi ? 0xb0c880 : 0x5fa078,
        wide: 1.15,
      );
    }
  }

  void _vines(double open) => place(0, -48, 1, .008 * sin(t * .8), () {
    c.translate(0, 48);
    layer('leaves');
    for (final (o, z, a, at) in _twigs.$2) {
      _bloom(o.dx, o.dy, z, a, clamp((open - at) / .3));
    }
  });
}
