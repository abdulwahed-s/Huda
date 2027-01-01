import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/noise.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/sky.dart';
import '../card_page.dart';

/// What the journeys share: their colours and inks, and fields that roll away
/// under a wide sky.
abstract class JourneyPage extends CardPage {
  JourneyPage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0x9d6b42,
          gleam: 0xffebad,
          ink: 0x152735,
          accent: 0x145174,
          sheet: [0xf1f8f6, 0xcfe6ea, 0x80a8bb],
          night: false,
        ),
      );

  @override
  WordInk get words => const WordInk(
    ink: 0x142b45,
    lit: 0xb2400f,
    glow: 0xffffff,
    glowAlpha: .85,
    second: 0x2c4356,
  );
  @override
  CardInk get cover =>
      const CardInk(ink: 0x163049, second: 0x2d465a, accent: 0xa8430f);
  @override
  (double, double) get coverRoom => (60, 440);
  @override
  (double, double) get ayahRoom => (60, 640);
  @override
  (double, double) get letterRoom => (56, 600);
  @override
  double get coverSize => 122;

  double get down => mix(mix(0, 178, rise), 146, back);

  /// Clouds at the sides, away from the words.
  Future<void> bakeClouds() => cloudBank(
    'cloud',
    box(-80, 20, 760, 620),
    seed: 73,
    light: 0xfffaec,
    mid: 0xffdcb8,
    shade: 0xeaa593,
    cover: .57,
    size: .0072,
    stretch: 3.6,
    sun: (.3, .9),
    alpha: .82,
    where: _aroundWords,
  );
  static double _aroundWords(double x, double y) =>
      smooth(30, 200, y) *
      (1 - smooth(540, 640, y)) *
      smooth(130, 330, (x - 270).abs() + 60);

  /// The sky with its sun, clouds and far birds, then the land behind.
  void paintDistance({
    required double sunX,
    required double sunY,
    required double wind,
    double dusk = 0,
  }) {
    group(() {
      c.translate(0, down * .5);
      layer('sky');
    });
    final y = sunY + down * .74;
    beams(sunX, y, 620, 0xfff6cf, .15 * (1 - .6 * dusk), seed: 8);
    sunOrb(sunX, y, 32, core: 0xfffce8, halo: 0xffe2a6, glow: .95 - .3 * dusk);
    group(() {
      c.translate(12 - t * wind, down * .58);
      layer('cloud');
    });
    farBirds(
      150 + t * 4.5,
      470 + down * .66 + under(587),
      k: 0x5a5668,
      count: 4,
      z: .8,
      a: .7,
      away: away,
    );
    group(() {
      c.translate(0, down * .84);
      layer('far');
    });
    group(() {
      c.translate(0, down * .94);
      layer('hills');
    });
  }

  static const _hedge = 0x55704a;

  /// A field whose top edge follows [y], with rows that run down it.
  void slope(double Function(double) y, List<int> k, int seed, {double z = 1}) {
    final f = Path()..moveTo(-10, 1020);
    for (double x = -10; x <= 550; x += 4) {
      f.lineTo(x, y(x));
    }
    f
      ..lineTo(550, 1020)
      ..close();
    double top = double.infinity;
    for (double x = 0; x < 540; x += 10) {
      top = min(top, y(x));
    }
    path(f, grad(0, top, 0, top + 120, k));
    final r = Random(seed);
    mask(f, () {
      for (int i = 0; i < 26; i++) {
        final x = i * 560 / 26 - 10, h = y(x);
        path(
          Path()
            ..moveTo(x, h)
            ..quadraticBezierTo(
              x + (x - 270) * .06,
              h + 24 * z,
              x + (x - 270) * .42,
              h + 96 * z,
            ),
          i % 3 == 0 ? 0xfff0b8 : _hedge,
          .6 + r.nextDouble() * 1.4 * z,
          .20,
        );
      }
      for (int i = 0; i < 500; i++) {
        final x = r.nextDouble() * 560 - 10,
            yy = y(x) + r.nextDouble() * r.nextDouble() * 160;
        line(
          x,
          yy,
          x + 2 + r.nextDouble() * 7,
          yy - .6,
          i % 3 == 0 ? 0xfff3c4 : _hedge,
          .5 + r.nextDouble(),
          .14 + r.nextDouble() * .2,
        );
      }
    });
    path(f, 0xfff3cc, 1, .45);
  }
}
