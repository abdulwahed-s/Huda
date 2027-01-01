import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/film.dart';
import '../../engine/lanterns.dart';
import '../../engine/noise.dart';
import '../../engine/plants.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../card_page.dart';
import 'scene_kit.dart';

/// Neighbours: two doors in one white wall share a bougainvillea, and a warm
/// dish under its cover waits on a doorstep.
class TwoDoorsPage extends CardPage {
  TwoDoorsPage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xa9783c,
          gleam: 0xfff2d0,
          ink: 0x1f3350,
          accent: 0xb0286a,
          sheet: [0xfffaf0, 0xf5e8d6, 0xcfb79c],
          night: false,
        ),
      );

  @override
  WordInk get words => const WordInk(
    ink: 0x1d304c,
    lit: 0xb3245f,
    glow: 0xffffff,
    glowAlpha: .9,
    second: 0x41506a,
  );
  @override
  CardInk get cover =>
      const CardInk(ink: 0x1e3350, second: 0x4a586e, accent: 0xad2666);
  @override
  (double, double) get coverRoom => (50, 430);
  @override
  (double, double) get ayahRoom => (40, 588);
  @override
  (double, double) get letterRoom => (44, 580);
  @override
  double get coverSize => 118;

  @override
  FilmNature get nature => around(NatureSound.birds);

  double get _down => mix(mix(0, 134, rise), 126, back);
  static const _street = 872.0;

  static (Rgb, double) _lime(Noise n, double x, double y) {
    final v =
        (n.fbm(x * .008, y * .011, 5) - .5) * .085 +
        (n.fbm(x * .06, y * .05, 3) - .5) * .03;
    final k = Rgb.hex(0xfffaf0)
        .mix(Rgb.hex(0xf3e3cd), smooth(200, 900, y + x * .5))
        .mix(Rgb.hex(0xe2cdb4), smooth(800, 1180, y + x * .4));
    return (k * (1 + v), 1);
  }

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      bakePixels(this, 'wall', box(-10, -150, 560, 1040), 1, 6, _lime),
      bake('doors', box(-10, 520, 560, 380), _doors, 2.4),
      bake('street', box(-10, _street - 14, 560, 250), _paving, 2.2),
      bake('vine', box(-20, 380, 580, 510), _stem, 2.2),
      for (int i = 0; i < 3; i++)
        bake('bloom$i', box(-40, 360, 620, 340), () => _bloom(i), 2),
      bake('dish', box(-80, -110, 160, 130), _dish, 3),
      bake('lemons', box(-60, -70, 120, 90), _lemons, 3),
      bake(
        'lantern',
        box(-40, -2, 80, 130),
        () => fanoos(
          glass: const [0x2c7f8f, 0xe5a93c, 0xb93a4e, 0xe5a93c, 0x2c7f8f],
        ),
        1.8,
      ),
    ]);
  }

  static const _left = 142.0, _right = 398.0, _half = 58.0, _top = 640.0;

  Path _arch(double x, double grow) => Path()
    ..moveTo(x - _half - grow, _street - 12)
    ..lineTo(x - _half - grow, _top + 44)
    ..cubicTo(
      x - _half - grow,
      _top + 4 - grow * .5,
      x - 26,
      _top - 8 - grow,
      x,
      _top - 26 - grow * 1.2,
    )
    ..cubicTo(
      x + 26,
      _top - 8 - grow,
      x + _half + grow,
      _top + 4 - grow * .5,
      x + _half + grow,
      _top + 44,
    )
    ..lineTo(x + _half + grow, _street - 12)
    ..close();

  void _doors() {
    for (final (x, k, tile) in const [
      (_left, [0x3f7fb8, 0x22598f, 0x143d68], 0x2a6fa8),
      (_right, [0x4f9a72, 0x2c7352, 0x184a37], 0x2f7d5a),
    ]) {
      // Tiles round the arch, then the wood.
      path(_arch(x, 17), 0xcdb79c);
      path(_arch(x, 16), 0xfdf5e4);
      final band = Path.combine(
        PathOperation.difference,
        _arch(x, 15),
        _arch(x, 3),
      );
      path(band, tile);
      for (final m in _arch(x, 9).computeMetrics()) {
        for (double l = 5; l < m.length; l += 13.4) {
          final q = m.getTangentForOffset(l)!.position;
          if (q.dy > _street - 16) continue;
          place(q.dx, q.dy, 1, 0, () {
            path(star(5.6, 8, .6), 0xfdf0cc);
            dot(0, 0, 1.6, 0xd0543a);
          });
        }
      }
      path(_arch(x, 3), 0x6b4a38);
      path(_arch(x, 0), grad(x - _half, 0, x + _half, 0, k));
      mask(_arch(x, 0), () {
        final r = Random(x.round());
        for (int i = 0; i < 130; i++) {
          final xx = x - _half + r.nextDouble() * _half * 2,
              y = _top - 20 + r.nextDouble() * 250;
          line(
            xx,
            y,
            xx + 1,
            y + 12 + r.nextDouble() * 30,
            i.isEven ? 0xffffff : 0x07182a,
            .8,
            .10,
          );
        }
        // Two leaves with panels.
        line(x, _top - 30, x, _street, blend(k[2], 0x000000, .3), 2.4);
        for (final s in const [-1.0, 1.0]) {
          for (final (y, h) in const [(694.0, 56.0), (760.0, 84.0)]) {
            final l = s < 0 ? x - 48 : x + 9;
            rect(l, y, 39, h, blend(k[1], k[2], .5));
            line(l, y + h, l + 39, y + h, k[0], 1.2, .8);
            line(l + 39, y, l + 39, y + h, k[0], 1.2, .8);
            line(l, y, l + 39, y, k[2], 1.4);
            place(l + 19.5, y + h / 2, 1, 0, () {
              path(star(14, 8, .72), k[0], 1.4, .9);
              path(star(7, 8, .62), k[0], 0, .8);
            });
          }
          for (int j = 0; j < 7; j++) {
            dot(x + s * 53, 700 + j * 23.0, 1.7, 0xe7bf78);
          }
          oval(x + s * 10, 752, 4.6, 5.6, 0xeec67e, 1.8);
          dot(x + s * 10, 746.4, 2.2, 0xffe6ac);
        }
      });
      path(_arch(x, 0), 0xffffff, 1, .3);
      // Its step.
      shade(x, _street + 4, 170, 16, .3, 5, 0x4a3524);
      rect(
        x - 78,
        _street - 14,
        156,
        16,
        grad(0, _street - 14, 0, _street + 2, [0xfff5e2, 0xd2b694]),
      );
      line(x - 78, _street - 13.4, x + 78, _street - 13.4, 0xffffff, 1.4);
    }
    // The wall's foot in ochre.
    for (final (a, b) in const [
      (-10.0, 58.0),
      (226.0, 314.0),
      (482.0, 550.0),
    ]) {
      rect(
        a,
        _street - 44,
        b - a,
        46,
        grad(0, _street - 44, 0, _street, [0xe2b478, 0xc98f58]),
      );
      line(a, _street - 44, b, _street - 44, 0xfff1d4, 1.4);
    }
  }

  void _paving() {
    rect(
      -10,
      _street,
      560,
      250,
      grad(0, _street, 0, _street + 130, [0xd9c3a4, 0xc3a884, 0xa08263]),
    );
    final r = Random(13);
    for (int j = 0; j < 7; j++) {
      final y = _street + 3 + j * j * 4.2 + j * 11, h = 13.0 + j * 7.5;
      for (double x = -30 + (j.isOdd ? 22 : 0); x < 560;) {
        final w = (38 + r.nextDouble() * 26) * (1 + j * .16);
        path(
          Path()..addRRect(
            RRect.fromRectAndRadius(
              box(x + 1.5, y + 1.5, w - 3, h - 3),
              Radius.circular(3.0 + j),
            ),
          ),
          [0xe9d6ba, 0xd3ba97, 0xc7aa84, 0xdcc6a6][r.nextInt(4)],
          0,
          .9,
        );
        line(x + 5, y + 3, x + w - 6, y + 2.6, 0xfff7e4, 1, .6);
        x += w;
      }
    }
    rect(
      -10,
      _street,
      560,
      18,
      grad(0, _street, 0, _street + 18, [0x4a3524, 0x4a3524], null, [.34, 0]),
    );
  }

  static const _wood = [
    'M 269 846 C 263 812 282 780 268 730 C 258 690 280 650 268 604 C 264 584 268 566 266 548',
    'M 268 660 C 240 610 190 590 130 566 C 90 550 50 556 4 532',
    'M 270 640 C 306 600 350 588 410 566 C 450 552 500 560 548 536',
    'M 266 560 C 240 530 200 516 160 506',
    'M 266 556 C 300 526 340 520 380 504',
  ];

  void _stem() {
    for (final (i, w) in const [9.0, 5.0, 5.0, 3.6, 3.6].indexed) {
      bough(_wood[i], w, 1.4, dark: 0x4a3028, mid: 0x7c5844, hi: 0xd0a27c);
    }
    // A clay pot between the doors.
    shade(270, _street + 2, 96, 14, .4, 5, 0x4a3524);
    path(
      'M 236 832 L 304 832 L 296 ${_street + 2} L 244 ${_street + 2} Z',
      grad(236, 0, 304, 0, [0xdc8a5a, 0xb95f3a, 0x8a4028]),
    );
    rect(
      231,
      824,
      78,
      11,
      grad(231, 0, 309, 0, [0xf0a878, 0xc9704a, 0x9a4c30]),
    );
    line(231, 824.6, 309, 824.6, 0xffd9b4, 1.2);
    for (int i = 0; i < 6; i++) {
      place(
        246 + i * 9.6,
        852,
        1,
        0,
        () => path('M 0 -5 L 4 0 L 0 5 L -4 0 Z', 0xffe1bd, 1, .7),
      );
    }
  }

  /// Bougainvillea: 0 leaves behind, 1 and 2 flowers.
  void _bloom(int depth) {
    final r = Random(60 + depth), places = <Offset>[];
    for (int i = 0; i < _wood.length; i++) {
      for (final m in d(_wood[i]).computeMetrics()) {
        for (
          double l = i == 0 ? m.length * .62 : m.length * .12;
          l < m.length;
          l += 9
        ) {
          places.add(m.getTangentForOffset(l)!.position);
        }
      }
    }
    for (int i = 0; i < places.length * [5, 4, 3][depth]; i++) {
      final o = places[i % places.length],
          a = r.nextDouble() * tau,
          q = sqrt(r.nextDouble()) * [40, 36, 30][depth];
      final x = o.dx + cos(a) * q * 1.15,
          y = o.dy + sin(a) * q * .82 + (sin(a) > 0 ? 6 : 0);
      if (depth == 0) {
        blade(
          x,
          y,
          13 + r.nextDouble() * 9,
          r.nextDouble() * tau,
          dark: 0x2f6a45,
          hi: 0x9bc46a,
          wide: 1.15,
        );
        continue;
      }
      if (r.nextInt(3) == 0 && depth == 1) {
        blade(
          x,
          y,
          12 + r.nextDouble() * 8,
          r.nextDouble() * tau,
          dark: 0x3a7a4a,
          hi: 0xb6d47c,
          wide: 1.15,
        );
        continue;
      }
      _bract(
        x,
        y,
        (depth == 1 ? .62 : .74) + r.nextDouble() * .3,
        r.nextDouble() * tau,
        depth == 1 ? const [0x9c1f62, 0xcf3d86] : const [0xd23c88, 0xf587b8],
      );
    }
  }

  /// Three papery leaves round a tiny white flower.
  void _bract(double x, double y, double z, double angle, List<int> k) =>
      place(x, y, z, angle, () {
        for (int i = 0; i < 3; i++) {
          place(0, 0, 1, tau * i / 3, () {
            path(
              'M 0 1 C -9 -3 -8 -14 0 -18 C 8 -14 9 -3 0 1 Z',
              grad(-7, -14, 7, 0, [k[1], k[0]]),
            );
            path(
              'M 0 0 L 0 -14 M 0 -5 L -4 -9 M 0 -5 L 4 -9',
              blend(k[1], 0xffffff, .35),
              .6,
              .7,
            );
          });
        }
        dot(0, 0, 2, 0xfff6da);
      });

  /// A dish under a woven cover.
  void _dish() {
    shade(2, 6, 120, 16, .4, 5, 0x4a3524);
    oval(0, 0, 60, 11, grad(-60, 0, 60, 0, [0xffffff, 0xe7eef2, 0xb7c7d0]));
    oval(0, -1.4, 52, 8, 0x2a6fa8, 1.4);
    oval(0, -2, 45, 7, 0xf3f7f8);
    const lid =
        'M -44 -3 C -44 -40 -24 -62 0 -70 C 24 -62 44 -40 44 -3 Q 0 9 -44 -3 Z';
    path(lid, grad(-44, 0, 44, 0, [0xf0c67e, 0xd99a4c, 0xa9682f]));
    mask(d(lid), () {
      for (int j = 0; j < 9; j++) {
        final y = -4.0 - j * 7.6,
            w = 46 * sqrt(max(0, 1 - pow((j * 7.6) / 74, 2)));
        path(
          'M ${-w} $y Q 0 ${y + 11} $w $y',
          j % 3 == 1
              ? 0xb93a4e
              : j % 3 == 2
              ? 0x2c7f6f
              : 0x8a5526,
          2.6,
          .85,
        );
      }
      for (int i = -7; i <= 7; i++) {
        path('M ${i * 6.6} 6 Q ${i * 5.4} -44 0 -72', 0x7a4a20, .8, .45);
      }
    });
    dot(0, -72, 5.4, radial(-1.6, -74, 7, [0xffe6ac, 0xb4702f]));
  }

  void _lemons() {
    shade(0, 6, 96, 14, .38, 4, 0x4a3524);
    for (final (x, y, a) in const [
      (-22.0, -30.0, .3),
      (0.0, -34.0, -.5),
      (21.0, -29.0, .8),
      (-10.0, -43.0, 1.2),
      (11.0, -44.0, .1),
    ]) {
      place(
        x,
        y,
        1,
        a,
        () => path(
          'M -15 0 C -12 -11 10 -12 13 -2 L 17 0 L 13 3 C 9 12 -12 11 -15 0 Z',
          radial(-4, -4, 20, [0xfff6a8, 0xffd63e, 0xe0a01e]),
        ),
      );
    }
    blade(-6, -46, 17, -.9);
    blade(16, -48, 15, 1.1);
    path(
      'M -42 -26 C -40 -4 -30 6 -20 7 L 20 7 C 30 6 40 -4 42 -26 Q 0 -16 -42 -26 Z',
      grad(-42, 0, 42, 0, [0xe2b06a, 0xb97c3c, 0x86521f]),
    );
    mask(
      d(
        'M -42 -26 C -40 -4 -30 6 -20 7 L 20 7 C 30 6 40 -4 42 -26 Q 0 -16 -42 -26 Z',
      ),
      () {
        for (int j = 0; j < 4; j++) {
          for (int i = -6; i < 7; i++) {
            path(
              'M ${i * 8.0 + (j.isOdd ? 4 : 0)} ${-22 + j * 8} q 4 5 8 0'
                  .replaceAllMapped(
                    RegExp(r'q ([\d.]+) ([\d.]+) ([\d.]+) ([\d.]+)'),
                    (m) =>
                        'Q ${i * 8.0 + (j.isOdd ? 4 : 0) + 4} ${-22 + j * 8 + 5} ${i * 8.0 + (j.isOdd ? 4 : 0) + 8} ${-22 + j * 8}',
                  ),
              0x6d4218,
              1.6,
              .7,
            );
          }
        }
      },
    );
    path('M -42 -26 Q 0 -16 42 -26', 0xffdc9c, 2.4);
  }

  void _steam(double x, double y) {
    for (int k = 0; k < 3; k++) {
      final f = (t * .16 + k / 3) % 1, a = sin(pi * f) * .5;
      final at = [
        for (int i = 0; i <= 8; i++)
          p(
            x +
                (k - 1) * 9 +
                (4 + 13 * f) * sin(i * .85 + t * 1.2 + k * 2) * (i / 8),
            y - 74 * f - i * 7.0 * (.5 + f),
          ),
      ];
      path(through(at), 0xffffff, 7 + 6 * f, a * .5);
      path(through(at), 0xffffff, 2.6 + 2 * f, a);
    }
  }

  @override
  void paintWorld() {
    final down = _down, wind = .6 * sin(t * .8) + .4 * sin(t * 1.7 + 1);
    group(() {
      c.translate(0, down);
      layer('wall');
      // The morning sun comes down the wall.
      final y = mix(330, 760, smooth(0, 1, life));
      path(
        Path()
          ..moveTo(-10, -160)
          ..lineTo(550, -160)
          ..lineTo(550, y - 60)
          ..lineTo(-10, y + 60)
          ..close(),
        grad(250, y - 140, 290, y + 30, [0xfff3cc, 0xffe9b4], null, [.50, .0]),
      );
      layer('doors');
      layer('street');
      // Shadows of the leaves on the wall.
      swayed('bloom0', 560, .02 * wind, .16);
      layer('vine');
      for (int i = 0; i < 3; i++) {
        group(() {
          c.translate(
            1.6 * sin(t * (.9 + i * .2) + i),
            1.1 * sin(t * (1.1 + i * .15) + i * 2),
          );
          swayed('bloom$i', 520, .010 * sin(t * .85 + i * .7) + .004 * wind);
        });
      }
      place(270, 624, .62, .07 * sin(t * 1.15), () {
        layer('lantern');
        lanternLight(.45, 2);
      });
      place(_left - 8, _street - 13, .92, 0, () => layer('lemons'));
      _steam(_right, _street - 84);
      place(_right, _street - 14, .92, 0, () => layer('dish'));
      // Now and then a petal comes loose among the flowers and drifts down to
      // the stones, where it stays.
      final r = Random(21);
      for (int i = 0; i < 40; i++) {
        final x0 = 30 + r.nextDouble() * 480,
            y1 = _street + 8 + r.nextDouble() * 70,
            from = -20 + r.nextDouble() * (duration + 18),
            phase = r.nextDouble() * tau;
        final f = min(1.0, (t - from) / 4.6);
        if (f <= 0) continue;
        final z = .55 * smooth(0, .09, f);
        place(
          x0 - 24 * f + 15 * sin(f * 8 + phase) * (1 - f),
          mix(560, y1, f * f * .4 + f * .6),
          z,
          f * 7 + phase,
          () => path('M 0 1 C -9 -3 -8 -14 0 -18 C 8 -14 9 -3 0 1 Z', 0xe4569c),
          z *
              (.3 + .7 * sin(f * 9 + phase).abs()) *
              mix(1, .6, smooth(.8, 1, f)),
        );
      }
    });
  }
}
