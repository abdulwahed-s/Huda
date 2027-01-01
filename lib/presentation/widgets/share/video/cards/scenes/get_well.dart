import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/film.dart';
import '../../engine/lettering.dart';
import '../../engine/noise.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/sky.dart';
import '../../engine/strokes.dart';
import '../card_page.dart';
import '../card_stage.dart';
import '../card_world.dart';
import '../m7/m7.dart';

/// Get well, and "with hardship comes ease": rain that thins and stops over a
/// spring while the ayah is recited, and the sun finding the water.
class GetWellPage extends CardPage {
  GetWellPage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0x818252,
          gleam: 0xfaf1b1,
          ink: 0x0f3b3d,
          accent: 0x2b6a66,
          sheet: [0xf4fae9, 0xe0efe2, 0x92bfb9],
          night: false,
        ),
      );

  static const _second = 0x234c4d;

  @override
  WordInk get words => const WordInk(
    ink: 0x0d383b,
    lit: 0x9a4a12,
    glow: 0xffffff,
    glowAlpha: .85,
    second: _second,
  );
  @override
  CardInk get cover =>
      const CardInk(ink: 0x0f3b3d, second: _second, accent: 0x1f6a62);
  @override
  (double, double) get coverRoom => (60, 450);
  @override
  (double, double) get ayahRoom => (62, 660);
  @override
  (double, double) get letterRoom => (60, 610);
  @override
  double get coverSize => 128;

  @override
  FilmNature get nature => around(NatureSound.waterfall);

  /// The ravine of the approved get-well card, in that card's own units.
  late final _ravine = borrow(
    M7Stage(const CardFilmSpec.pieces(CardWorld.getWell, '20')),
  );
  static const _zoom = 1.5, _foot = Offset(270, 446);

  double get _down => mix(mix(0, 200, rise), 150, back);

  static double _above(double x, double y) => 1 - smooth(200, 440, y);
  static double _aroundWords(double x, double y) =>
      smooth(30, 180, y) *
      (1 - smooth(440, 540, y)) *
      smooth(130, 330, (x - 270).abs() + 60);

  @override
  Future<void> prepareWorld() async {
    const all = Rect.fromLTWH(40, 56, 460, 400);
    final s = _ravine;
    await Future.wait([
      s.bake('hills', all, () {
        s.ridges(0x619a98, 3, 203, amp: 43);
        for (int i = 0; i < 18; i++) {
          s.bush(50.0 + i * 26, 279 + 14 * sin(i * .55), 34, 0x417d74);
        }
      }, 3.1),
      s.bake('main', all, s.ravine, 3.1),
      s.bake('front', all, s.irisBank, 3.1),
      washSky('grey', box(-10, -240, 560, 1000), [
        (0, 0x8fb4bb),
        (.35, 0xabc8c8),
        (.65, 0xcfdcd2),
        (1, 0xe6e6cf),
      ], seed: 27),
      washSky('clear', box(-10, -240, 560, 1000), [
        (0, 0x86c5cd),
        (.32, 0xb3ddd5),
        (.60, 0xe2efd3),
        (.82, 0xfff2c6),
        (1, 0xffe3a6),
      ], seed: 28),
      cloudBank(
        'rainclouds',
        box(-140, -200, 840, 660),
        seed: 64,
        light: 0xf2f7ee,
        mid: 0xc5d6d3,
        shade: 0x8fabb0,
        cover: .47,
        size: .0058,
        stretch: 2.6,
        sun: (.3, -.9),
        alpha: .92,
        soft: .07,
        where: _above,
      ),
      cloudBank(
        'cloud',
        box(-80, 20, 760, 520),
        seed: 90,
        light: 0xffffff,
        mid: 0xf1f6e8,
        shade: 0xc3dad3,
        cover: .58,
        size: .0074,
        stretch: 3.2,
        sun: (.4, .9),
        alpha: .85,
        where: _aroundWords,
      ),
    ]);
  }

  /// 0 while it rains, 1 when the sky is clear.
  double get _clear => e(1, duration * .62);

  /// The sun comes up from behind the wood once the sky has turned warm. It is
  /// hidden by the trees until then, never faded in.
  double get _sunrise => out(u(duration * .30, duration * .98));

  /// How much of the rain still starts to fall at [at].
  double _raining(double at) => 1 - e(.2, duration * .5, at);

  @override
  void paintWorld() {
    final down = _down, q = _clear;
    group(() {
      c.translate(0, down * .5);
      layer('grey');
      layer('clear', q);
    });
    const sunX = 292.0;
    final up = _sunrise, wood = 640 + down * .9;
    final sunY = mix(676, 540, up) + down * .82;
    // Its light is in the air before the sun itself is.
    dot(
      sunX,
      wood,
      330,
      radial(
        sunX,
        wood,
        330,
        [0xffe79a, 0xffd98a, 0xffd98a],
        [.62 * q, .20 * q, 0],
      ),
    );
    beams(sunX, sunY, 660, 0xfff3bf, .24 * q, seed: 12);
    sunOrb(
      sunX,
      sunY,
      31,
      core: 0xfffdf0,
      halo: 0xffdc7c,
      glow: .25 * q + .75 * up,
    );
    group(() {
      c.translate(-t * 1.4, down * .55);
      layer('cloud', q);
      c.translate(t * 2.6 - 40 * q, 0);
      layer('rainclouds', (1 - q) * .95);
    });
    final s = _ravine;
    within(s, _zoom, _foot, down * .9, () => s.layer('hills'));
    within(s, _zoom, _foot, down, () {
      s.layer('main');
      _spring();
      // Spray where the water lands.
      for (int i = 0; i < 5; i++) {
        final x = 250 + i * 13.0 + 5 * sin(t * .7 + i * 2),
            y = 368 - 5 * (i % 2) + 2 * sin(t * .9 + i);
        oval(x, y, 34, 11, radial(x, y, 34, [0xffffff, 0xeafaf2], [.34, 0]));
      }
    });
    // Light falls into the ravine as the rain stops.
    // Soft at its sides: many narrow sheets of light, one inside the other.
    final fall = q * smooth(.12, .7, up);
    // It brightens as one layer: eleven sheets changing by themselves would
    // all take their tiny steps at the same moment, and flicker.
    veil(box(-30, sunY, 350, 970 - sunY), fall, () {
      final light = grad(
        sunX,
        sunY,
        120,
        960 + down,
        [0xfff6cc, 0xfff6cc],
        null,
        [.034, 0],
      );
      for (int k = 0; k < 11; k++) {
        final w = 1 - k * .085;
        path(
          Path()
            ..moveTo(sunX + 4 - 24 * w, sunY + 18)
            ..lineTo(sunX + 4 + 24 * w, sunY + 18)
            ..lineTo(118 + 145 * w, 960 + down)
            ..lineTo(118 - 145 * w, 960 + down)
            ..close(),
          light,
        );
      }
    });
    within(s, _zoom, _foot, down * 1.16, () => s.layer('front'));
    // A drop that has started to fall falls to the ground; fewer and fewer start.
    final r = Random(29), rain = Strokes();
    for (int j = 0; j < 150; j++) {
      final x = -20 + r.nextDouble() * 600,
          v = .75 + r.nextDouble() * .5,
          f = (r.nextDouble() + t * .95 * v) % 1;
      if (j / 150 >= _raining(t - f / (.95 * v))) continue;
      final y = f * 1040 - 40;
      rain.line(x, y, x - 3.2, y + 24 * v, 0xf6fbf2, .7 + .5 * v, .42);
    }
    rain.paint(this);
  }

  /// Two steps of falling water. Every streak slides in over the edge above it.
  void _spring() {
    for (int i = 0; i < 2; i++) {
      place(221.0 + i * 17, 243.0 + i * 62, 1, 0, () {
        const fall =
            'M -9 0 Q 13 -4 36 0 L 62 -2 Q 84 -5 95 1 Q 89 31 106 62 Q 45 71 -10 60 Q 3 15 -9 0';
        path(
          fall,
          grad(0, -1, 0, 63, [
            0xe1f8e5,
            0x88cecb,
            0x518688,
            0xb1ded0,
            0xffffff,
          ]),
        );
        mask(d(fall), () {
          final r = Random(36), streaks = Strokes();
          for (int j = 0; j < 180; j++) {
            final f = (r.nextDouble() + t * .75) % 1,
                x = -10 + r.nextDouble() * 116,
                l = 2 + r.nextDouble() * 16;
            final y = -l - 6 + (76 + l) * f * f;
            streaks.line(
              x,
              y,
              x + f * (x - 30) * .053,
              y + l,
              j % 4 == 0 ? 0x307c8b : 0xfaffde,
              .34 + r.nextDouble() * 1.66,
              .55,
            );
          }
          streaks.paint(this);
        });
        // Foam, in three layers that lie over one another.
        for (int k = 0; k < 3; k++) {
          final foam = Path();
          for (int j = k; j < 44; j += 3) {
            foam.dot(
              -9 + j * 2.66,
              61 + 2 * sin(j * 2 + t * 4),
              3 + 2 * cos(j * 8 - t * 2.3),
            );
          }
          path(foam, 0xf8ffeb, 0, .61);
        }
      });
    }
    final r = Random(70), ripples = Strokes();
    for (int j = 0; j < 140; j++) {
      final x = 60 + r.nextDouble() * 406 + 4 * sin(t * 1.54 + j),
          y = 352 + r.nextDouble() * 68 + 1.23 * sin(t * 1.17 + j);
      ripples.line(
        x,
        y,
        x + 2 + r.nextDouble() * 19,
        y,
        j.isEven ? 0xfaffd0 : 0x064d58,
        .94,
        .39,
      );
    }
    ripples.paint(this);
  }
}
