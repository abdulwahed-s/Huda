import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/film.dart';
import '../../engine/land.dart';
import '../../engine/noise.dart';
import '../../engine/plants.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/sky.dart';
import '../card_page.dart';
import 'scene_kit.dart';

/// Before a big decision: the road parts at an old tree, and mist lies over
/// both ways. It lifts, and there is good land on either side; no way is
/// marked out by a sign.
class CrossingPage extends CardPage {
  CrossingPage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0x9c8450,
          gleam: 0xfff0ca,
          ink: 0x263a3a,
          accent: 0x8f4320,
          sheet: [0xf4f4ea, 0xdbe2d6, 0xa3b5a8],
          night: false,
        ),
      );

  @override
  WordInk get words => const WordInk(
    ink: 0x233636,
    lit: 0xa5400f,
    glow: 0xffffff,
    glowAlpha: .9,
    second: 0x405452,
  );
  @override
  CardInk get cover =>
      const CardInk(ink: 0x243838, second: 0x4d605c, accent: 0x934314);
  @override
  (double, double) get coverRoom => (52, 430);
  @override
  (double, double) get ayahRoom => (44, 576);
  @override
  (double, double) get letterRoom => (42, 576);
  @override
  double get coverSize => 122;
  @override
  FilmNature get nature => around(NatureSound.leaves);

  double get _down => mix(mix(0, 122, rise), 112, back);
  double get _clear => e(1.5, duration * .9);
  static double _left(double x, double y) =>
      smooth(560, 690, y) *
      (1 - smooth(752, 822, y)) *
      (1 - smooth(120, 330, x));
  static double _right(double x, double y) =>
      smooth(560, 690, y) * (1 - smooth(752, 822, y)) * smooth(210, 420, x);

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      washSky('sky', box(-10, -180, 560, 1100), const [
        (0, 0xb3cbcb),
        (.30, 0xd0dfd6),
        (.54, 0xebeedd),
        (.68, 0xfbeed0),
        (.78, 0xffe2b4),
        (1, 0xffd9a4),
      ], seed: 211),
      mountains(
        'hills',
        box(-10, 520, 560, 170),
        seed: 23,
        top: 646,
        peaks: const [
          Peak(70, 58, 110),
          Peak(260, 26, 120),
          Peak(450, 66, 130),
        ],
        light: 0xc9d6bc,
        mid: 0x9db59f,
        shade: 0x7d9a92,
        haze: 0xf3ead0,
        rough: 8,
        sun: 1,
        hazeFrom: 10,
        hazeTo: 84,
      ),
      bake('land', box(-10, 620, 560, 490), _land, 2.2),
      bake('tree', box(120, 470, 310, 400), _tree, 2),
      cloudBank(
        'mist0',
        box(-240, 540, 640, 300),
        seed: 91,
        light: 0xffffff,
        mid: 0xf3f3ea,
        shade: 0xdbe3dc,
        cover: .20,
        size: .0070,
        stretch: 2.8,
        soft: .24,
        sun: (.5, -.8),
        alpha: 1,
        where: _left,
      ),
      cloudBank(
        'mist1',
        box(140, 540, 680, 300),
        seed: 92,
        light: 0xffffff,
        mid: 0xf3f3ea,
        shade: 0xdbe3dc,
        cover: .20,
        size: .0070,
        stretch: 2.8,
        soft: .24,
        sun: (.5, -.8),
        alpha: 1,
        where: _right,
      ),
    ]);
  }

  static double _crest(double x) => 664 + 9 * sin(x * .014 + .8);

  void _land() {
    meadow(
      _crest,
      const [0xd6dca6, 0xb3cb85, 0x87ad68, 0x5f8f56],
      7,
      deep: 330,
      strokes: 2600,
      z: 1.2,
    );
    final r = Random(12);
    // Left: gardens and a small town. Right: a lake between trees.
    for (final (x, y, w) in const [
      (28.0, 700.0, 70.0),
      (110.0, 706.0, 60.0),
      (60.0, 726.0, 90.0),
    ]) {
      for (int i = 0; i < 6; i++) {
        final yy = y + i * 3.6;
        path(
          'M ${x - w / 2} $yy Q $x ${yy - 3} ${x + w / 2} $yy',
          i.isEven ? 0x7f9f4c : 0xe3d68c,
          2,
          .8,
        );
      }
    }
    group(() {
      c.clipRect(box(18, 600, 118, 82));
      oldCity(
        5,
        684,
        wall: 0xf3dfba,
        dark: 0xcda880,
        rim: 0xffffff,
        z: .34,
        tall: .8,
        lit: 0,
        minarets: const [(92, 38)],
        domes: const [(66, 14)],
      );
    });
    oval(452, 704, 96, 10, 0x7f9f68, 0, .8);
    oval(
      452,
      703,
      92,
      8.6,
      grad(0, 694, 0, 712, const [0xfff0cc, 0xaad2d2, 0x78b2be]),
    );
    for (int i = 0; i < 14; i++) {
      final x = 372 + r.nextDouble() * 160, y = 698 + r.nextDouble() * 10;
      line(x, y, x + 8 + r.nextDouble() * 14, y, 0xffffff, 1, .7);
    }
    for (final (x, y, h) in const [
      (150.0, 700.0, 40.0),
      (12.0, 690.0, 44.0),
      (164.0, 722.0, 50.0),
      (356.0, 694.0, 40.0),
      (386.0, 688.0, 36.0),
      (520.0, 690.0, 44.0),
      (544.0, 734.0, 66.0),
      (346.0, 728.0, 52.0),
    ]) {
      x.round() % 3 == 0
          ? cypress(
              x,
              y,
              h * 1.4,
              dark: 0x3f7058,
              mid: 0x86a968,
              hi: 0xf4e8a8,
              seed: x.round(),
              side: 1,
            )
          : roundTree(
              x,
              y,
              h,
              dark: 0x4a7d58,
              mid: 0x96b86c,
              hi: 0xf6eda8,
              seed: x.round(),
              wide: 1.2,
              side: 1,
            );
    }
    // The road: one, then two.
    final road = d(
      'M 120 1110 C 150 1010 196 930 216 872 C 206 832 150 806 116 780 C 86 756 118 740 112 722 C 108 708 84 704 92 690 C 94 684 98 680 100 676 L 107 676 C 105 682 104 686 105 691 C 104 702 130 708 134 724 C 138 742 122 756 144 772 C 182 800 246 806 270 838 C 296 806 356 800 394 772 C 418 752 396 742 402 726 C 408 712 430 712 428 698 L 440 698 C 444 712 428 720 428 730 C 430 744 452 756 424 782 C 392 810 336 832 326 872 C 344 930 394 1010 424 1110 Z',
    );
    path(road.shift(const Offset(0, 2)), 0x6f7f48, 6, .55);
    path(
      road,
      grad(0, 676, 0, 1060, const [0xfff3d4, 0xf6dfb2, 0xe6c490, 0xd0a872]),
    );
    mask(road, () {
      for (int i = 0; i < 420; i++) {
        final y = 690 + pow(r.nextDouble(), .7) * 400,
            x = r.nextDouble() * 540,
            z = .3 + (y - 680) / 300;
        oval(
          x,
          y.toDouble(),
          5 * z,
          1.7 * z,
          i.isEven ? 0xfff8e4 : 0xb58c5c,
          0,
          .32,
        );
      }
      for (final s in const [-1.0, 1.0]) {
        path(
          'M ${270 + s * 54} 1110 C ${270 + s * 40} 1000 ${270 + s * 26} 920 ${270 + s * 30} 868 C ${270 + s * 44} 820 ${270 + s * 104} 800 ${270 + s * 142} 772',
          0xb58c5c,
          4,
          .22,
        );
      }
    });
    for (int i = 0; i < 160; i++) {
      final x = r.nextDouble() * 560 - 10,
          y = 760 + r.nextDouble() * 270,
          z = .5 + (y - 750) / 200;
      if (road.contains(p(x, y)) ||
          road.contains(p(x + 6, y - 4)) ||
          road.contains(p(x - 6, y))) {
        continue;
      }
      path('M $x $y L ${x + 1} ${y - 12 * z}', 0x5a8a4c, 1.2 * z);
      if (i % 2 == 0) {
        blossom(
          x + 1,
          y - 13 * z,
          5 * z,
          i * 1.0,
          turn: .74,
          k: const [
            [0xe6a03a, 0xffdc80, 0xfff6cc],
            [0xdfe2f0, 0xffffff, 0xffffff],
            [0xd8687e, 0xffaab4, 0xffe4e4],
          ][i ~/ 2 % 3],
        );
      }
    }
  }

  void _tree() {
    shade(280, 850, 230, 26, .34, 9, 0x2a3a2c);
    // A low stone to sit on, and the trunk.
    path(
      'M 206 852 C 200 832 214 824 236 826 C 256 826 262 838 258 852 C 248 862 214 862 206 852 Z',
      grad(0, 824, 0, 860, const [0xf6f0de, 0xbfbdac, 0x868a80]),
    );
    bough(
      'M 300 862 C 288 820 296 780 284 726',
      24,
      13,
      dark: 0x4a3a30,
      mid: 0x86684e,
      hi: 0xe8c99c,
    );
    bough(
      'M 278 862 C 282 826 274 782 281 728',
      19,
      12,
      dark: 0x4a3a30,
      mid: 0x86684e,
      hi: 0xe8c99c,
    );
    for (final f in const [
      'M 282 740 C 268 700 226 690 196 664',
      'M 284 738 C 292 700 330 688 358 660',
      'M 283 736 C 280 690 262 650 250 610',
      'M 284 736 C 296 690 306 660 316 616',
    ]) {
      bough(f, 11, 3, dark: 0x4a3a30, mid: 0x86684e, hi: 0xe8c99c);
    }
    final r = Random(8);
    for (int i = 0; i < 150; i++) {
      final a = i * 2.39996,
          l = sqrt((i + .5) / 150),
          x = 277 + cos(a) * l * 128,
          y = 620 + sin(a) * l * (sin(a) < 0 ? 112 : 66);
      final sun = clamp((x - 277) / 260 + .5 - (y - 620) / 240);
      for (int j = 0; j < 9; j++) {
        final b = r.nextDouble() * tau, q = sqrt(r.nextDouble()) * 17;
        blade(
          x + cos(b) * q,
          y + sin(b) * q * .85,
          11 + r.nextDouble() * 6,
          r.nextDouble() * tau,
          dark: blend(0x2f5f44, 0x5f8f4c, sun),
          hi: blend(0x6f9f5c, 0xf0e28c, sun),
          wide: 1.15,
        );
      }
    }
  }

  @override
  void paintWorld() {
    final down = _down, clear = _clear;
    group(() {
      c.translate(0, down * .5);
      layer('sky');
    });
    dot(
      400,
      640 + down * .8,
      340,
      radial(
        400,
        640 + down * .8,
        340,
        const [0xfff8dc, 0xffe8b4, 0xffe8b4],
        [.40 + .45 * clear, .14, 0],
      ),
    );
    group(() {
      c.translate(0, down * .96);
      layer('hills');
    });
    group(() {
      c.translate(0, down);
      layer('land');
      // The mist goes up and thins, on both sides alike.
      for (final (i, s) in const [(0, -1.0), (1, 1.0)]) {
        group(() {
          c.translate(
            s * (16 * sin(t * .22 + i * 2) + 150 * clear),
            -58 * clear + 4 * sin(t * .35 + i),
          );
          layer('mist$i', (1 - clear) * .96);
        });
      }
      rect(
        -10,
        640,
        560,
        470,
        radial(400, 640, 520, const [0xfff2c4, 0xffe6a8], [.30 * clear, 0]),
      );
      swayed('tree', 858, .011 * sin(t * .9) + .005 * sin(t * 2.1));
      // A few leaves let go.
      final r = Random(5);
      for (int i = 0; i < 9; i++) {
        final long = 6.5 + r.nextDouble() * 4,
            f = (r.nextDouble() + t / long) % 1,
            x0 = 190 + r.nextDouble() * 180;
        final x = x0 - 70 * f + 13 * sin(f * 11 + i),
            y = 660 + 205 * f,
            spin = f * 13 + i;
        place(
          x,
          y,
          1,
          spin,
          () => path(
            'M 0 -6 C 5 -3 4 4 0 6 C -4 4 -5 -3 0 -6 Z',
            i.isEven ? 0xc9c05c : 0x8fae58,
          ),
          smooth(0, .08, f) * (1 - smooth(.93, 1, f)),
        );
      }
    });
    farBirds(
      120,
      470 + down * .7,
      k: 0x4a5f5c,
      count: 5,
      z: .6,
      a: .7,
      away: 20 * life,
    );
  }
}
