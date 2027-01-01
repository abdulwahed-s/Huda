import 'dart:math' hide e;
import 'dart:typed_data';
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

/// Starting from nothing: a well outside a town and the shade of one great
/// tree. The heat of noon passes, the shade grows long, and far away the
/// first lamps of the town are lit.
class WellPage extends CardPage {
  WellPage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xa6753a,
          gleam: 0xfff0c6,
          ink: 0x38261a,
          accent: 0x98461c,
          sheet: [0xfbf4e2, 0xf0dfbb, 0xc9a678],
          night: false,
        ),
      );

  @override
  WordInk get words => const WordInk(
    ink: 0x36241a,
    lit: 0xa83a10,
    glow: 0xffffff,
    glowAlpha: .85,
    second: 0x553d2c,
  );
  @override
  CardInk get cover =>
      const CardInk(ink: 0x38261a, second: 0x5b4431, accent: 0x9a4216);
  @override
  (double, double) get coverRoom => (50, 430);
  @override
  (double, double) get ayahRoom => (44, 590);
  @override
  (double, double) get letterRoom => (46, 590);
  @override
  double get coverSize => 104;
  @override
  FilmNature get nature => around(NatureSound.leaves);

  double get _down => mix(mix(0, 130, rise), 116, back);
  double get _late => e(1, duration - .5);

  static double _ground(double x) => 706 - 6 * sin(x * .012 + 2);

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      washSky('noon', box(-10, -150, 560, 920), const [
        (0, 0xa9d3da),
        (.30, 0xcfe5de),
        (.56, 0xf0f0da),
        (.76, 0xfcf0cf),
        (1, 0xffe4b4), //
      ], seed: 131),
      washSky('late', box(-10, -150, 560, 920), const [
        (0, 0xc3c8d8),
        (.26, 0xe6d6d2),
        (.48, 0xfbe3c4),
        (.66, 0xffd6a0),
        (.82, 0xffbd80),
        (1, 0xf59f6e), //
      ], seed: 132),
      mountains(
        'hills',
        box(-10, 600, 560, 160),
        seed: 35,
        top: 700,
        peaks: const [Peak(420, 56, 130), Peak(150, 34, 130)],
        light: 0xf3dcaa,
        mid: 0xd3ac80,
        shade: 0xa98474,
        haze: 0xffecc6,
        rough: 8,
        size: .012,
        sun: -1,
        hazeFrom: 16,
        hazeTo: 80,
      ),
      bake('land', box(-10, 640, 560, 460), _land, 2),
      bake('well', box(50, 640, 240, 260), _well, 2.6),
      bake('trunk', box(330, 560, 190, 330), _trunk, 2.2),
      for (int i = 0; i < 2; i++)
        bake('leaves$i', box(200, 436, 420, 290), () => _leaves(i), 2),
      bake('bucket', box(-30, -46, 60, 60), _bucket, 3),
    ]);
  }

  void _land() {
    // The town at the edge of the land.
    final r = Random(6);
    for (int i = 0; i < 15; i++) {
      final x = 24.0 + i * 13 + r.nextDouble() * 5,
          w = 13 + r.nextDouble() * 9,
          h = 13 + r.nextDouble() * 20;
      rect(
        x,
        706 - h,
        w,
        h + 4,
        grad(x, 0, x + w, 0, const [0xfff0cc, 0xe0b98a, 0xc4976e]),
      );
      rect(x - 1, 705 - h, w + 2, 2, 0xfffaea);
      rect(x + w * .4, 706 - h * .55, 2.4, 3.6, 0x7d5638);
    }
    rect(118, 652, 7, 56, grad(118, 0, 125, 0, const [0xfff0cc, 0xc4976e]));
    rect(116, 662, 11, 2.6, 0xfffaea);
    path('M 117 652 L 121.5 642 L 126 652 Z', 0xc4976e);
    path(
      'M 140 694 Q 140 680 152 678 Q 164 680 164 694 Z',
      grad(140, 0, 164, 0, const [0xfff6de, 0xc4976e]),
    );
    for (final x in const [14.0, 212.0, 226.0, 240.0]) {
      path('M $x 710 Q ${x + 1} 694 ${x + 3} 684', 0x8a6540, 2);
      for (int k = 0; k < 7; k++) {
        blade(
          x + 3,
          684,
          13,
          -2.2 + k * .74 + (k > 3 ? .3 : 0),
          dark: 0x5f7f48,
          hi: 0xb3c070,
          wide: .7,
        );
      }
    }
    meadow(
      _ground,
      const [0xf6e0ae, 0xe6c38a, 0xd2a469, 0xb78550],
      9,
      deep: 230,
      hi: 0xfff2d0,
      lo: 0xa8764a,
      strokes: 1700,
      z: 1.3,
    );
    // A path from the town to the well.
    path(
      'M 150 709 C 190 730 120 760 196 800 C 262 840 262 900 170 1110 L 520 1110 C 420 960 372 838 262 786 C 196 752 230 730 158 709 Z',
      0xfff1cc,
      0,
      .62,
    );
    for (int i = 0; i < 46; i++) {
      final x = r.nextDouble() * 560 - 10,
          y = 730 + pow(r.nextDouble(), 1.2).toDouble() * 330,
          z = .4 + (y - 700) / 200;
      if (i % 3 == 0) {
        for (int j = 0; j < 7; j++) {
          final b = (j - 3) * 3.4 * z;
          path(
            'M $x $y Q ${x + b * .4} ${y - 8 * z} ${x + b} ${y - (15 - (j - 3).abs() * 1.6) * z}',
            j.isEven ? 0x8a8a4a : 0xc3bb6c,
            1.2 * z,
          );
        }
      } else {
        oval(
          x,
          y,
          5 * z,
          2.6 * z,
          grad(x - 5 * z, 0, x + 5 * z, 0, const [0xfff0cf, 0xa5805a]),
        );
      }
    }
  }

  void _well() {
    // The ring of stones.
    path(
      'M 84 792 L 84 866 Q 160 896 236 866 L 236 792 Z',
      grad(84, 0, 236, 0, const [0xf4dcae, 0xd0a878, 0x94704f]),
    );
    final r = Random(5);
    mask(d('M 84 792 L 84 866 Q 160 896 236 866 L 236 792 Z'), () {
      for (int j = 0; j < 5; j++) {
        for (int i = -1; i < 7; i++) {
          final x = 84 + i * 27.0 + (j.isOdd ? 13 : 0),
              y = 798.0 + j * 18 + 14 * (1 - pow((x + 13 - 160) / 80, 2));
          path(
            Path()..addRRect(
              RRect.fromRectAndRadius(
                box(x + 1, y + 1, 25, 16),
                const Radius.circular(4),
              ),
            ),
            const [0xfff0cc, 0xb38a60, 0xe3c493][r.nextInt(3)],
            0,
            .5,
          );
          line(x + 3, y + 2, x + 23, y + 2, 0xfffae6, 1, .6);
        }
      }
    });
    oval(160, 792, 80, 17, 0xfff0ce);
    oval(160, 792, 80, 17, 0xb48c62, 1.2);
    oval(160, 793, 64, 12.4, 0x3a2a22);
    oval(160, 798, 54, 8, 0x4a7c86);
    // The frame with its wheel.
    for (final x in const [96.0, 224.0]) {
      rect(
        x - 5,
        672,
        10,
        122,
        grad(x - 5, 0, x + 5, 0, const [0xb07c4c, 0x7a5030]),
      );
      line(x - 3, 676, x - 3, 790, 0xe6b880, 1.2, .7);
    }
    path(
      'M 82 676 L 238 676 L 238 666 L 82 666 Z',
      grad(0, 666, 0, 676, const [0xd39c64, 0x7a5030]),
    );
    oval(160, 686, 12, 12, 0x5a3a24, 5);
    oval(160, 686, 12, 12, 0xc9935c, 2);
    line(160, 676, 160, 686, 0x5a3a24, 3);
  }

  void _bucket() {
    path(
      'M -13 -14 L 13 -14 L 10 12 L -10 12 Z',
      grad(-13, 0, 13, 0, const [0xc18a54, 0x8a5c38, 0x5d3c26]),
    );
    for (final x in const [-7.0, 0.0, 7.0]) {
      line(x, -13, x * .8, 11, 0x4a2e1c, .9, .7);
    }
    line(-12.4, -8, 12.4, -8, 0xd9d2c4, 2);
    line(-11, 6, 11, 6, 0xd9d2c4, 2);
    oval(0, -14, 13, 3, 0x7fc0ca);
    oval(0, -14, 13, 3, 0xe6b880, 1.2);
    path('M -13 -14 Q 0 -44 13 -14', 0x7a6a5a, 1.6);
  }

  void _trunk() {
    final f = d(
      'M 396 880 C 418 866 422 830 420 790 C 418 742 412 706 398 660 L 430 640 L 452 660 C 446 700 450 740 456 784 C 460 830 470 866 500 880 C 478 878 468 882 454 888 C 440 878 420 880 396 880 Z',
    );
    path(f, grad(396, 0, 490, 0, const [0xd6a878, 0x9a6f4c, 0x5f4231]));
    final r = Random(9);
    mask(f, () {
      for (int i = 0; i < 110; i++) {
        final x = 392 + r.nextDouble() * 100,
            y = 640 + r.nextDouble() * 220,
            l = 18 + r.nextDouble() * 46;
        path(
          'M $x $y Q ${x + 5 * sin(i * 1.0)} ${y + l / 2} ${x + (x - 436) * .1} ${y + l}',
          i % 3 == 0 ? 0xf3cf9c : 0x4a3024,
          .8 + r.nextDouble() * 1.4,
          .35,
        );
      }
    });
    bough(
      'M 414 676 C 390 640 350 622 300 606',
      15,
      4,
      dark: 0x4a3024,
      mid: 0x8a6244,
      hi: 0xe0b484,
    );
    bough(
      'M 428 664 C 424 620 400 590 380 566',
      14,
      4,
      dark: 0x4a3024,
      mid: 0x8a6244,
      hi: 0xe0b484,
    );
    bough(
      'M 440 668 C 462 624 490 600 520 588',
      14,
      4,
      dark: 0x4a3024,
      mid: 0x7a563c,
      hi: 0xd0a477,
    );
  }

  void _leaves(int depth) {
    final r = Random(70 + depth), n = depth == 0 ? 150 : 130;
    const inks = [
      [0x456f42, 0x5a8a4a, 0x36593a],
      [0x7fae54, 0xa8c866, 0xe2e08a],
    ];
    for (int i = 0; i < n; i++) {
      final a = i * 2.39996, l = sqrt((i + .5) / n);
      final x = 412 + cos(a) * l * 176,
          y =
              592 +
              sin(a) * l * (sin(a) < 0 ? 104 : 66) -
              depth * 10 +
              14 * sin(x0(a, l) * .05);
      for (int j = 0; j < 12; j++) {
        final b = r.nextDouble() * tau, q = sqrt(r.nextDouble()) * 24;
        blade(
          x + cos(b) * q,
          y + sin(b) * q * .8,
          13 + r.nextDouble() * 9,
          r.nextDouble() * tau,
          dark: inks[depth][2 - (depth == 1 ? 2 : 0)],
          hi: inks[depth][depth == 1 ? 1 + r.nextInt(2) : r.nextInt(2)],
          wide: 1.1,
        );
      }
    }
  }

  static double x0(double a, double l) => 412 + cos(a) * l * 176;

  @override
  void paintWorld() {
    final down = _down,
        late = _late,
        wind = .6 * sin(t * .8) + .4 * sin(t * 1.7 + 1);
    group(() {
      c.translate(0, down * .5);
      layer('noon');
      layer('late', late);
    });
    // The sun stands behind the tree and comes out from it on its way down.
    final sunX = mix(388, 92, late), sunY = mix(548, 640, late) + down * .9;
    dot(
      sunX,
      sunY,
      330,
      radial(
        sunX,
        sunY,
        330,
        const [0xfffbe8, 0xffe4b0, 0xffe4b0],
        [.75, .22, 0],
      ),
    );
    dot(sunX, sunY, 26, 0xfffef4);
    group(() {
      c.translate(0, down * .9);
      layer('hills');
    });
    group(() {
      c.translate(0, down);
      layer('land');
      // The first lamps, when the day is over.
      final r = Random(2);
      for (int i = 0; i < 9; i++) {
        final x = 34 + i * 19.0 + r.nextDouble() * 6,
            y = 696 - r.nextDouble() * 5,
            on = smooth(.62 + i * .035, .74 + i * .035, late);
        if (on <= 0) continue;
        dot(
          x,
          y,
          10,
          radial(x, y, 10, const [0xffd27a, 0xffb050], [.7 * on, 0]),
        );
        dot(x, y, 1.6, 0xfff2c4, on);
      }
      // The shade: under the tree at noon, long and to the right later.
      void tree(double a) {
        final long = mix(.24, .40, late), over = mix(-.5, 1.5, late);
        group(() {
          c.translate(436, 880);
          c.transform(
            Float64List.fromList([
              1,
              0,
              0,
              0,
              -over,
              long,
              0,
              0,
              0,
              0,
              1,
              0,
              0,
              0,
              0,
              1,
            ]),
          );
          c.translate(-436, -880);
          c.saveLayer(box(120, 400, 700, 520), brush(0xffffff, 0, a));
          for (final id in const ['trunk', 'leaves0']) {
            layer(id);
          }
          c.drawRect(
            box(120, 400, 700, 520),
            brush(0x4a3040)..blendMode = BlendMode.srcIn,
          );
          c.restore();
        });
      }

      tree(.34);
      // Light falls through the leaves and wanders.
      for (int i = 0; i < 34; i++) {
        final a = i * 2.4,
            l = sqrt((i + .5) / 34),
            x = mix(400, 500, late) + cos(a) * l * 170 + 5 * sin(t * .9 + i),
            y = 912 + sin(a) * l * 36 + 1.6 * sin(t * 1.3 + i * 2);
        oval(
          x,
          y,
          9 + 6 * sin(i * 3.0).abs(),
          3 + 2 * sin(i * 3.0).abs(),
          radial(
            x,
            y,
            14,
            const [0xfff2c8, 0xffe9b0],
            [.55 * (.6 + .4 * sin(t * 1.1 + i)), 0],
          ),
        );
      }
      shade(176, 878, 210, 22, .30, 6, 0x4a3040);
      layer('well');
      // The bucket hangs in the wind and drips.
      final a = .06 * sin(t * 1.25) + .02 * sin(t * 2.1);
      group(() {
        c.translate(166, 690);
        c.rotate(a);
        line(6, -4, 6, 30, 0xe6cfa0, 2);
        c.translate(6, 74);
        layer('bucket');
      });
      final f = (t * .55) % 1, bx = 172 - sin(a) * 88;
      if (f > .2) {
        oval(
          bx,
          778 + (f - .2) * (f - .2) * 40,
          1.7,
          2.6,
          0xbfe6ea,
          0,
          smooth(.2, .3, f) * (1 - smooth(.85, 1, f)),
        );
      }
      swayed('leaves0', 700, .012 * wind);
      layer('trunk');
      swayed('leaves1', 700, .018 * sin(t * .85 + .6) + .006 * wind);
      // The evening comes over everything, softly.
      rect(
        -10,
        560,
        560,
        420,
        grad(0, 560, 0, 960, const [0xffb070, 0xff9a60], null, [0, .16 * late]),
      );
    });
  }
}
