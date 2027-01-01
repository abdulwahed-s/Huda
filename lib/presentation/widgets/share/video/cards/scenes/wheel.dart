import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/film.dart';
import '../../engine/land.dart';
import '../../engine/noise.dart';
import '../../engine/plants.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/sky.dart';
import '../../engine/strokes.dart';
import '../../engine/water.dart';
import '../card_page.dart';
import 'scene_kit.dart';

/// A reward that did not stop: nobody is there, and the old water wheel turns
/// on. It lifts the river, jar by jar, and the water runs to the gardens.
class WheelPage extends CardPage {
  WheelPage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0x9a7b42,
          gleam: 0xfff2c8,
          ink: 0x17384a,
          accent: 0x9a4a1c,
          sheet: [0xf3f8ee, 0xd2e6df, 0x8ab9b8],
          night: false,
        ),
      );

  @override
  WordInk get words => const WordInk(
    ink: 0x123446,
    lit: 0xa63c12,
    glow: 0xffffff,
    glowAlpha: .85,
    second: 0x2c4c5b,
  );
  @override
  CardInk get cover =>
      const CardInk(ink: 0x143647, second: 0x35525f, accent: 0x9c4315);
  @override
  (double, double) get coverRoom => (50, 440);
  @override
  (double, double) get ayahRoom => (50, 580);
  @override
  (double, double) get letterRoom => (46, 580);
  @override
  double get coverSize => 112;

  @override
  FilmNature get nature => around(NatureSound.stream);

  double get _down => mix(mix(0, 108, rise), 96, back);

  static const _x = 176.0,
      _y = 720.0,
      _r = 146.0,
      _river = 822.0,
      _channel = 590.0;
  static const _jars = 20;
  double get _turn => t * .34;

  static double _mild(double x, double y) =>
      smooth(180, 380, y) * (1 - smooth(600, 680, y));

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      washSky('sky', box(-10, -130, 560, 900), const [
        (0, 0x8fc4cc),
        (.28, 0xb9dcd6),
        (.52, 0xe0eed9),
        (.7, 0xfbf0cf),
        (.86, 0xffdfae),
        (1, 0xfbcb95), //
      ], seed: 27),
      cloudBank(
        'cloud',
        box(-120, 160, 820, 520),
        seed: 77,
        light: 0xfffdf4,
        mid: 0xfbeeda,
        shade: 0xc9d8d2,
        cover: .56,
        size: .0085,
        stretch: 3.4,
        soft: .06,
        sun: (.5, .7),
        alpha: .85,
        where: _mild,
      ),
      mountains(
        'far',
        box(-10, 580, 560, 240),
        seed: 36,
        top: 716,
        peaks: const [
          Peak(420, 62, 120),
          Peak(140, 44, 120),
          Peak(540, 30, 60),
        ],
        light: 0xe6dcae,
        mid: 0xb3c0a0,
        shade: 0x82a39c,
        haze: 0xfdecc4,
        rough: 9,
        size: .013,
        sun: 1,
        hazeFrom: 20,
        hazeTo: 100,
      ),
      bake('gardens', box(-10, 660, 560, 180), _gardens, 2),
      bake('arches', box(-10, 560, 560, 300), _arches, 2.4),
      bake('stand', box(60, 640, 240, 220), _stand, 2.4),
      bake('wheel', box(-172, -172, 344, 344), _wheel, 2.4),
      bake('jar', box(-14, -14, 28, 28), _jar, 3),
      layWater(
        'river',
        260,
        const [(0, 0xcfe3d2), (.3, 0x86bdb8), (.7, 0x3f8b92), (1, 0x1f6272)],
        light: 0xfffbe6,
        dark: 0x1f5a66,
        seed: 5,
        calm: .8,
      ),
      bake('reeds', box(-60, 780, 660, 330), _reeds, 2),
    ]);
  }

  void _gardens() {
    meadow(
      (x) => 748 - 8 * sin(x * .012 + 1),
      const [0xd9d98c, 0xa7c178, 0x7da565],
      5,
      deep: 80,
      strokes: 700,
    );
    final r = Random(6);
    for (int j = 0; j < 2; j++) {
      for (int i = 0; i < 22; i++) {
        final x = r.nextDouble() * 580 - 20,
            y = 752 + j * 20 - 8 * sin(x * .012 + 1);
        roundTree(
          x,
          y + 4,
          24 + j * 12 + r.nextDouble() * 14,
          dark: j == 0 ? 0x6b8d62 : 0x3f7450,
          mid: j == 0 ? 0x9bb06c : 0x7aa557,
          hi: 0xf0e08c,
          seed: i + j * 40,
          wide: 1.1,
          fruit: i % 2 == 0 ? 0xf08a2c : null,
          side: 1,
        );
      }
    }
    for (final (x, h) in const [
      (372.0, 104.0),
      (392.0, 128.0),
      (414.0, 96.0),
      (510.0, 118.0),
      (530.0, 90.0),
      (22.0, 96.0),
      (4.0, 118.0),
    ]) {
      cypress(
        x,
        776,
        h,
        dark: 0x2f6450,
        mid: 0x5d925e,
        hi: 0xe2d985,
        seed: x.round(),
        side: 1,
      );
    }
  }

  /// The aqueduct that takes the water away to the right.
  void _arches() {
    final wall = Path()..addRect(box(196, _channel - 2, 360, 262));
    Path holes = Path();
    for (int i = 0; i < 4; i++) {
      final x = 262 + i * 92.0;
      holes = Path.combine(
        PathOperation.union,
        holes,
        Path()
          ..moveTo(x, 860)
          ..lineTo(x, 676)
          ..cubicTo(x, 634, x + 22, 622, x + 32, 614)
          ..cubicTo(x + 42, 622, x + 64, 634, x + 64, 676)
          ..lineTo(x + 64, 860)
          ..close(),
      );
    }
    final body = Path.combine(PathOperation.difference, wall, holes);
    path(body, grad(196, 0, 556, 0, [0xcfae7e, 0xe6c896, 0xf3dcae]));
    final r = Random(12);
    mask(body, () {
      for (int j = 0; j < 19; j++) {
        for (int i = -1; i < 14; i++) {
          final x = 196 + i * 29.0 + (j.isOdd ? 14 : 0),
              y = _channel + 8 + j * 14.0;
          path(
            Path()..addRRect(
              RRect.fromRectAndRadius(
                box(x + .8, y + .8, 27.4, 12.4),
                const Radius.circular(2),
              ),
            ),
            [0xf7e2b8, 0xb98f5e, 0xddbb88, 0xcfa875][r.nextInt(4)],
            0,
            .42,
          );
          line(x + 2, y + 1.8, x + 26, y + 1.8, 0xfff4d8, .8, .45);
        }
      }
      rect(
        196,
        780,
        360,
        90,
        grad(0, 760, 0, 860, [0x4a6a52, 0x4a6a52], null, [0, .55]),
      );
    });
    // Light on the right side of every pillar, dark under the arches.
    path(holes, 0x8a623c, 2.2, .7);
    group(() {
      c.clipPath(holes);
      c.translate(-5, -3);
      path(holes, 0x6a4a34, 10, .45);
    });
    // The channel on top.
    rect(
      190,
      _channel - 8,
      370,
      11,
      grad(0, _channel - 8, 0, _channel + 3, [0xfff0cc, 0xcda271]),
    );
    line(190, _channel - 7.4, 560, _channel - 7.4, 0xffffff, 1.2, .9);
    for (final (x, y, l) in const [
      (212.0, 610.0, 34.0),
      (330.0, 600.0, 26.0),
      (418.0, 602.0, 40.0),
      (512.0, 600.0, 30.0),
    ]) {
      // Ferns that hang from the wet stone.
      for (int i = 0; i < 6; i++) {
        final bend = (i - 2.5) * 5.0,
            long = l * (.55 + .45 * sin(i * 1.7 + x).abs());
        final f = d(
          'M ${x + 10 + i} ${y - 4} Q ${x + 10 + bend} ${y + long * .3} ${x + 10 + bend * 1.7} ${y + long}',
        );
        path(f, 0x55834c, 1);
        for (final m in f.computeMetrics()) {
          for (double q = 3; q < m.length; q += 3.4) {
            final o = m.getTangentForOffset(q)!,
                w = 6.4 * (1 - q / m.length) + 1.6;
            for (final side in const [-1.0, 1.0]) {
              blade(
                o.position.dx,
                o.position.dy,
                w,
                o.vector.direction + pi / 2 + side * 1.15,
                dark: 0x4a7c48,
                hi: 0xb9d27c,
              );
            }
          }
        }
      }
    }
  }

  /// The masonry that carries the axle.
  void _stand() {
    for (final (k, f) in [
      (
        [0xb58d5e, 0xe0be8c, 0xf2d8a8],
        'M 130 860 L 156 742 L 196 742 L 222 860 Z',
      ),
    ]) {
      path(f, grad(130, 0, 222, 0, k));
      final r = Random(4);
      mask(d(f), () {
        for (int j = 0; j < 9; j++) {
          for (int i = 0; i < 5; i++) {
            final x = 124 + i * 24.0 + (j.isOdd ? 12 : 0), y = 742.0 + j * 13;
            path(
              Path()..addRRect(
                RRect.fromRectAndRadius(
                  box(x + .8, y + .8, 22.4, 11.4),
                  const Radius.circular(2),
                ),
              ),
              [0xf7e2b8, 0xa9804f, 0xd6b27e][r.nextInt(3)],
              0,
              .5,
            );
          }
        }
      });
      path(f, 0x7a5634, 1, .5);
    }
    rect(150, 736, 52, 9, grad(150, 0, 202, 0, [0xcda271, 0xfff0cc]));
  }

  /// Rims, spokes and paddles in old, wet wood.
  void _wheel() {
    final wood = radial(30, -40, 210, const [0xc99763, 0x9a6b42, 0x6a452c]);
    for (int i = 0; i < 40; i++) {
      final a = tau * i / 40;
      place(0, 0, 1, a, () {
        rect(-3.4, -_r - 13, 6.8, 26, 0x5d3c27);
        rect(-3.4, -_r - 13, 2, 26, 0xc08f5e, .8);
      });
    }
    for (final (r, w) in const [
      (_r + 1, 7.0),
      (_r - 19, 5.0),
      (_r - 66, 4.4),
    ]) {
      dot(0, 0, r, 0, 0);
      oval(0, 0, r, r, 0x4a2f20, w + 1.8);
      oval(0, 0, r, r, wood, w);
      oval(0, 0, r + w * .24, r + w * .24, 0xf0cf98, .9, .6);
    }
    // Sixteen spokes, crossed as the old carpenters set them.
    for (int i = 0; i < 16; i++) {
      final a = tau * i / 16;
      for (final off in const [.17, -.17]) {
        final from = p(sin(a + off * 2.6) * 17, -cos(a + off * 2.6) * 17),
            to = p(sin(a) * (_r + 1), -cos(a) * (_r + 1));
        c.drawLine(from, to, brush(0x4a2f20, 4.4));
        c.drawLine(from, to, brush(off > 0 ? 0xa9774a : 0x8a5e3c, 3));
        c.drawLine(
          from + p(-.7, -.7),
          to + p(-.7, -.7),
          brush(0xe9c48c, .7, .55),
        );
      }
    }
    dot(0, 0, 22, 0x4a2f20);
    dot(0, 0, 20, radial(-5, -6, 28, const [0xd9a56c, 0x8a5e3c]));
    for (int i = 0; i < 8; i++) {
      place(0, 0, 1, tau * i / 8, () => line(0, -6, 0, -19, 0x5d3c27, 1.3, .8));
    }
    dot(0, 0, 7, 0x3d2a24);
    dot(0, 0, 4, 0xc9a26c);
  }

  void _jar() {
    path(
      'M -5 -10 L 5 -10 L 4.4 -7 C 11 -3 10 8 4 11 L -4 11 C -10 8 -11 -3 -4.4 -7 Z',
      grad(-9, 0, 9, 0, [0xb35f38, 0xe59a62, 0x9a4b2c]),
    );
    line(-5, -10, 5, -10, 0xffd0a0, 1.3);
    line(-8.4, 1, 8.4, 1, 0x7a3a22, 1.1, .6);
  }

  void _reeds() {
    final r = Random(33);
    double y(double x) =>
        944 -
        34 * smooth(150, -30, x) -
        44 * smooth(380, 560, x) +
        90 * exp(-pow((x - 255) / 100, 2).toDouble());
    grass(
      -60,
      190,
      (x) => y(x) + 34,
      210,
      3,
      const [0x2f6a4c, 0x5f9650, 0xb7c968],
      tall: 74,
      lean: .26,
      w: 2.6,
    );
    grass(
      350,
      610,
      (x) => y(x) + 34,
      230,
      4,
      const [0x2f6a4c, 0x6f9f52, 0xd2d472],
      tall: 82,
      lean: .26,
      w: 2.6,
    );
    for (int i = 0; i < 17; i++) {
      final x = i.isEven
              ? r.nextDouble() * 150 - 20
              : 410 + r.nextDouble() * 150,
          h = 86 + r.nextDouble() * 52,
          yy = y(x) + 20,
          b = r.nextDouble() * 14 - 7;
      path(
        'M $x $yy Q ${x + b * .3} ${yy - h * .5} ${x + b} ${yy - h}',
        0x5f8a4c,
        1.8,
      );
      path(
        'M ${x + b * .8} ${yy - h + 24} L ${x + b} ${yy - h + 4}',
        0x7a4a2c,
        6.4,
      );
      path(
        'M ${x + b * .8 - 1.4} ${yy - h + 24} L ${x + b - 1.4} ${yy - h + 4}',
        0xc08a54,
        1.6,
        .8,
      );
    }
    for (int i = 0; i < 26; i++) {
      final x = i.isEven
              ? r.nextDouble() * 180 - 20
              : 380 + r.nextDouble() * 170,
          yy = y(x) + r.nextDouble() * 10 - 10;
      blossom(
        x,
        yy,
        6 + r.nextDouble() * 4,
        r.nextDouble() * 6,
        turn: .74,
        k: const [
          [0xf0b23a, 0xffe58c, 0xfff9d8],
          [0xdfe8f6, 0xffffff, 0xffffff],
          [0xd86a8e, 0xffc6d6, 0xffffff],
        ][i % 3],
      );
    }
  }

  void _pour() {
    final s = Strokes(), r = Random(8);
    // Each jar tips at the top; its water falls into the channel.
    for (int i = 0; i < _jars; i++) {
      final a = (tau * i / _jars + _turn) % tau, up = a > pi ? a - tau : a;
      if (up < -.10 || up > .74) continue;
      final full = smooth(-.10, .12, up) * (1 - smooth(.44, .74, up));
      final x = _x + sin(up) * (_r + 2) + 8, y = _y - cos(up) * (_r + 2) + 2;
      for (int j = 0; j < 13; j++) {
        final f = (r.nextDouble() + t * 2.1) % 1,
            dx = 8 + 26 * f + r.nextDouble() * 7,
            y1 = mix(y, _channel - 7, f * f);
        if (y1 < y) continue;
        s.line(
          x + dx * .7,
          y1,
          x + dx * .7 + 2.4,
          min(_channel - 6, y1 + 5 + 9 * f),
          j % 4 == 0 ? 0x6fb7c4 : 0xf4ffff,
          1.1 + r.nextDouble() * 1.5,
          .75 * full,
        );
      }
    }
    // It runs along the channel, and thin threads fall over its edge.
    path(
      Path()
        ..moveTo(200, _channel - 5)
        ..lineTo(200, _channel - 9.4)
        ..lineTo(560, _channel - 9.4)
        ..lineTo(560, _channel - 5)
        ..close(),
      grad(200, 0, 560, 0, const [0xd6f0ee, 0x7cc0c8, 0xb8e2e0]),
      0,
      .95,
    );
    for (int i = 0; i < 90; i++) {
      final f = (r.nextDouble() + t * (.09 + .03 * r.nextDouble())) % 1,
          x = 206 + f * 350;
      s.line(
        x,
        _channel - 8.8 + (i % 4) * .9,
        x + 8 + r.nextDouble() * 16,
        _channel - 8.8 + (i % 4) * .9,
        i % 3 == 0 ? 0x4aa0b2 : 0xffffff,
        .9,
        .6,
      );
    }
    for (final (x, w) in const [
      (243.0, 5.0),
      (339.0, 3.0),
      (433.0, 6.0),
      (526.0, 4.0),
    ]) {
      for (int i = 0; i < 16; i++) {
        final f = (r.nextDouble() + t * 1.05) % 1,
            xx = x + (r.nextDouble() - .5) * w * (1 + f),
            y = _channel + 2 + (_river - _channel) * f * f;
        s.line(xx, y, xx, min(_river, y + 8 + 12 * f), 0xf6ffff, .9, .5);
      }
    }
    // The wheel lifts drops out of the river.
    for (int i = 0; i < 70; i++) {
      final f = (r.nextDouble() + t * .9) % 1,
          a = pi + .25 + r.nextDouble() * 1.1,
          x = _x + sin(a) * _r,
          from = _y - cos(a) * _r,
          y = from + (_river - from) * f * f;
      s.line(x, y, x, y + 4 + 5 * f, 0xf6ffff, 1, .55);
    }
    s.paint(this);
    for (int i = 0; i < 6; i++) {
      final x = _x - 92 + i * 36.0 + 5 * sin(t * 1.3 + i);
      oval(
        x,
        _river + 4 + 2 * sin(t * 1.7 + i * 2),
        27,
        6,
        radial(x, _river + 4, 27, [0xffffff, 0xf0fbf6], [.62, 0]),
      );
    }
  }

  @override
  void paintWorld() {
    final down = _down;
    group(() {
      c.translate(0, down * .5);
      layer('sky');
    });
    const sunX = 404.0;
    final sunY = 640 - 74 * life + down * .8;
    beams(sunX, sunY, 700, 0xfff8dc, .15, seed: 11);
    sunOrb(sunX, sunY, 28, core: 0xfffdf0, halo: 0xffe6ac, glow: .9);
    group(() {
      c.translate(t * 2 - 40, down * .58);
      layer('cloud');
    });
    group(() {
      c.translate(0, down * .88);
      layer('far');
    });
    group(() {
      c.translate(0, down);
      layer('gardens');
      water('river', _river);
      mirrored(
        'arches',
        foot: 822,
        y: _river,
        a: .34,
        rows: 38,
        squash: .8,
        shake: 1.2,
      );
      lightPath(
        sunX,
        _river,
        170,
        0xfff6d2,
        a: .5,
        narrow: 20,
        wide: 60,
        count: 70,
      );
      mask(
        Path()..addRect(box(-20, 520, 580, _river - 520 + 2)),
        () => layer('arches'),
      );
      rect(
        190,
        _river - 3,
        370,
        9,
        grad(0, _river - 3, 0, _river + 6, [0xf6fff8, 0xf6fff8], null, [.5, 0]),
      );
      // The back of the jars, the wheel, then those in front.
      mask(Path()..addRect(box(-20, 520, 580, _river - 520 + 3)), () {
        place(_x, _y, 1, _turn, () => layer('wheel'));
        for (int i = 0; i < _jars; i++) {
          final a = tau * i / _jars + _turn, up = (a + pi) % tau - pi;
          // A jar hangs upright until the top tips it.
          final tip = 1.9 * smooth(-.10, .34, up) * (1 - smooth(1.2, 2.9, up));
          place(
            _x + sin(a) * (_r + 2),
            _y - cos(a) * (_r + 2),
            .84,
            tip,
            () => layer('jar'),
          );
        }
        layer('stand');
        dot(_x, _y, 9, radial(_x - 3, _y - 3, 12, const [0xe9c48c, 0x6a452c]));
      });
      _pour();
      group(() {
        c.translate(0, down * .10);
        swayed('reeds', 980, -.018 * sin(t * .9) - .008 * sin(t * 2.0));
      });
    });
  }
}
