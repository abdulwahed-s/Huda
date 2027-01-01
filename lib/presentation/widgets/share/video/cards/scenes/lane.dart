import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/film.dart';
import '../../engine/land.dart';
import '../../engine/plants.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/sky.dart';
import '../card_page.dart';
import 'scene_kit.dart';

/// I say salam first: two windows face each other over a narrow lane, both
/// dark. A lamp is carried to the one, and after a while the other answers;
/// their light meets on the stones between them.
class LanePage extends CardPage {
  LanePage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xc0925a,
          gleam: 0xffe8b8,
          ink: 0xfaf3e6,
          accent: 0xffd596,
          sheet: [0x5a5f8c, 0x3c416c, 0x23264a],
          night: true,
        ),
      );

  static const _shade = 0x1c1f42;
  @override
  WordInk get words => const WordInk(
    ink: 0xfcf6ea,
    lit: 0xffd88c,
    glow: 0xffc070,
    glowAlpha: .26,
    second: 0xe8e6ee,
    shadow: 18,
    shadowColor: _shade,
  );
  @override
  CardInk get cover => const CardInk(
    ink: 0xfdf6ea,
    second: 0xe2dfec,
    accent: 0xffd590,
    shadow: _shade,
    blur: 18,
  );
  @override
  (double, double) get coverRoom => (56, 420);
  @override
  (double, double) get ayahRoom => (48, 560);
  @override
  (double, double) get letterRoom => (50, 560);
  @override
  double get coverSize => 116;
  @override
  FilmNature get nature => around(NatureSound.evening);

  double get _down => mix(mix(0, 130, rise), 122, back);
  static const _vx = 270.0, _vy = 742.0;

  /// When the lamps come: the first at once, the other in the ayah.
  double get _one => e(.2, 4.4);
  double get _two => e(duration * .46, duration * .46 + 4.6);

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      washSky(
        'sky',
        box(-10, -190, 560, 1010),
        const [
          (0, 0x1f2b59),
          (.28, 0x35457c),
          (.50, 0x5a5f92),
          (.67, 0x8c6b92),
          (.79, 0xdc9688),
          (.89, 0xffc48e),
          (1, 0xffd9a0),
        ],
        seed: 241,
        stroke: 0xe6e6ff,
        strokeAlpha: .04,
      ),
      starSheet('stars', box(-10, -130, 560, 560), seed: 14, count: 130),
      bake('end', box(60, 560, 420, 240), _end, 2.4),
      bake('lane', box(-10, 400, 560, 700), _lane, 2.2),
      bake('sills', box(-10, 560, 560, 330), _sills, 2.4),
    ]);
  }

  void _end() {
    path(
      'M 60 790 L 60 716 C 120 676 200 682 262 700 C 330 716 400 676 480 700 L 480 790 Z',
      grad(0, 680, 0, 780, const [0xb08a9c, 0x6a6088]),
    );
    oldCity(
      9,
      752,
      wall: 0xc9a4a2,
      dark: 0x5f5680,
      rim: 0xffe2bc,
      z: .52,
      tall: 1.05,
      lit: .3,
      minarets: const [(262, 120)],
      domes: const [(318, 40)],
    );
    rect(60, 752, 420, 48, 0xc9a0a0);
  }

  /// The two walls and the ground between them, all towards one point.
  void _lane() {
    final r = Random(7);
    Offset on(bool left, double u, double v) {
      // u: 0 beside us, 1 at the lane's far end; v: 0 on the ground, 1 at the roof.
      final f = 1 / (1 + 12.75 * u);
      return p(_vx + (left ? -330 : 330) * f, _vy + f * mix(330, -278, v));
    }

    for (final left in const [true, false]) {
      final wall = Path()
        ..addPolygon([
          on(left, 0, 0),
          on(left, 0, 1),
          on(left, 1, 1),
          on(left, 1, 0),
        ], true);
      path(
        wall,
        left
            ? grad(-10, 0, 216, 0, const [0x54497a, 0x7a6690, 0xa88698])
            : grad(550, 0, 324, 0, const [0x463e6c, 0x685a86, 0x967a94]),
      );
      mask(wall, () {
        // Courses of stone.
        for (int j = 0; j < 22; j++) {
          final v0 = j / 22, v1 = (j + 1) / 22;
          double q = (j.isOdd ? .5 : 0) * .02;
          while (q < 1) {
            final q1 = q + .013 + r.nextDouble() * .010 + q * .03,
                f = Path()
                  ..addPolygon([
                    on(left, q, v0),
                    on(left, q, v1),
                    on(left, min(1, q1), v1),
                    on(left, min(1, q1), v0),
                  ], true);
            path(
              f,
              const [0xffe6cc, 0x2f2a58, 0xc9a0a4][r.nextInt(3)],
              0,
              .06 + r.nextDouble() * .08,
            );
            path(f, 0x2a2650, 1, .28);
            q = q1;
          }
        }
        // A softer band near the ground.
        path(
          Path()..addPolygon([
            on(left, 0, 0),
            on(left, 0, .16),
            on(left, 1, .16),
            on(left, 1, 0),
          ], true),
          0x2a2650,
          0,
          .20,
        );
      });
      path(
        Path()..addPolygon([on(left, 0, 1), on(left, 1, 1)], false),
        0xffd9b4,
        3,
        .8,
      );
      // Further down the lane: doors under their lintels, and small windows.
      Path four(double u0, double u1, double v0, double v1) => Path()
        ..addPolygon([
          on(left, u0, v0),
          on(left, u0, v1),
          on(left, u1, v1),
          on(left, u1, v0),
        ], true);
      for (final (u0, u1)
          in left
              ? const [(.115, .150), (.27, .32)]
              : const [(.125, .165), (.33, .40)]) {
        path(four(u0 - .006, u1 + .006, 0, .47), 0xe0bda8);
        path(four(u0, u1, 0, .44), 0x3a4a6c);
        path(four(u0, (u0 + u1) / 2, 0, .44), 0x4f6488);
        path(four(u0 + .010, u1 - .010, .62, .80), 0x2f2c58);
        path(four(u0 + .010, u1 - .010, .59, .62), 0xe0bda8);
      }
    }
    // Paving.
    final floor = Path()
      ..addPolygon([
        on(true, 0, 0),
        on(true, 1, 0),
        on(false, 1, 0),
        on(false, 0, 0),
      ], true);
    path(floor, grad(0, 762, 0, 1000, const [0xc9a0a0, 0x6f6088, 0x3a3462]));
    mask(floor, () {
      for (int j = 0; j < 15; j++) {
        double z(int k) => _vy + 330 * pow((k + 1) / 15, 1.75);
        final y0 = z(j - 1),
            y1 = z(j),
            f0 = (y0 - _vy) / 330,
            f1 = (y1 - _vy) / 330;
        for (int i = -5; i < 5; i++) {
          if (y1 < 764) break;
          final o = j.isOdd ? .5 : 0.0, a = (i + o) / 5, b = (i + 1 + o) / 5;
          final f = Path()
            ..addPolygon([
              p(_vx + a * 330 * f0, y0),
              p(_vx + b * 330 * f0, y0),
              p(_vx + b * 330 * f1, y1),
              p(_vx + a * 330 * f1, y1),
            ], true);
          path(
            f,
            const [0xffe6d0, 0x2a2650, 0xb796a8][r.nextInt(3)],
            0,
            .08 + r.nextDouble() * .10,
          );
          path(f, 0x2a2650, 1.2, .4);
        }
      }
    });
  }

  /// The four corners of a window, in the order a picture is laid on it.
  static List<Offset> _window(bool left, [double grow = 0]) {
    final n = left ? 34.0 - grow : 506.0 + grow,
        f = left ? 132.0 + grow * .8 : 408.0 - grow * .8;
    double y(double x, double h) => _vy + (x - _vx).abs() / 330 * h;
    return left
        ? [
            p(n, y(n, -190 - grow * 1.6)),
            p(f, y(f, -190 - grow * 1.6)),
            p(f, y(f, 40 + grow * 1.6)),
            p(n, y(n, 40 + grow * 1.6)),
          ]
        : [
            p(f, y(f, -190 - grow * 1.6)),
            p(n, y(n, -190 - grow * 1.6)),
            p(n, y(n, 40 + grow * 1.6)),
            p(f, y(f, 40 + grow * 1.6)),
          ];
  }

  void _laid(bool left, void Function() f, [double grow = 0]) {
    final q = _window(left, grow);
    onQuad(100, 140, q[0], q[1], q[2], q[3], f);
  }

  /// Frame, sill, open shutters and flowers of both windows.
  void _sills() {
    for (final left in const [true, false]) {
      _laid(left, () {
        final hole = Path()
          ..moveTo(9, 134)
          ..lineTo(9, 52)
          ..cubicTo(9, 26, 34, 14, 50, 8)
          ..cubicTo(66, 14, 91, 26, 91, 52)
          ..lineTo(91, 134)
          ..close();
        final frame = Path()
          ..moveTo(0, 140)
          ..lineTo(0, 48)
          ..cubicTo(0, 18, 30, 4, 50, -3)
          ..cubicTo(70, 4, 100, 18, 100, 48)
          ..lineTo(100, 140)
          ..close();
        path(
          Path.combine(PathOperation.difference, frame, hole),
          grad(0, 0, 100, 0, const [0xd9b8a6, 0xf4dcc0, 0xb08f98]),
        );
        path(hole, 0x2a2650, 1.6, .7);
        rect(
          -7,
          134,
          114,
          11,
          grad(0, 134, 0, 145, const [0xffe9cc, 0xa88694]),
        );
        rect(-4, 145, 108, 8, 0x2a2650, .34);
      });
      // Flowers on the sill.
      final q = _window(left), r = Random(left ? 3 : 4);
      for (int i = 0; i < 34; i++) {
        final u = r.nextDouble(),
            a = Offset.lerp(q[3], q[2], u)!,
            z = (a.dx - _vx).abs() / 236 * .9 + .1;
        blade(
          a.dx,
          a.dy + 2,
          (15 + r.nextDouble() * 17) * z,
          (r.nextDouble() - .5) * 2.4,
          dark: 0x2f4f58,
          hi: 0x7f9f7c,
          wide: 1.1,
        );
      }
      for (int i = 0; i < 13; i++) {
        final u = r.nextDouble(),
            a = Offset.lerp(q[3], q[2], u)!,
            z = (a.dx - _vx).abs() / 236 * .9 + .1;
        blossom(
          a.dx + (r.nextDouble() - .5) * 20 * z,
          a.dy - (6 + r.nextDouble() * 20) * z,
          7.4 * z,
          i * 1.1,
          turn: .8,
          k: left
              ? const [0xb8486c, 0xf08a9c, 0xffd2d2]
              : const [0xc9a4c4, 0xf6e2f0, 0xffffff],
        );
      }
    }
  }

  /// What is seen in the window: dark glass, then the lamp and its warmth.
  void _room(bool left, double on) {
    _laid(left, () {
      final hole = Path()
        ..moveTo(9, 134)
        ..lineTo(9, 52)
        ..cubicTo(9, 26, 34, 14, 50, 8)
        ..cubicTo(66, 14, 91, 26, 91, 52)
        ..lineTo(91, 134)
        ..close();
      path(hole, grad(0, 8, 0, 134, const [0x3a3866, 0x24244c]));
      group(() {
        c.clipPath(hole);
        // The lamp is carried in from the side and set down in the middle.
        final x = mix(left ? -46 : 146, 50, on),
            y = 98 - 3 * sin(on * 9) * (1 - on),
            live = .94 + .06 * sin(t * 3.1 + (left ? 0 : 2));
        rect(
          0,
          0,
          100,
          140,
          radial(
            x,
            y,
            170,
            const [0xffe6a6, 0xf6a850, 0xa85a48],
            [on * live, on * .92 * live, on * .75],
          ),
        );
        if (on > 0) {
          dot(
            x,
            y,
            58,
            radial(x, y, 58, const [0xfffbe4, 0xffdf94], [.95 * on, 0]),
          );
          // The lamp: a foot, a glass belly and a flame.
          path(
            'M ${x - 12} 134 L ${x + 12} 134 L ${x + 7} 126 L ${x - 7} 126 Z',
            0x9a5a34,
          );
          path(
            'M ${x - 8} 126 C ${x - 17} 114 ${x - 15} 96 ${x - 6} 84 L ${x + 6} 84 C ${x + 15} 96 ${x + 17} 114 ${x + 8} 126 Z',
            0xfff2c4,
            0,
            .8,
          );
          path(
            'M ${x - 8} 126 C ${x - 17} 114 ${x - 15} 96 ${x - 6} 84 L ${x + 6} 84 C ${x + 15} 96 ${x + 17} 114 ${x + 8} 126 Z',
            0x9a5a34,
            1.6,
          );
          final q = 1.6 * sin(t * 4 + (left ? 0 : 1));
          path(
            'M $x 121 C ${x - 8} 113 ${x - 4 + q} 104 ${x + q} 94 C ${x + 4 + q} 104 ${x + 8} 113 $x 121 Z',
            0xffffff,
          );
          path(
            'M ${x - 7} 84 L ${x + 7} 84 L ${x + 4} 77 L ${x - 4} 77 Z',
            0x9a5a34,
          );
        }
        // Lattice in the upper part.
        for (int i = 0; i < 8; i++) {
          line(9 + i * 12.0, 4, 9 + i * 12.0, 50, 0x4a3450, 1.7, .9);
        }
        for (int j = 0; j < 5; j++) {
          line(6, 10 + j * 10.0, 94, 10 + j * 10.0, 0x4a3450, 1.7, .9);
        }
        line(50, 50, 50, 134, 0x4a3450, 2.2, .9);
        line(6, 50, 94, 50, 0x4a3450, 3, .95);
      });
    });
  }

  @override
  void paintWorld() {
    final down = _down, one = _one, two = _two, night = life;
    group(() {
      c.translate(0, down * .5);
      layer('sky');
      stars('stars', .15 + .85 * night);
      rect(-10, -190, 560, 1010, 0x141a44, .30 * night);
    });
    group(() {
      c.translate(0, down);
      layer('end');
      layer('lane');
      // The wall across gets the light of the window in front of it.
      void glow(bool left, double on) {
        if (on <= 0) return;
        final q = _window(left),
            at = (q[0] + q[1] + q[2] + q[3]) / 4,
            live = .95 + .05 * sin(t * 3.1 + (left ? 0 : 2));
        dot(
          at.dx,
          at.dy,
          210,
          radial(
            at.dx,
            at.dy,
            210,
            const [0xffd894, 0xffa860, 0xffa860],
            [.50 * on * live, .16 * on, 0],
          ),
        );
        // On the stones in the middle of the lane.
        final s0 = left ? 1.0 : -1.0;
        group(() {
          c.translate(_vx - s0 * 34, 884);
          c.scale(1, .34);
          c.drawCircle(
            Offset.zero,
            210,
            brush(
              radial(
                0,
                0,
                210,
                const [0xffe2a0, 0xffb468, 0xffb468],
                [.60 * on * live, .24 * on, 0],
              ),
            ),
          );
        });
        final o = _window(!left), to = (o[0] + o[1] + o[2] + o[3]) / 4;
        dot(
          to.dx,
          to.dy + 40,
          170,
          radial(
            to.dx,
            to.dy + 40,
            170,
            const [0xffcf90, 0xffb070],
            [.20 * on, 0],
          ),
        );
      }

      glow(true, one);
      glow(false, two);
      _room(true, one);
      _room(false, two);
      layer('sills');
      for (final (left, on) in [(true, one), (false, two)]) {
        final q = _window(left), at = (q[2] + q[3]) / 2;
        dot(
          at.dx,
          at.dy - 30,
          90,
          radial(
            at.dx,
            at.dy - 30,
            90,
            const [0xffe2a4, 0xffc070],
            [.34 * on, 0],
          ),
        );
      }
      // A little dust in the light, where both lamps meet.
      final r = Random(6), both = min(one, two);
      for (int i = 0; i < 16; i++) {
        final f = (r.nextDouble() + t * .04) % 1,
            x = 190 + r.nextDouble() * 160 + 9 * sin(t * .5 + i),
            y = 880 - 170 * f;
        dot(x, y, 1.2 + r.nextDouble(), 0xffe8b8, .55 * both * sin(pi * f));
      }
    });
  }
}
