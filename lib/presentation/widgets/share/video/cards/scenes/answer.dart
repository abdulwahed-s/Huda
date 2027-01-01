import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/film.dart';
import '../../engine/land.dart';
import '../../engine/lanterns.dart';
import '../../engine/noise.dart';
import '../../engine/plants.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/sky.dart';
import '../card_page.dart';
import 'scene_kit.dart';

/// The answer to "I love you for Allah's sake": the same valley, seen from
/// the other house. Over there the window of the first card is lit, here a
/// lamp stands on the wall, and the morning comes for both.
class AnswerPage extends CardPage {
  AnswerPage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xa8654f,
          gleam: 0xffe0b0,
          ink: 0xfff4ea,
          accent: 0xffd2a6,
          sheet: [0x5d3a66, 0x412a58, 0x241a42],
          night: true,
        ),
      );

  static const _shade = 0x24123c;

  @override
  WordInk get words => const WordInk(
    ink: 0xfff6ec,
    lit: 0xffd894,
    glow: 0xffb878,
    glowAlpha: .28,
    second: 0xf6e3e2,
    shadow: 18,
    shadowColor: _shade,
  );
  @override
  CardInk get cover => const CardInk(
    ink: 0xfff6ea,
    second: 0xf3e0e2,
    accent: 0xffd6a4,
    shadow: _shade,
  );
  @override
  (double, double) get coverRoom => (50, 440);
  @override
  (double, double) get ayahRoom => (46, 596);
  @override
  (double, double) get letterRoom => (50, 580);
  @override
  double get coverSize => 104;

  @override
  FilmNature get nature => around(NatureSound.birds);

  double get _down => mix(mix(0, 132, rise), 112, back);
  double get _dawn => e(2, duration * .97);

  static double _low(double x, double y) =>
      smooth(300, 460, y) * (1 - smooth(600, 670, y));
  static double _valley(double x, double y) =>
      smooth(700, 736, y) * (1 - smooth(772, 830, y));

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      washSky(
        'night',
        box(-10, -150, 560, 960),
        const [
          (0, 0x1a1746),
          (.3, 0x33265f),
          (.55, 0x5d3a78),
          (.74, 0x99567f),
          (.88, 0xd2797f),
          (1, 0xf0a184), //
        ],
        seed: 91,
        stroke: 0xe8d0ff,
        strokeAlpha: .035,
      ),
      washSky(
        'dawn',
        box(-10, -150, 560, 960),
        const [
          (0, 0x332f66),
          (.32, 0x523c7a),
          (.56, 0x7d4a80),
          (.71, 0xa65c80),
          (.80, 0xe08480),
          (.90, 0xffbd90),
          (1, 0xffe4b4), //
        ],
        seed: 92,
        stroke: 0xffe6da,
        strokeAlpha: .05,
      ),
      starSheet('stars', box(0, -60, 540, 640), seed: 37, count: 250),
      cloudBank(
        'cloud',
        box(-140, 280, 860, 420),
        seed: 62,
        light: 0xb87c90,
        mid: 0x94587f,
        shade: 0x5d3a6e,
        cover: .55,
        size: .0092,
        stretch: 4.4,
        soft: .055,
        sun: (.3, .95),
        alpha: .88,
        where: _low,
      ),
      mountains(
        'far',
        box(-10, 560, 560, 220),
        seed: 58,
        top: 678,
        peaks: const [
          Peak(420, 70, 130, 1.4),
          Peak(220, 36, 100),
          Peak(560, 40, 60),
        ],
        light: 0xe79a92,
        mid: 0xa96a8c,
        shade: 0x6b4a7c,
        haze: 0xf6b196,
        rough: 16,
        size: .018,
        sun: 1,
        hazeFrom: 24,
        hazeTo: 110,
      ),
      bake('hill', box(-10, 600, 560, 260), _hill, 2.4),
      cloudBank(
        'mist',
        box(-240, 690, 1060, 150),
        seed: 15,
        light: 0xffe6d2,
        mid: 0xf2bcae,
        shade: 0xc88fa2,
        cover: .40,
        size: .016,
        stretch: 6,
        soft: .16,
        sun: (0, -1),
        alpha: .75,
        where: _valley,
      ),
      bake('terrace', box(-20, 800, 580, 320), _terrace, 2.2),
      bake('glass', box(-30, -70, 60, 80), _glass, 3),
      bake(
        'lantern',
        box(-40, -2, 80, 130),
        () => fanoos(
          glass: const [0xc8433c, 0xf0a23a, 0xf7cf72, 0xf0a23a, 0xc8433c],
        ),
        2.4,
      ),
      bake('jasmine', box(300, 640, 270, 320), _jasmine, 2.2),
    ]);
  }

  static double _crest(double x) =>
      716 - 62 * exp(-pow((x - 150) / 130, 2).toDouble()) + 5 * sin(x * .03);
  static const _wx = 152.0, _wy = 622.0;

  /// The other side: the house with the wide arched window on its hill.
  void _hill() {
    meadow(
      _crest,
      const [0x9a5f86, 0x744a78, 0x523865],
      3,
      deep: 110,
      hi: 0xf2b2a0,
      lo: 0x3d2a56,
      strokes: 800,
    );
    final r = Random(7);
    for (int i = 0; i < 46; i++) {
      final x = r.nextDouble() * 560 - 10;
      if ((x - _wx).abs() < 46) continue;
      roundTree(
        x,
        _crest(x) + 4 + r.nextDouble() * 34,
        14 + r.nextDouble() * 13,
        dark: 0x3f2c5a,
        mid: 0x6b4676,
        hi: 0xd98f8c,
        seed: i,
        wide: 1.25,
        side: 1,
      );
    }
    for (final (x, h) in const [
      (96.0, 44.0),
      (108.0, 56.0),
      (206.0, 52.0),
      (219.0, 40.0),
    ]) {
      cypress(
        x,
        _crest(x) + 4,
        h,
        dark: 0x35254f,
        mid: 0x5d3e6c,
        hi: 0xd08a8c,
        seed: x.round(),
        side: 1,
      );
    }
    // Its walls; the window is the one of the first card.
    rect(
      _wx - 32,
      _wy - 14,
      64,
      50,
      grad(_wx - 32, 0, _wx + 32, 0, [0x7a4c78, 0xa9688a, 0xd08a90]),
    );
    rect(_wx - 36, _wy - 18, 72, 5, 0xe2a298);
    rect(
      _wx + 14,
      _wy - 34,
      16,
      17,
      grad(_wx + 14, 0, _wx + 30, 0, [0x8a5480, 0xc07f8c]),
    );
    rect(_wx + 12, _wy - 37, 20, 4, 0xe2a298);
    path(
      'M ${_wx - 15} ${_wy + 22} L ${_wx - 15} ${_wy + 4} Q ${_wx - 14} ${_wy - 6} $_wx ${_wy - 10} Q ${_wx + 14} ${_wy - 6} ${_wx + 15} ${_wy + 4} L ${_wx + 15} ${_wy + 22} Z',
      0x5d3350,
    );
  }

  void _terrace() {
    // A low wall of pale stone; the lamp stands on it.
    rect(
      -20,
      846,
      580,
      280,
      grad(0, 846, 0, 1040, [0xa9707c, 0x7a4d6c, 0x4a3054]),
    );
    final r = Random(19);
    for (int j = 0; j < 6; j++) {
      for (int i = -1; i < 9; i++) {
        final x = i * 76.0 + (j.isOdd ? 38 : 0) - 10, y = 868.0 + j * 30;
        path(
          Path()..addRRect(
            RRect.fromRectAndRadius(
              box(x + 1.5, y + 1.5, 73, 27),
              const Radius.circular(5),
            ),
          ),
          [0xc98a8c, 0x6b4466, 0x99647a][r.nextInt(3)],
          0,
          .45,
        );
        line(x + 6, y + 3.4, x + 70, y + 3.2, 0xffd4c0, 1, .4);
      }
    }
    rect(
      -20,
      838,
      580,
      30,
      grad(0, 838, 0, 868, [0xffdcc4, 0xd9a09a, 0x9c6a7c]),
    );
    line(-20, 838.8, 560, 838.8, 0xfff2e2, 2, .9);
    for (int i = 0; i < 260; i++) {
      final x = r.nextDouble() * 580 - 20, y = 841 + r.nextDouble() * 25;
      line(
        x,
        y,
        x + 5 + r.nextDouble() * 18,
        y,
        i.isEven ? 0xffffff : 0x7a4d5c,
        .7,
        .18,
      );
    }
    rect(
      -20,
      868,
      580,
      16,
      grad(0, 868, 0, 884, [0x2a1838, 0x2a1838], null, [.5, 0]),
    );
  }

  void _glass() {
    shade(2, 1, 52, 9, .4, 3, 0x3a1c30);
    oval(0, 0, 24, 5, grad(-24, 0, 24, 0, [0xffe6c0, 0xd49a6a]));
    path(
      'M -13 -40 C -8 -28 -8 -22 -12 -12 C -14 -5 -8 -2 0 -2 C 8 -2 14 -5 12 -12 C 8 -22 8 -28 13 -40 Z',
      grad(-13, 0, 13, 0, [0xb0421c, 0xf08a34, 0xc2561f]),
    );
    path(
      'M -13 -40 C -8 -28 -8 -22 -12 -12 C -14 -5 -8 -2 0 -2 C 8 -2 14 -5 12 -12 C 8 -22 8 -28 13 -40',
      0xffffff,
      1.2,
      .65,
    );
    path('M -14 -48 L -13 -40 L 13 -40 L 14 -48', 0xffffff, 1.2, .6);
    oval(0, -40, 13, 2.6, 0xffb35c);
    oval(0, -48, 14, 2.8, 0xffffff, 1.2, .7);
    line(-8, -36, -6, -26, 0xffffff, 2, .6);
    blade(3, -40, 12, .5, dark: 0x3f7a4a, hi: 0xa7cf74);
    blade(1, -40, 11, -.5, dark: 0x3f7a4a, hi: 0xa7cf74);
  }

  void _jasmine() {
    final at = [
      ...bough(
        'M 566 840 C 530 800 540 760 500 736 C 470 718 440 724 404 700',
        6,
        1.4,
        dark: 0x3a2338,
        mid: 0x6a4450,
        hi: 0xd09a8c,
      ),
      ...bough(
        'M 540 790 C 510 790 480 800 452 790 C 430 782 416 792 392 784',
        4,
        1.2,
        dark: 0x3a2338,
        mid: 0x6a4450,
        hi: 0xd09a8c,
      ),
      ...bough(
        'M 556 822 C 540 740 560 700 540 664',
        4,
        1.2,
        dark: 0x3a2338,
        mid: 0x6a4450,
        hi: 0xd09a8c,
      ),
    ];
    final r = Random(24);
    for (int i = 0; i < 120; i++) {
      final (o, a) = at[r.nextInt(at.length)];
      blade(
        o.dx,
        o.dy,
        13 + r.nextDouble() * 11,
        a + (i.isEven ? 1.0 : 2.3) + r.nextDouble() * .9,
        dark: 0x2f5248,
        hi: 0xa3b183,
      );
    }
    for (int i = 0; i < 66; i++) {
      final (o, _) = at[r.nextInt(at.length)];
      blossom(
        o.dx + r.nextDouble() * 24 - 12,
        o.dy + r.nextDouble() * 22 - 11,
        5.4 + r.nextDouble() * 3.4,
        r.nextDouble() * 6,
        turn: .8,
        k: const [0xf3bfc4, 0xfff3ee, 0xffffff],
        heart: 0xf0b45c,
      );
    }
  }

  @override
  void paintWorld() {
    final down = _down, dawn = _dawn;
    group(() {
      c.translate(0, down * .5);
      layer('night');
      layer('dawn', dawn);
      stars('stars', 1 - .8 * dawn);
    });
    // The sun is still behind the mountains; its light comes over them.
    final hy = 640 + down * .86;
    dot(
      420,
      hy,
      330,
      radial(
        420,
        hy,
        330,
        [0xffe9b4, 0xffb98c, 0xffb98c],
        [.25 + .6 * dawn, .08 + .22 * dawn, 0],
      ),
    );
    group(() {
      c.translate(-t * 2 + 20, down * .62);
      layer('cloud');
    });
    farBirds(
      300 + t * 4,
      560 + down * .7 + under(600),
      k: 0x5d3a5c,
      count: 4,
      z: .7,
      a: .7 * smooth(3, 7, t),
      away: away,
    );
    group(() {
      c.translate(0, down * .88);
      layer('far');
    });
    group(() {
      c.translate(0, down);
      layer('hill');
      // Both lamps burn with the same breath.
      final v = .90 + .06 * sin(t * 2.4) + .04 * sin(t * 5.3);
      const w = 'M -13 21 L -13 4 Q -12 -5 0 -8.4 Q 12 -5 13 4 L 13 21 Z';
      dot(
        _wx,
        _wy + 6,
        104,
        radial(
          _wx,
          _wy + 6,
          104,
          [0xffd284, 0xffab5c, 0xffab5c],
          [.62 * v, .18 * v, 0],
        ),
      );
      place(_wx, _wy, 1, 0, () {
        path(w, radial(0, 10, 22, [0xfffbdc, 0xffdc84, 0xf2a04a]));
        line(0, -8, 0, 21, 0x7a4438, 1.2);
        line(-13, 6, 13, 6, 0x7a4438, 1.1);
      });
      group(() {
        c.translate(t * 2.4 - 60, 0);
        layer('mist', .9);
      });
      layer('terrace');
      // The lamp on the wall and two glasses of tea beside it.
      final light = 1 - .25 * dawn;
      oval(
        214,
        852,
        150,
        15,
        radial(214, 852, 150, [0xffd890, 0xffb060], [.62 * v * light, 0]),
      );
      shade(214, 851, 70, 10, .45, 4, 0x3a1c30);
      place(214, 736, .94, 0, () {
        layer('lantern');
        lanternLight(light, 0);
      });
      place(306, 853, .96, 0, () => layer('glass'));
      place(352, 856, .96, 0, () => layer('glass'));
      for (final x in const [306.0, 352.0]) {
        final at = [
          for (int i = 0; i <= 7; i++)
            p(x + 5 * sin(i * .9 + t * 1.1 + x) * i / 7, 803.0 - i * 8),
        ];
        path(through(at), 0xfff2e6, 5, .13);
        path(through(at), 0xfff2e6, 1.8, .22);
      }
      swayed('jasmine', 850, .010 * sin(t * .8) + .005 * sin(t * 1.9));
    });
  }
}
