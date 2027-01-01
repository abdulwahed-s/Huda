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
import '../card_page.dart';
import 'scene_kit.dart';

/// A debt like a mountain: it stands cold and blue before us. The first light
/// touches its summit and comes down, all the way; the mist at its foot opens,
/// and there are a stream and a way through.
class SummitPage extends CardPage {
  SummitPage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xb88a50,
          gleam: 0xffe9c0,
          ink: 0x22304e,
          accent: 0x9a4418,
          sheet: [0xeef1f2, 0xccd6de, 0x8ea2ba],
          night: false,
        ),
      );

  @override
  WordInk get words => const WordInk(
    ink: 0x1f2c4a,
    lit: 0xa83e10,
    glow: 0xffffff,
    glowAlpha: .9,
    second: 0x39486a,
  );
  @override
  CardInk get cover =>
      const CardInk(ink: 0x202d4b, second: 0x45536f, accent: 0x9a4212);
  @override
  (double, double) get coverRoom => (50, 400);
  @override
  (double, double) get ayahRoom => (40, 560);
  @override
  (double, double) get letterRoom => (42, 560);
  @override
  double get coverSize => 108;
  @override
  FilmNature get nature => around(NatureSound.stream);

  double get _down => mix(mix(0, 158, rise), 150, back);
  double get _day => e(1, duration * .92);
  static double _low(double x, double y) =>
      smooth(600, 690, y) *
      (1 - smooth(736, 800, y)) *
      smooth(-180, 60, x) *
      (1 - smooth(500, 740, x));

  static const _peaks = [
    Peak(280, 184, 98, 1.2),
    Peak(146, 84, 84, 1.2),
    Peak(424, 92, 88, 1.2),
    Peak(534, 50, 60, 1.2),
    Peak(14, 44, 70, 1.2),
  ];

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      washSky('cold', box(-10, -210, 560, 1120), const [
        (0, 0x8fa8c6),
        (.28, 0xb9c9d8),
        (.52, 0xdfe3e2),
        (.68, 0xf3e4d4),
        (.80, 0xf6cfb4),
        (1, 0xeab89c),
      ], seed: 191),
      washSky('warm', box(-10, -210, 560, 1120), const [
        (0, 0x86b4d8),
        (.28, 0xb8d5e2),
        (.52, 0xeaf0e2),
        (.68, 0xfff0c8),
        (.80, 0xffdc9c),
        (1, 0xffc47c),
      ], seed: 192),
      mountains(
        'blue',
        box(-10, 400, 560, 390),
        seed: 35,
        top: 716,
        peaks: _peaks,
        light: 0x8b9cb8,
        mid: 0x5f7396,
        shade: 0x3a4a70,
        haze: 0xc9ccd2,
        rough: 28,
        size: .021,
        foot: 800,
        sun: 1,
        hazeFrom: 130,
        hazeTo: 270,
        hazeMost: .85,
        snow: 88,
        scale: 2,
        snowLight: 0xdfe6f0,
        snowShade: 0x8fa3c4,
      ),
      mountains(
        'gold',
        box(-10, 400, 560, 390),
        seed: 35,
        top: 716,
        peaks: _peaks,
        light: 0xffd9a0,
        mid: 0xcf9a72,
        shade: 0x6f6a8c,
        haze: 0xf6dfb8,
        rough: 28,
        size: .021,
        foot: 800,
        sun: 1,
        hazeFrom: 130,
        hazeTo: 270,
        hazeMost: .85,
        snow: 88,
        scale: 2,
        snowLight: 0xfff4d8,
        snowShade: 0xb7a6bc,
      ),
      bake('foot', box(-10, 660, 560, 460), _foot, 2),
      cloudBank(
        'mist',
        box(-180, 580, 920, 230),
        seed: 57,
        light: 0xffffff,
        mid: 0xeef0f2,
        shade: 0xcfd8e2,
        cover: .40,
        size: .0074,
        stretch: 3.0,
        soft: .20,
        sun: (.4, -.8),
        alpha: .95,
        where: _low,
      ),
    ]);
  }

  static double _ground(double x) =>
      722 -
      16 * exp(-pow((x - 70) / 110, 2).toDouble()) -
      12 * exp(-pow((x - 480) / 120, 2).toDouble());

  void _foot() {
    // The green foot of the mountain, a stream out of its middle and a path.
    meadow(
      _ground,
      const [0xc6cf94, 0x97b472, 0x6d985c, 0x4a7a50],
      12,
      deep: 300,
      strokes: 2400,
      z: 1.2,
    );
    final r = Random(6);
    final bed = d(
      'M 283 716 C 286 734 262 744 268 762 C 276 786 318 792 306 826 C 292 866 214 880 206 946 C 202 990 214 1040 220 1110 L 372 1110 C 356 1040 332 1000 346 950 C 362 900 392 868 384 824 C 376 790 316 782 300 758 C 288 742 292 732 288 716 Z',
    );
    path(bed.shift(const Offset(-2, -2)), 0x53764a, 7, .7);
    path(
      bed,
      grad(0, 716, 0, 1050, const [0xe6eee6, 0x9ccad4, 0x5b9fc0, 0x3a7aa4]),
    );
    for (int i = 0; i < 46; i++) {
      final y = 744 + pow(r.nextDouble(), .8) * 300,
          s = r.nextBool() ? 1.0 : -1.0,
          m = _mid(y.toDouble()),
          w = _half(y.toDouble());
      place(
        m + s * (w + 3 + r.nextDouble() * 8),
        y.toDouble(),
        .4 + (y - 740) / 260,
        0,
        () {
          path(
            'M -11 3 C -12 -5 -5 -9 1 -8 C 9 -8 13 -2 11 4 C 6 7 -7 7 -11 3 Z',
            grad(0, -9, 0, 7, const [0xf4f0e2, 0xb5b3aa, 0x7f8480]),
          );
        },
      );
    }
    for (int i = 0; i < 26; i++) {
      final s = i.isEven,
          x = s ? r.nextDouble() * 186 : 372 + r.nextDouble() * 170,
          y = _ground(x) + 10 + r.nextDouble() * 58,
          h = 32 + (y - 716) * .9;
      i % 3 == 0
          ? roundTree(
              x,
              y,
              h,
              dark: 0x3f6f54,
              mid: 0x86ab66,
              hi: 0xf2e6a0,
              seed: i,
              side: 1,
            )
          : cypress(
              x,
              y,
              h * 1.25,
              dark: 0x2f5f50,
              mid: 0x6f9a62,
              hi: 0xe6dc98,
              seed: i,
              side: 1,
            );
    }
    for (int i = 0; i < 130; i++) {
      final x = r.nextDouble() * 560 - 10,
          y = 800 + r.nextDouble() * 220,
          z = .6 + (y - 790) / 190;
      if ((x - _mid(y)).abs() < _half(y) + 14) continue;
      path('M $x $y L ${x + 1} ${y - 13 * z}', 0x4f8450, 1.3 * z);
      blossom(
        x + 1,
        y - 14 * z,
        5.2 * z,
        i * 1.0,
        turn: .74,
        k: const [
          [0xe6a03a, 0xffdc80, 0xfff6cc],
          [0xdfe2f0, 0xffffff, 0xffffff],
          [0xb86ab0, 0xe6b0dc, 0xfbe6f6],
        ][i % 3],
      );
    }
  }

  static const _course = [
    (716.0, 285.0, 2.0),
    (762.0, 284.0, 15.0),
    (800.0, 330.0, 26.0),
    (826.0, 345.0, 38.0),
    (880.0, 300.0, 62.0),
    (946.0, 276.0, 70.0),
    (1040.0, 288.0, 74.0),
    (1200.0, 292.0, 76.0),
  ];
  static (double, double) _at(double y) {
    for (int i = 1; i < _course.length; i++) {
      final (y0, x0, w0) = _course[i - 1];
      final (y1, x1, w1) = _course[i];
      if (y <= y1) {
        final f = smooth(0, 1, ((y - y0) / (y1 - y0)).clamp(0, 1));
        return (mix(x0, x1, f), mix(w0, w1, f));
      }
    }
    return (290, 76);
  }

  static double _mid(double y) => _at(y).$1;
  static double _half(double y) => _at(y).$2;

  @override
  void paintWorld() {
    final down = _down, day = _day, edge = mix(440, 830, day);
    group(() {
      c.translate(0, down * .5);
      layer('cold');
      layer('warm', day);
    });
    group(() {
      c.translate(0, down * .95);
      layer('blue');
      // The light comes down the mountain.
      final area = box(-10, 400, 560, 390);
      c.saveLayer(area, Paint());
      layer('gold');
      c.drawRect(
        area,
        Paint()
          ..blendMode = BlendMode.dstIn
          ..shader = grad(
            0,
            edge - 110,
            0,
            edge + 26,
            const [0xffffff, 0xffffff],
            null,
            const [1, 0],
          ),
      );
      c.restore();
    });
    group(() {
      c.translate(0, down);
      layer('foot');
      // It is still in the shade there, until the light arrives.
      final reach = smooth(690, 800, edge);
      rect(
        -10,
        690,
        560,
        420,
        grad(
          0,
          690,
          0,
          760,
          const [0x3f5478, 0x3f5478],
          null,
          [0, .46 * (1 - reach)],
        ),
      );
      final s = Strokes(), r = Random(9);
      for (int i = 0; i < 90; i++) {
        final f = (r.nextDouble() + t * (.05 + .03 * r.nextDouble())) % 1,
            y = 728 + 300 * pow(f, 1.4),
            w = _half(y.toDouble()),
            x = _mid(y.toDouble()) + (r.nextDouble() - .5) * 1.7 * w;
        s.line(
          x - 3 - w * .16,
          y.toDouble(),
          x + 3 + w * .16,
          y.toDouble() + 1.2,
          i % 4 == 0 ? 0x3f86aa : 0xf2fbff,
          .6 + w * .012,
          .5 * sin(pi * f),
        );
      }
      s.paint(this);
      rect(
        -10,
        690,
        560,
        420,
        radial(300, 700, 420, const [0xfff0c0, 0xffe09a], [.26 * reach, 0]),
      );
      // The mist opens to both sides.
      rect(
        -10,
        640,
        560,
        140,
        grad(
          0,
          640,
          0,
          780,
          const [0xffffff, 0xffffff, 0xffffff],
          null,
          [0, .82 * (1 - day), 0],
        ),
      );
      for (final side in const [-1.0, 1.0]) {
        group(() {
          c.translate(
            270 + side * (90 + 420 * day) + side * 6 * sin(t * .3),
            6 * sin(t * .4 + side),
          );
          c.scale(side, 1);
          c.translate(-270, 0);
          layer('mist', 1 - .55 * smooth(.7, 1, day));
        });
      }
    });
    farBirds(
      150,
      392 + down * .6,
      k: 0x3f4f70,
      count: 6,
      z: .62,
      a: .7,
      away: 18 * life,
    );
  }
}
