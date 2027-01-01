import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/film.dart';
import '../../engine/lanterns.dart';
import '../../engine/land.dart';
import '../../engine/plants.dart';
import '../../engine/sketch.dart';
import '../../engine/sky.dart';
import 'journey.dart';

/// The way home in the evening: the door open and the lamps being lit, from
/// the door towards us. A new home is the same house in the morning.
class HomePage extends JourneyPage {
  HomePage(super.text);

  /// A new home.
  late final bool _morning = text.entry.id == '32';

  @override
  FilmNature get nature =>
      around(_morning ? NatureSound.birds : NatureSound.evening);

  /// 0 in the last sun, 1 when the lamps are the light.
  double get _dusk => _morning ? 0 : e(.6, duration * .8);

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      washSky(
        'sky',
        box(-10, -240, 560, 1050),
        _morning
            ? const [
                (0, 0x6db7c9), (.30, 0xa4d5d3), (.54, 0xdcebd2),
                (.72, 0xfdf0c6), (.88, 0xffdd9e), (1, 0xffcb88), //
              ]
            : const [
                (0, 0x7bb1c6),
                (.28, 0xadcfcc),
                (.50, 0xe2e0c4),
                (.66, 0xfbdca8),
                (.80, 0xffc187), (.92, 0xf79e78), (1, 0xe5857a), //
              ],
        seed: 53,
      ),
      bakeClouds(),
      mountains(
        'far',
        box(-10, 480, 560, 330),
        seed: 29,
        top: 648,
        peaks: const [Peak(80, 46, 110), Peak(470, 54, 100)],
        light: 0xe9b79c,
        mid: 0xb98a94,
        shade: 0x7f7090,
        haze: 0xffd9ae,
        rough: 15,
        sun: -1,
        hazeFrom: 30,
        hazeTo: 130,
      ),
      bake('hills', box(-10, 600, 560, 420), _hills, 1.8),
      bake('house', box(-300, -330, 620, 420), _house, 2.4),
      bake('garden', box(-60, 740, 660, 480), _garden, 2),
      bake(
        'lamp',
        box(-40, -4, 80, 130),
        () => fanoos(
          rim: 0x3a2320,
          glass: const [0xf0a63c, 0xffd884, 0xf0a63c, 0xffd884, 0xf0a63c],
        ),
        1.6,
      ),
    ]);
  }

  void _hills() {
    final r = Random(14);
    double y1(double x) => 690 - 16 * sin(x * .012 + .6) + 4 * sin(x * .03);
    slope(y1, [0xe8c67f, 0xb7b467, 0x7e9a5a], 3);
    for (int i = 0; i < 30; i++) {
      final x = r.nextDouble() * 560 - 10;
      if (r.nextInt(3) == 0) {
        cypress(
          x,
          y1(x) + 3,
          24 + r.nextDouble() * 22,
          dark: 0x3e5a4c,
          mid: 0x5f7e58,
          hi: 0xc9c070,
          seed: i,
          side: 1,
        );
      } else {
        roundTree(
          x,
          y1(x) + 4,
          15 + r.nextDouble() * 13,
          dark: 0x4c6a4c,
          mid: 0x7a9355,
          hi: 0xdccb76,
          seed: i,
          wide: 1.2,
          side: 1,
        );
      }
    }
    // A few far houses.
    for (final (x, w, h) in const [
      (66.0, 22.0, 15.0),
      (92.0, 16.0, 21.0),
      (438.0, 24.0, 17.0),
      (466.0, 17.0, 24.0),
      (488.0, 20.0, 13.0),
    ]) {
      final yy = y1(x) + 6;
      rect(x, yy - h, w, h, grad(x, 0, x + w, 0, [0xc98f70, 0xffe0b0]));
      line(x - 1, yy - h, x + w + 1, yy - h, 0xfff0cc, 1.2);
      rect(x + w * .3, yy - h * .62, 2.6, 4.6, 0xffcf7a);
      rect(x + w * .64, yy - h * .62, 2.6, 4.6, 0x7a4a48);
    }
    double y2(double x) => 740 - 12 * sin(x * .010 + 2.2) + 3 * sin(x * .04);
    slope(y2, [0xb9bb62, 0x86a052, 0x5b8248], 5, z: 1.3);
  }

  Path _pointed(double x, double y, double w, double h) => Path()
    ..moveTo(x - w / 2, y)
    ..lineTo(x - w / 2, y - h * .56)
    ..quadraticBezierTo(x - w / 2, y - h * .84, x, y - h)
    ..quadraticBezierTo(x + w / 2, y - h * .84, x + w / 2, y - h * .56)
    ..lineTo(x + w / 2, y)
    ..close();

  void _wall(double x, double y, double w, double h) {
    rect(
      x,
      y - h,
      w,
      h,
      grad(
        x,
        y - h,
        x + w,
        y,
        _morning
            ? [0xfffaea, 0xffeccb, 0xf1cfa0]
            : [0xf9d9b0, 0xf0bd8e, 0xd4906e],
      ),
    );
    final r = Random(x.round() + 400);
    for (int i = 0; i < w * h / 90; i++) {
      final a = x + r.nextDouble() * w, b = y - r.nextDouble() * h;
      line(
        a,
        b,
        min(x + w, a + 2 + r.nextDouble() * 9),
        b,
        i.isEven ? 0xfff6dd : 0xa8643f,
        .7,
        .14 + r.nextDouble() * .12,
      );
    }
    // Parapet with stepped teeth.
    rect(x - 3, y - h - 7, w + 6, 8, _morning ? 0xfff3d8 : 0xf6cfa2);
    line(x - 3, y - h - 7, x + w + 3, y - h - 7, 0xfffbea, 1.6);
    line(x - 3, y - h + 1.4, x + w + 3, y - h + 1.4, 0x9c5c40, 1, .6);
    final n = (w / 17).round();
    for (int i = 0; i < n; i++) {
      place(x + w * (i + .5) / n, y - h - 7, w / n / 17, 0, () {
        path(
          'M -7 0 L -7 -5 L -4 -5 L -4 -10 L 4 -10 L 4 -5 L 7 -5 L 7 0 Z',
          _morning ? 0xfff3d8 : 0xf3c799,
        );
        path('M -7 -5 L -4 -5 M -4 -10 L 4 -10 M 4 -5 L 7 -5', 0xfffbea, 1.2);
      });
    }
  }

  void _window(double x, double y, double w, double h, {bool flowers = false}) {
    path(_pointed(x, y + 3, w + 9, h + 9), _morning ? 0xfffdf2 : 0xffe9c6);
    final hole = _pointed(x, y, w, h);
    path(
      hole,
      grad(
        x,
        y - h,
        x,
        y,
        _morning ? [0x2f5a66, 0x4f8a90] : [0x7a3a2c, 0xc9743a],
      ),
    );
    mask(hole, () {
      for (int i = -8; i < 9; i++) {
        line(
          x + i * 6.0 - h,
          y - h,
          x + i * 6.0 + h * .2,
          y + h * .2,
          0x3f2a26,
          1.1,
          .8,
        );
        line(
          x + i * 6.0 + h,
          y - h,
          x + i * 6.0 - h * .2,
          y + h * .2,
          0x3f2a26,
          1.1,
          .8,
        );
      }
      line(x, y - h, x, y, 0x3f2a26, 2);
    });
    path(hole, 0x5b382a, 1.6);
    // Shutters folded back.
    for (final s in const [-1.0, 1.0]) {
      final a = x + s * (w / 2 + 12);
      rect(
        a - 6,
        y - h * .62,
        12,
        h * .62,
        grad(a - 6, 0, a + 6, 0, [0x1f6f78, 0x2f8c8e, 0x17545f]),
      );
      for (double q = y - h * .56; q < y - 3; q += 5) {
        line(a - 4, q, a + 4, q, 0x0f414c, 1.2, .8);
      }
    }
    rect(x - w / 2 - 9, y, w + 18, 5, _morning ? 0xfff3d8 : 0xf6cfa2);
    line(x - w / 2 - 9, y, x + w / 2 + 9, y, 0xfffbea, 1.2);
    if (flowers) {
      rect(
        x - w / 2 - 6,
        y + 4,
        w + 12,
        9,
        grad(0, y + 4, 0, y + 13, [0xb0603a, 0x7a3a24]),
      );
      final r = Random(x.round() + 99);
      for (int i = 0; i < 26; i++) {
        final a = x - w / 2 - 6 + r.nextDouble() * (w + 12),
            b = y + 4 - r.nextDouble() * 9;
        i.isEven
            ? blade(
                a,
                b + 6,
                8 + r.nextDouble() * 5,
                r.nextDouble() * 2 - 1,
                dark: 0x2f5f3c,
                hi: 0x9cc060,
              )
            : dot(
                a,
                b,
                2.2 + r.nextDouble() * 1.4,
                const [0xe8412f, 0xff7f8c, 0xffd3dc][i % 3],
              );
      }
    }
  }

  void _house() {
    final r = Random(9);
    // Trees behind.
    cypress(
      -226,
      6,
      250,
      dark: 0x1d4440,
      mid: 0x3d7453,
      hi: 0xd2c070,
      seed: 4,
      side: 1,
    );
    cypress(
      -262,
      10,
      196,
      dark: 0x1d4440,
      mid: 0x3d7453,
      hi: 0xd2c070,
      seed: 5,
      side: 1,
    );
    cypress(
      232,
      6,
      224,
      dark: 0x1d4440,
      mid: 0x3d7453,
      hi: 0xd2c070,
      seed: 6,
      side: 1,
    );
    roundTree(
      186,
      6,
      178,
      dark: 0x2c5a3e,
      mid: 0x5b8b48,
      hi: 0xe4cf72,
      seed: 3,
      wide: 1.1,
      fruit: 0xf08a24,
      side: 1,
    );
    roundTree(
      -176,
      6,
      166,
      dark: 0x2c5a3e,
      mid: 0x5b8b48,
      hi: 0xe4cf72,
      seed: 8,
      wide: 1.0,
      side: 1,
    );
    // Garden wall and low wing.
    _wall(120, 0, 190, 58);
    _wall(-310, 0, 120, 58);
    _wall(-204, 0, 96, 122);
    _window(-158, -34, 30, 48, flowers: true);
    // The main house.
    _wall(-118, 0, 236, 214);
    rect(-118, -112, 236, 4, 0x9c5c40, .35);
    for (int i = 0; i < 11; i++) {
      rect(-110 + i * 22.0, -119, 7, 6, 0x7a4630);
      rect(-110 + i * 22.0, -119, 7, 2, 0xc98f5c);
    }
    _window(-82, -138, 30, 50, flowers: true);
    _window(82, -138, 30, 50, flowers: true);
    _window(-82, -30, 26, 42);
    // The wooden bay over the door.
    rect(
      -33,
      -198,
      66,
      74,
      grad(-33, 0, 33, 0, [0xa8683a, 0xd6975a, 0x8a4f2c]),
    );
    path(
      'M -38 -198 L 38 -198 L 31 -209 L -31 -209 Z',
      grad(-38, 0, 38, 0, [0x7a4426, 0xb5753f, 0x6a3820]),
    );
    for (int i = 0; i < 3; i++) {
      final x = -31.0 + i * 21;
      rect(x, -190, 20, 40, _morning ? 0x6a4a34 : 0xe08a3c);
      mask(Path()..addRect(box(x, -190, 20, 40)), () {
        for (int k = -6; k < 14; k++) {
          line(x + k * 4.0 - 20, -190, x + k * 4.0 + 20, -150, 0x5a2f1c, 1);
          line(x + k * 4.0 + 20, -190, x + k * 4.0 - 20, -150, 0x5a2f1c, 1);
        }
      });
      rule(x, -190, 20, 40, 0x5a2f1c, 1.6);
      place(x + 10, -137, 1, 0, () => path(star(7, 8, .6), 0xf0c078, 0, .9));
    }
    line(-33, -146, 33, -146, 0x5a2f1c, 1.4);
    for (final x in const [-26.0, 26.0]) {
      path(
        'M ${x - 5} -124 L ${x + 5} -124 L ${x < 0 ? x + 5 : x - 5} -110 Z',
        0x7a4426,
      );
    }
    // The door in its tiles.
    path(_pointed(0, 0, 96, 122), 0x1c5f78);
    path(_pointed(0, 0, 96, 122), 0xfff3d8, 2.4);
    mask(_pointed(0, 0, 96, 122), () {
      for (int j = 0; j < 13; j++) {
        for (int i = -5; i <= 5; i++) {
          place(i * 10.0, -5 - j * 10.0, 1, 0, () {
            path(star(4.6, 8, .6), 0xf6ead0);
            dot(0, 0, 1.5, 0xe8a33c);
          });
        }
      }
    });
    path(_pointed(0, 1, 68, 104), 0xfff3d8);
    path(
      _pointed(0, 1, 60, 97),
      grad(
        0,
        -96,
        0,
        0,
        _morning
            ? [0xb06a34, 0xf4c777, 0xfff0c8]
            : [0xd97a2c, 0xffc862, 0xfff0bd],
      ),
    );
    mask(_pointed(0, 1, 60, 97), () {
      // The hall behind: another arch, a lamp, a rug.
      path(_pointed(4, -14, 28, 58), _morning ? 0xfff6da : 0xfff8da, 0, .75);
      path(_pointed(4, -14, 28, 58), 0xc07a34, 1, .8);
      path('M -20 1 L -9 -14 L 17 -14 L 28 1 Z', 0xa8322c, 0, .85);
      line(4, -97, 4, -74, 0x7a4426, 1);
      dot(4, -71, 12, radial(4, -71, 12, [0xfffbe0, 0xffd070], [.95, 0]));
      dot(4, -71, 2.6, 0xffffff);
      // The leaf, folded in.
      path(
        'M -30 1 L -30 -70 L -17 -60 L -17 -7 Z',
        grad(-30, 0, -17, 0, [0x0f4a58, 0x2b8a8e]),
      );
      path(
        'M -27 -8 L -27 -34 L -20 -31 L -20 -11 Z M -27 -39 L -27 -60 L -20 -54 L -20 -36 Z',
        0x0c3a47,
        1.2,
      );
    });
    path(_pointed(0, 1, 60, 97), 0x6a3820, 2);
    // Steps.
    for (int i = 0; i < 3; i++) {
      final w = 58.0 + i * 17, y = i * 9.0;
      rect(
        -w,
        y,
        w * 2,
        10,
        grad(
          0,
          y,
          0,
          y + 10,
          _morning ? [0xfffdf2, 0xe6c79c] : [0xffecc8, 0xc98f68],
        ),
      );
      line(-w, y, w, y, 0xffffff, 1.4, .9);
    }
    // Pots.
    for (final s in const [-1.0, 1.0]) {
      place(s * 72, 20, 1.15, 0, () {
        oval(2, 0, 17, 4, 0x4a2a20, 0, .4);
        path(
          'M -13 -22 L 13 -22 L 9 0 L -9 0 Z',
          grad(-13, 0, 13, 0, [0xe0894f, 0xb55a34, 0x7a3a24]),
        );
        rect(-15, -27, 30, 6, grad(-15, 0, 15, 0, [0xf0a066, 0xb55a34]));
        for (int i = 0; i < 34; i++) {
          final a = (r.nextDouble() - .5) * 2.7;
          blade(
            0,
            -27,
            16 + r.nextDouble() * 20,
            a,
            dark: 0x2f5f3c,
            hi: 0xa9c862,
          );
        }
        for (int i = 0; i < 13; i++) {
          final a = (r.nextDouble() - .5) * 2.8, l = 16 + r.nextDouble() * 20;
          blossom(
            sin(a) * l,
            -27 - cos(a) * l,
            4 + r.nextDouble() * 3,
            r.nextDouble() * 6,
            k: const [0xe35a4a, 0xff9f8a, 0xffe0cf],
            heart: 0xa82a2a,
          );
        }
      });
    }
    // Flowers over the right shoulder of the house.
    _climber(
      'M 122 4 C 108 -50 126 -96 112 -140 C 104 -176 112 -200 92 -216 C 70 -228 50 -214 34 -222',
      17,
      spread: 15,
      every: 4.2,
      size: 6.4,
      leaf: 14,
    );
    _climber(
      'M 122 -20 C 150 -46 180 -54 214 -62',
      27,
      spread: 10,
      every: 5,
      size: 6,
      leaf: 12,
    );
    _climber(
      'M -116 -210 C -130 -190 -122 -170 -130 -146',
      31,
      spread: 9,
      every: 5,
      size: 5.4,
      leaf: 12,
    );
  }

  /// Climbing flowers in loose heads along [shape].
  void _climber(
    String shape,
    int seed, {
    required double spread,
    required double every,
    required double size,
    required double leaf,
  }) {
    final r = Random(seed);
    path(shape, 0x5a3a2c, 2.4);
    for (int pass = 0; pass < 2; pass++) {
      for (final m in d(shape).computeMetrics()) {
        for (double l = 0; l < m.length; l += every) {
          final q = m.getTangentForOffset(l)!.position;
          final x = q.dx + (r.nextDouble() - .5) * spread * 2,
              y = q.dy + (r.nextDouble() - .5) * spread * 2;
          if (pass == 0) {
            blade(
              x,
              y,
              leaf * (.7 + r.nextDouble() * .6),
              r.nextDouble() * tau,
              dark: 0x2a5a40,
              hi: 0x86b860,
              wide: 1.2,
            );
          } else if (r.nextInt(5) < 3) {
            final z = size * (.6 + r.nextDouble() * .7),
                a = r.nextDouble() * tau;
            place(x, y, z / 7, a, () {
              for (int i = 0; i < 3; i++) {
                place(
                  0,
                  0,
                  1,
                  tau * i / 3,
                  () => path(
                    'M 0 0 C -7 -3 -6 -10 0 -12 C 6 -10 7 -3 0 0 Z',
                    grad(0, -12, 0, 0, const [0xffb3c8, 0xf0568a, 0xb3265c]),
                  ),
                );
              }
              dot(0, 0, 1.6, 0xfff2c4);
            });
          }
        }
      }
    }
  }

  void _garden() {
    // The lawn and the way to the door.
    path(
      'M -60 768 L 600 768 L 600 1220 L -60 1220 Z',
      grad(0, 768, 0, 1040, [0xa9b654, 0x6f944a, 0x3f6f45]),
    );
    final r = Random(21);
    for (int i = 0; i < 900; i++) {
      final f = r.nextDouble(),
          y = 770 + f * f * 440,
          x = r.nextDouble() * 660 - 60;
      line(
        x,
        y,
        x + 1 + 3 * f,
        y - 3 - 10 * f,
        i % 3 == 0 ? 0xf3e68c : 0x2f6142,
        .7 + f,
        .2 + .25 * r.nextDouble(),
      );
    }
    final way = Path()
      ..moveTo(204, 790)
      ..lineTo(336, 790)
      ..cubicTo(352, 850, 430, 900, 470, 1220)
      ..lineTo(70, 1220)
      ..cubicTo(110, 900, 188, 850, 204, 790)
      ..close();
    path(way.shift(p(0, 3)), 0x3a5a36, 0, .5);
    path(
      way,
      grad(
        0,
        790,
        0,
        1060,
        _morning ? [0xfff6dc, 0xf3d9ae] : [0xffe3b4, 0xeab98a],
      ),
    );
    mask(way, () {
      // Flagstones.
      for (int j = 0; j < 14; j++) {
        final f = j / 13,
            y = 790 + pow(f, 1.5).toDouble() * 330,
            h = 9 + 34 * f,
            z = .52 + 1.3 * f;
        for (int i = -5; i <= 5; i++) {
          final x = 270 + (i + (j.isOdd ? .5 : 0)) * 46 * z;
          final w = 43 * z * (.92 + .1 * sin(i * 3.0 + j));
          c.drawRRect(
            RRect.fromRectAndRadius(
              box(x - w / 2, y, w, h - 2.4 * z),
              Radius.circular(4 * z),
            ),
            brush(
              blend(
                _morning ? 0xffefd0 : 0xf8cf9c,
                i.isEven ? 0xd9a878 : 0xffffff,
                .10 + .22 * r.nextDouble(),
              ),
            ),
          );
          line(
            x - w / 2 + 3,
            y + 1,
            x + w / 2 - 3,
            y + 1,
            0xffffff,
            .9 * z,
            .6,
          );
        }
      }
    });
    // Lavender and small flowers along both sides.
    for (final s in const [-1.0, 1.0]) {
      for (int i = 0; i < 260; i++) {
        final f = pow(r.nextDouble(), 1.2).toDouble(),
            y = 794 + pow(f, 1.4).toDouble() * 260;
        final z = .5 + 1.25 * f,
            edge = 66 + 20 * f + 128 * pow(f, 1.6).toDouble();
        final x = 270 + s * (edge + 8 * z + r.nextDouble() * 58 * z),
            h = (22 + r.nextDouble() * 16) * z;
        final b = (r.nextDouble() - .5) * 9 * z;
        path(
          Path()
            ..moveTo(x, y)
            ..quadraticBezierTo(x + b * .2, y - h * .6, x + b, y - h),
          i.isEven ? 0x3f7048 : 0x8fae58,
          1.1 * z,
        );
        for (int k = 0; k < 6; k++) {
          oval(
            x + b * (1 - k * .06),
            y - h + k * 2.4 * z,
            1.9 * z,
            1.5 * z,
            const [0x7a5fb0, 0xa98bd8, 0xd9c4f2][(i + k) % 3],
          );
        }
      }
      for (int i = 0; i < 30; i++) {
        final f = r.nextDouble(),
            y = 806 + pow(f, 1.4).toDouble() * 260,
            z = .5 + 1.2 * f;
        final x =
            270 +
            s *
                (76 +
                    20 * f +
                    128 * pow(f, 1.6).toDouble() +
                    r.nextDouble() * 90 * z);
        blossom(
          x,
          y - 12 * z,
          5.5 * z,
          r.nextDouble() * 6,
          turn: .7,
          k: i % 3 == 0
              ? const [0xf2b53c, 0xffe27a, 0xfff8cc]
              : const [0xe8a0a8, 0xfff0ee, 0xffffff],
          heart: 0xb8702c,
        );
      }
    }
  }

  @override
  void paintWorld() {
    final n = _dusk, down = this.down;
    paintDistance(
      sunX: _morning ? 118 : 420,
      sunY: _morning ? 522 - 68 * life : 588 + 84 * life,
      wind: 2.4,
      dusk: n,
    );
    group(() {
      c.translate(0, down);
      layer('garden');
    });
    place(270, 772 + down, 1.10, 0, () {
      layer('house');
      if (n > 0) {
        // Evening settles on the walls; the windows and lamps take over.
        for (final (x, y, w, h) in const [
          (-82.0, -138.0, 30.0, 50.0),
          (82.0, -138.0, 30.0, 50.0),
          (-82.0, -30.0, 26.0, 42.0),
          (-158.0, -34.0, 30.0, 48.0),
        ]) {
          path(
            _pointed(x, y, w, h),
            radial(
              x,
              y - h * .4,
              h * .8,
              [0xffe9a8, 0xffa94a],
              [.62 * n, .30 * n],
            ),
          );
          dot(
            x,
            y - h * .45,
            60,
            radial(x, y - h * .45, 60, [0xffc870, 0xff9a4a], [.42 * n, 0]),
          );
        }
        rect(-31, -190, 62, 40, 0xffc45e, .30 * n);
        dot(
          0,
          -170,
          70,
          radial(0, -170, 70, [0xffc870, 0xff9a4a], [.36 * n, 0]),
        );
      }
      // Light through the open door, on the steps and the path.
      final v = _morning ? .25 : .55 + .45 * n;
      dot(
        0,
        -44,
        120,
        radial(
          0,
          -44,
          120,
          [0xffdc90, 0xffb45a, 0xffa04a],
          [.50 * v, .16 * v, 0],
        ),
      );
      path(
        'M -30 2 L 30 2 L 96 118 L -96 118 Z',
        grad(
          0,
          2,
          0,
          118,
          [0xffe9b0, 0xffcf80, 0xffcf80],
          null,
          [.75 * v, .25 * v, 0],
        ),
      );
      for (final x in const [-60.0, 60.0]) {
        path('M ${x > 0 ? 48 : -48} -112 L $x -112', 0x4a2c20, 2);
        place(x, -112, .30, .05 * sin(t * .9 + x), () {
          layer('lamp');
          lanternLight(_morning ? 0 : clamp(n * 1.6 - (x > 0 ? .35 : 0)), x);
        });
      }
    });
    // Small lamps along the way, lit from the door towards us.
    for (int i = 0; i < 5; i++) {
      final f = [.06, .20, .40, .66, .98][i],
          y = 800 + pow(f, 1.4).toDouble() * 260 + down,
          z = .5 + 1.15 * f;
      final edge = 58 + 20 * f + 128 * pow(f, 1.6).toDouble(),
          on = _morning ? 0.0 : clamp(n * 2.2 - i * .24);
      for (final s in const [-1.0, 1.0]) {
        final x = 270 + s * edge;
        rect(x - 1.6 * z, y - 30 * z, 3.2 * z, 30 * z, 0x5a3a2c);
        place(x, y - 30 * z, z, 0, () {
          path(
            'M -7 0 L 7 0 L 5.5 -13 L -5.5 -13 Z',
            blend(_morning ? 0xf2dcb4 : 0xc98f5c, 0xfff0b4, on),
          );
          path('M -7 0 L 7 0 L 5.5 -13 L -5.5 -13 Z', 0x5a3a2c, 1.4);
          path('M -8 -13 L 8 -13 L 0 -20 Z', 0x5a3a2c);
        });
        if (on > 0) {
          dot(
            x,
            y - 37 * z,
            46 * z,
            radial(x, y - 37 * z, 46 * z, [0xffd884, 0xffb050], [.62 * on, 0]),
          );
          oval(
            x,
            y + 3,
            46 * z,
            11 * z,
            radial(x, y + 3, 46 * z, [0xffe2a0, 0xffc068], [.42 * on, 0]),
          );
        }
      }
    }
  }
}
