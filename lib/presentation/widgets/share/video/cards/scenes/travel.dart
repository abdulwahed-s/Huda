import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/film.dart';
import '../../engine/land.dart';
import '../../engine/plants.dart';
import '../../engine/sketch.dart';
import '../../engine/sky.dart';
import 'journey.dart';

/// Safe travels: the road itself, coming down from the mountains at sunrise
/// and past the flowers at our feet.
class TravelPage extends JourneyPage {
  TravelPage(super.text);

  @override
  FilmNature get nature => around(NatureSound.birds);

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      washSky('sky', box(-10, -240, 560, 1050), const [
        (0, 0x83bccb), (.30, 0xb4d6d0), (.52, 0xe4e4c8), (.68, 0xfddcac),
        (.82, 0xffbe8a), (.93, 0xf59f80), (1, 0xe68c80), //
      ], seed: 53),
      bakeClouds(),
      mountains(
        'far',
        box(-10, 480, 560, 330),
        seed: 35,
        top: 664,
        peaks: const [
          Peak(366, 128, 92, 1.25),
          Peak(128, 84, 84, 1.2),
          Peak(520, 50, 60, 1.2),
        ],
        light: 0xf9c4a0,
        mid: 0xb88a9a,
        shade: 0x66658f,
        haze: 0xffd9ae,
        size: .023,
        foot: 760,
        rough: 28,
        sun: -1,
        hazeFrom: 90,
        hazeTo: 210,
        snow: 84,
        snowLight: 0xfff3e0,
        snowShade: 0xb9b6cc,
      ),
      bake('hills', box(-10, 600, 560, 420), _valley, 1.8),
      bake('near', box(-60, 760, 660, 420), _verge, 2),
    ]);
  }

  /// The valley and its road, which comes over three rises.
  void _valley() {
    double y1(double x) => 716 - 14 * sin(x * .011 + .2) + 4 * sin(x * .032);
    slope(y1, [0xecc588, 0xb9b06c, 0x7d975e], 3);
    final r = Random(6);
    for (int i = 0; i < 34; i++) {
      final x = r.nextDouble() * 560 - 10;
      roundTree(
        x,
        y1(x) + 4,
        11 + r.nextDouble() * 10,
        dark: 0x54704f,
        mid: 0x86995a,
        hi: 0xe6cb7c,
        seed: i,
        wide: 1.2,
        side: 1,
      );
    }
    // The road comes over three rises.
    path(
      'M 356 712 C 352 722 330 726 322 734 L 334 735 C 342 728 362 724 364 712 Z',
      0xfff0cc,
    );
    double y2(double x) => 742 - 12 * sin(x * .009 + 1.7) + 3 * sin(x * .04);
    slope(y2, [0xcdbd6a, 0x94a558, 0x64884e], 5, z: 1.3);
    final road = Path()
      ..moveTo(334, 734)
      ..cubicTo(300, 752, 190, 760, 168, 786)
      ..cubicTo(140, 820, 330, 836, 352, 878)
      ..cubicTo(372, 920, 210, 950, 120, 1080)
      ..lineTo(420, 1080)
      ..cubicTo(470, 960, 470, 900, 432, 868)
      ..cubicTo(386, 830, 210, 822, 222, 790)
      ..cubicTo(232, 768, 324, 758, 350, 735)
      ..close();
    path(road.shift(p(0, 3)), 0x4a6040, 0, .5);
    path(road, grad(0, 734, 0, 1000, [0xfff4d4, 0xffdfae, 0xf0be8c]));
    mask(road, () {
      for (int i = 0; i < 420; i++) {
        final f = r.nextDouble(), y = 734 + f * 300, x = r.nextDouble() * 540;
        line(
          x,
          y,
          x + 4 + 18 * f,
          y,
          i.isEven ? 0xfffdf0 : 0xc98f62,
          .5 + 1.2 * f,
          .28,
        );
      }
    });
    path(road, 0xffffff, 1.2, .7);
    for (int i = 0; i < 11; i++) {
      final x = i < 6 ? 14 + i * 24.0 : 440 + (i - 6) * 24.0;
      cypress(
        x,
        778 + (i % 3) * 5 + (i < 6 ? i * -3.0 : (i - 6) * 2),
        62 + 20 * sin(i * 2.0).abs(),
        dark: 0x1f4a42,
        mid: 0x477a54,
        hi: 0xdcc572,
        seed: i,
        side: 1,
      );
    }
  }

  /// Poppies, buttercups and cornflowers.
  static const _flowers = [
    [0xd8402c, 0xff7a52, 0xffc09a],
    [0xf2b53c, 0xffe27a, 0xfff8cc],
    [0x5a78c8, 0xa3bdf0, 0xe9f1ff],
  ];

  /// The two banks beside us, full of grass and flowers.
  void _verge() {
    final r = Random(12);
    for (final s in const [-1.0, 1.0]) {
      final f = Path()
        ..moveTo(270 + s * 340, 1200)
        ..lineTo(270 + s * 340, 838)
        ..quadraticBezierTo(270 + s * 210, 846, 270 + s * 110, 962)
        ..quadraticBezierTo(270 + s * 70, 1040, 270 + s * 60, 1200)
        ..close();
      path(f, grad(0, 838, 0, 1060, [0x9fae52, 0x4f7f4a, 0x295a40]));
      double y(double x) =>
          846 +
          150 *
              pow(
                1 - ((x - 270).abs() - 100) / 200,
                2.2,
              ).clamp(0, 1).toDouble();
      grass(
        270 + s * 110,
        270 + s * 330,
        (x) => y(x) + 14,
        260,
        s > 0 ? 3 : 4,
        const [0x2f6a46, 0x5d8f4c, 0xa8b856, 0xe2d57c],
        tall: 40,
        lean: .4,
        w: 2.2,
      );
      for (int i = 0; i < 26; i++) {
        final x = 270 + s * (130 + r.nextDouble() * 190),
            yy = y(x) + 6 + r.nextDouble() * 40,
            h = 24 + r.nextDouble() * 32;
        line(x, yy, x + s * 3, yy - h, 0x5d8f4c, 1.6);
        blossom(
          x + s * 3,
          yy - h,
          7 + r.nextDouble() * 7,
          r.nextDouble() * 6,
          turn: .72,
          k: _flowers[i % 3],
          heart: i % 3 == 0 ? 0x3a1420 : 0xb8702c,
        );
      }
    }
  }

  @override
  void paintWorld() {
    paintDistance(sunX: 252, sunY: 600 - 70 * life, wind: 3.2);
    group(() {
      c.translate(0, down * 1.12);
      layer('near');
    });
  }
}
