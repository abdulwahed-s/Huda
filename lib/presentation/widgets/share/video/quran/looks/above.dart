import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/ground.dart';
import '../../engine/land.dart';
import '../../engine/noise.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/sky.dart';
import '../quran_page.dart';

/// Above the clouds at sunrise: slow heaps of light, and summits like islands.
class AbovePage extends QuranPage {
  AbovePage(QuranWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xb9825a,
          gleam: 0xfff0cc,
          ink: 0x2a2450,
          accent: 0x9a3a4a,
          sheet: [0xfff6ee, 0xf6dcd6, 0xb9a0c0],
          night: false,
        ),
      );

  @override
  WordInk get words => const WordInk(
    ink: 0x28234c,
    lit: 0xb1301f,
    glow: 0xffffff,
    glowAlpha: .85,
    second: 0x453d64,
  );
  @override
  (double, double) get room => (66, 584);
  @override
  double get largest => 62;

  static double _high(double x, double y) =>
      smooth(70, 190, y) * (1 - smooth(450, 560, y));

  @override
  Future<void> prepareWorld() => Future.wait([
    washSky('sky', box(-10, -10, 560, 760), const [
      (0, 0x86acd8),
      (.22, 0xaac4e0),
      (.44, 0xd5d8e4),
      (.62, 0xf7dfd6),
      (.78, 0xffd2b0),
      (.90, 0xffbe92),
      (1, 0xffab86),
    ], seed: 24),
    cloudBank(
      'high',
      box(-80, 60, 760, 520),
      seed: 6,
      light: 0xfffdf8,
      mid: 0xf9e4e0,
      shade: 0xd3bcd4,
      cover: .60,
      size: .0066,
      stretch: 5.2,
      sun: (.1, .9),
      alpha: .55,
      soft: .10,
      where: _high,
    ),
    // One sea of cloud in four sheets, each wider than the picture by the way
    // it will drift.
    _sheet(0, box(-60, 580, 700, 130), 74, 520, 1.6, const [
      0xfffaea,
      0xffd6bc,
      0xdca0ac,
    ]),
    _sheet(1, box(-100, 590, 800, 190), 40, 88, 1.4, const [
      0xfffaee,
      0xfccdbc,
      0xc792b0,
    ]),
    _sheet(2, box(-140, 600, 880, 300), 22, 46, 1.2, const [
      0xfffcf4,
      0xf6c3bd,
      0xa97cae,
    ]),
    _sheet(3, box(-200, 620, 1000, 380), 13, 26, 1.1, const [
      0xffffff,
      0xeab4ba,
      0x8f69a4,
    ]),
    mountains(
      'far summit',
      box(-10, 560, 560, 160),
      seed: 82,
      top: 790,
      peaks: const [Peak(396, 172, 62, 1.35)],
      light: 0xf9c2a4,
      mid: 0xb98a9e,
      shade: 0x7d6a94,
      haze: 0xffd6c0,
      rough: 22,
      foot: 800,
      sun: 1,
      hazeFrom: 70,
      hazeTo: 130,
      snow: 46,
      snowLight: 0xfff2dc,
      snowShade: 0xc7b3cf,
      scale: 2,
    ),
    mountains(
      'near summit',
      box(-10, 600, 560, 200),
      seed: 31,
      top: 868,
      peaks: const [Peak(104, 180, 74, 1.3)],
      light: 0xf6b594,
      mid: 0xa9788f,
      shade: 0x655584,
      haze: 0xf6c8ba,
      rough: 26,
      foot: 880,
      sun: 1,
      hazeFrom: 80,
      hazeTo: 150,
      snow: 40,
      snowLight: 0xfff0d8,
      snowShade: 0xb7a2c6,
      scale: 2,
    ),
  ]);

  Future<void> _sheet(
    int i,
    Rect area,
    double near,
    double far,
    double scale,
    List<int> inks,
  ) => deck(
    'cloud $i',
    area,
    _heaps(near, far, inks),
    eye: 13.4,
    horizon: 636,
    focal: 620,
    near: near,
    far: far,
    scale: scale,
  );

  static Ground Function() _heaps(double near, double far, List<int> inks) =>
      () {
        final n = Noise(8), air = Rgb.hex(0xffd3b2);
        final light = Rgb.hex(inks[0]), mid = Rgb.hex(inks[1]);
        final shade = Rgb.hex(inks[2]);
        double puffs(double x, double z) {
          double v = 0, a = 1, w = 0;
          double px = x * .058 + 3, pz = z * .058 * .8 + 9;
          for (int o = 0; o < 6; o++) {
            final b = (2 * n.at(px, pz) - 1).abs();
            v += a * (o == 0 ? sqrt(b + .02) : b);
            w += a;
            a *= .50;
            final q = 1.62 * px + 1.22 * pz;
            pz = -1.22 * px + 1.62 * pz;
            px = q + 5.3;
          }
          return v / w;
        }

        return Ground(
          // A sheet sinks at its far end, so that its edge is never seen.
          (x, z) =>
              11.5 * puffs(x, z) -
              9 * pow(smooth(mix(near, far, .62), far, z), 2) -
              2.2 * smooth(near * 1.14, near, z),
          (at) {
            // The sun is low and far: crowns and far shoulders shine, the near
            // sides keep the colour of the sky.
            final key = clamp(at.nz * .78 + at.ny * .44 - at.nx * .12);
            final sky = clamp(at.ny * .75 + .25), deep = smooth(1.5, 7.5, at.h);
            final v = clamp(
              .10 + .38 * sky * deep + .70 * pow(key, 1.3) * (.35 + .65 * deep),
            );
            final q = v * 9, step = q.floorToDouble();
            final flat = (step + smooth(.2, .8, q - step)) / 9;
            return shade
                .mix(mid, smooth(0, .46, flat))
                .mix(light, smooth(.40, .86, flat))
                .mix(air, .80 * (1 - exp(-at.z / 150)));
          },
        );
      };

  @override
  void paintWorld() {
    layer('sky');
    const sunX = 262.0;
    final sunY = 646 - 44 * out(life);
    beams(sunX, sunY, 660, 0xfff6dc, .15, seed: 41);
    sunOrb(sunX, sunY, 31, core: 0xfffdf0, halo: 0xffe6b4);
    group(() {
      c.translate(-glide(1, 130), 0);
      layer('high');
    });
    farBirds(372 + t * 4.2, under(590), k: 0x5a4a72, count: 4, z: .75, a: .7);
    void drift(int i, double speed, double lift, double most) => group(() {
      c.translate(20 - glide(speed, most), lift * sin(t * .22 + speed));
      layer('cloud $i');
    });
    // Under every sheet, so that a deep valley is only darker cloud.
    rect(
      -10,
      640,
      560,
      330,
      grad(
        0,
        640,
        0,
        960,
        [0xffdcb8, 0xf3c0b4, 0xc99ab8, 0xa27cae],
        [0, .30, .66, 1],
      ),
    );
    drift(0, .7, .6, 110);
    dot(sunX, 646, 300, radial(sunX, 646, 300, [0xfff3cf, 0xffd9a8], [.50, 0]));
    layer('far summit');
    drift(1, 1.5, 1.2, 170);
    layer('near summit');
    drift(2, 2.7, 2, 210);
    dot(sunX, 760, 340, radial(sunX, 760, 340, [0xfff0cc, 0xffd0a8], [.26, 0]));
    drift(3, 4.4, 3, 270);
  }
}
