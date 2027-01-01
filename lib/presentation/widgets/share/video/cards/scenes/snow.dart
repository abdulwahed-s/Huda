import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/film.dart';
import '../../engine/noise.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../card_page.dart';
import 'scene_kit.dart';

/// For a cold: it snows outside, and inside there are a teapot, a glass of
/// tea with lemon, honey and a warm knitted blanket. The steam never hurries.
class SnowPage extends CardPage {
  SnowPage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xb0743a,
          gleam: 0xffedc4,
          ink: 0xfaf3e6,
          accent: 0xffd293,
          sheet: [0x5f7ea6, 0x3f5b86, 0x243a60],
          night: true,
        ),
      );

  static const _shade = 0x1a2c50;
  @override
  WordInk get words => const WordInk(
    ink: 0xfcf8ee,
    lit: 0xffdc94,
    glow: 0xffc87c,
    glowAlpha: .26,
    second: 0xe6ecf4,
    shadow: 18,
    shadowColor: _shade,
  );
  @override
  CardInk get cover => const CardInk(
    ink: 0xfdf8ec,
    second: 0xe2e9f3,
    accent: 0xffd795,
    shadow: _shade,
    blur: 18,
  );
  @override
  (double, double) get coverRoom => (56, 440);
  @override
  (double, double) get ayahRoom => (44, 576);
  @override
  (double, double) get letterRoom => (48, 590);
  @override
  double get coverSize => 128;
  @override
  FilmNature get nature => around(NatureSound.pour);

  double get _down => mix(mix(0, 74, rise), 66, back);
  static const _sill = 800.0;

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      bake('out', box(-20, -110, 580, 940), _out, 1.4),
      bake('frame', box(-10, -110, 560, 1220), _frame, 2),
      bake('table', box(-10, 600, 560, 500), _table, 2.4),
    ]);
  }

  static double _hill(double x) =>
      664 - 34 * exp(-pow((x - 150) / 150, 2).toDouble()) - 12 * sin(x * .012);

  void _out() {
    rect(
      -20,
      -110,
      580,
      940,
      grad(
        0,
        -110,
        0,
        700,
        const [0x223a66, 0x335281, 0x4a6d9b, 0x6788b1, 0xd0c8ce],
        const [0, .28, .55, .78, 1],
      ),
    );
    final r = Random(5);
    // Far hills and firs under snow.
    final far = Path()..moveTo(-20, 830);
    for (double x = -20; x <= 560; x += 6) {
      far.lineTo(x, 640 - 30 * sin(x * .009 + 2) - 8 * sin(x * .03));
    }
    path(
      far
        ..lineTo(560, 830)
        ..close(),
      grad(0, 610, 0, 720, const [0xc3d1e2, 0xa3b8d2]),
    );
    for (int i = 0; i < 26; i++) {
      final x = i * 22.0 - 8 + r.nextDouble() * 10,
          h = 46 + r.nextDouble() * 42,
          y = _hill(x) + 6;
      path('M $x ${y - h} L ${x + h * .24} $y L ${x - h * .24} $y Z', 0x5b7a9c);
      for (int j = 0; j < 4; j++) {
        final f = .22 + j * .22, w = h * .24 * f;
        path(
          'M $x ${y - h + h * f * .55} Q ${x - w * .5} ${y - h + h * f * .9} ${x - w} ${y - h + h * f} Q $x ${y - h + h * f * .8} ${x + w} ${y - h + h * f} Q ${x + w * .5} ${y - h + h * f * .8} $x ${y - h + h * f * .55} Z',
          0xf4f8fc,
          0,
          .92,
        );
      }
    }
    final near = Path()..moveTo(-20, 830);
    for (double x = -20; x <= 560; x += 6) {
      near.lineTo(x, _hill(x));
    }
    path(
      near
        ..lineTo(560, 830)
        ..close(),
      grad(0, 630, 0, 800, const [0xfbfcfe, 0xdbe6f1, 0xb4c8de]),
    );
    // A small house over there, with a light.
    rect(384, 634, 54, 36, grad(384, 0, 438, 0, const [0x8a7a86, 0xb8a6a6]));
    path('M 376 638 L 411 606 L 446 638 Q 411 626 376 638 Z', 0xf7fafd);
    rect(402, 648, 11, 13, 0xffd98c);
    dot(
      407,
      654,
      34,
      radial(407, 654, 34, const [0xffd98c, 0xffc070], [.55, 0]),
    );
    // Its smoke is drawn later; the snow lies on a fence.
    for (int i = 0; i < 17; i++) {
      final x = 20.0 + i * 34, y = 742 + 7 * sin(i * .8);
      rect(x, y - 26, 6, 34, 0x7f8aa4);
      path(
        'M ${x - 3} ${y - 25} Q ${x + 3} ${y - 36} ${x + 9} ${y - 25} Z',
        0xffffff,
      );
      if (i < 16) {
        line(
          x + 6,
          y - 14,
          x + 34,
          y - 14 + 7 * (sin((i + 1) * .8) - sin(i * .8)),
          0x7f8aa4,
          3,
        );
        line(
          x + 6,
          y - 16.4,
          x + 34,
          y - 16.4 + 7 * (sin((i + 1) * .8) - sin(i * .8)),
          0xffffff,
          2,
        );
      }
    }
  }

  void _frame() {
    // A dark wooden window; frost grows in its corners.
    const wood = [0x4a2f28, 0x8a5c44, 0x6a4334];
    for (final (x, w) in const [(-10.0, 24.0), (526.0, 24.0)]) {
      rect(x, -110, w, 920, grad(x, 0, x + w, 0, wood));
    }
    line(14, -110, 14, _sill, 0xd9a47c, 1.2, .6);
    line(526, -110, 526, _sill, 0x2c1a18, 1.4, .6);
    rect(-10, 700, 560, 12, grad(0, 700, 0, 712, const [0xb07a5a, 0x5a382c]));
    line(-10, 700.6, 550, 700.6, 0xe9bd96, 1.2, .8);
    rect(265, 706, 10, 104, grad(265, 0, 275, 0, wood));
    final r = Random(17);
    void ice(double x, double y, double a, double l, int deep) {
      if (deep == 0 || l < 5) return;
      final x1 = x + cos(a) * l, y1 = y + sin(a) * l;
      line(x, y, x1, y1, 0xffffff, .5 + deep * .28, .16 + deep * .07);
      for (int i = 1; i < 5; i++) {
        final f = i / 5;
        for (final q in const [-1.0, 1.0]) {
          ice(
            mix(x, x1, f),
            mix(y, y1, f),
            a + q * 1.02,
            l * .36 * (1.1 - f) * (.7 + r.nextDouble() * .5),
            deep - 1,
          );
        }
      }
    }

    for (final (x, y, from) in const [
      (14.0, 698.0, -1.5),
      (526.0, 698.0, -3.1),
    ]) {
      for (int i = 0; i < 7; i++) {
        ice(x, y, from + i * .245, 54 + r.nextDouble() * 58, 3);
      }
    }
  }

  void _table() {
    // The board under the window.
    rect(
      -10,
      _sill,
      560,
      310,
      grad(0, _sill, 0, 990, const [0xc98d5e, 0x9c6844, 0x5f3c2c]),
    );
    line(-10, _sill + 1.2, 550, _sill + 1.2, 0xffdcae, 2.4, .9);
    final r = Random(6);
    for (int i = 0; i < 200; i++) {
      final x = r.nextDouble() * 560 - 10, y = _sill + 6 + r.nextDouble() * 190;
      line(
        x,
        y,
        x + 20 + r.nextDouble() * 80,
        y + r.nextDouble() * 1.4,
        i.isEven ? 0xffd9a8 : 0x4a2c20,
        .8 + r.nextDouble(),
        .16,
      );
    }
    // The knitted blanket falls in from the left.
    final cloth = d(
      'M -20 846 C 40 822 116 838 150 868 C 178 894 168 950 196 1110 L -20 1110 Z',
    );
    c.drawPath(
      cloth.shift(const Offset(5, 7)),
      brush(0x2a1612, 0, .5)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
    path(cloth, 0xb5414a);
    mask(cloth, () {
      for (int j = 0; j < 27; j++) {
        for (int i = 0; i < 24; i++) {
          final x = -16 + i * 9.4 + 3 * sin(j * .4),
              y =
                  826 +
                  j * 10.0 +
                  9 * sin(i * .35) +
                  (i > 14 ? (i - 14) * 2.4 : 0);
          final k = j % 9 == 3 || j % 9 == 4
              ? 0xf3dcb8
              : (j % 9 == 7 ? 0xe7a24c : 0xc64f55);
          for (final q in const [-1.0, 1.0]) {
            path(
              'M ${x + q * .3} ${y + 9} C ${x + q * 5} ${y + 6} ${x + q * 5.4} $y ${x + q * 2.6} ${y - 1} C ${x + q * 1} ${y + 2} ${x + q * .4} ${y + 5} ${x + q * .3} ${y + 9} Z',
              grad(x - 5, 0, x + 5, 0, [
                blend(k, 0xffffff, .28),
                k,
                blend(k, 0x3a0c18, .30),
              ]),
            );
          }
        }
      }
    });
    // A teapot.
    place(392, 884, 1, 0, () {
      shade(8, 5, 190, 22, .5, 7, 0x2a1612);
      path('M 66 -52 C 108 -58 112 -6 66 -10', 0x2f6f84, 9);
      path('M 66 -53 C 104 -58 107 -8 66 -11', 0x9fd0d8, 2, .8);
      path(
        'M -58 -32 C -86 -36 -90 -66 -104 -74 L -92 -80 C -74 -70 -72 -58 -52 -56 Z',
        grad(-104, 0, -52, 0, const [0x8fc6d0, 0x3f8a9c, 0x2a6478]),
      );
      path(
        'M -58 -6 C -76 -30 -66 -78 -28 -84 L 34 -84 C 70 -78 80 -30 62 -6 C 50 6 -46 6 -58 -6 Z',
        grad(-66, 0, 74, 0, const [0x7fbcc8, 0x3f8ea0, 0x1f5468]),
      );
      path('M -48 -20 C -62 -44 -50 -72 -30 -77', 0xffffff, 5, .5);
      for (int i = 0; i < 5; i++) {
        place(-34 + i * 18.6, -42, 1, 0, () {
          path(star(9.6, 8, .62), 0xf7e6c0);
          path(star(5, 8, .6), 0xc9663a);
        });
      }
      path(
        'M -66 -22 Q 2 -8 72 -22 M -64 -62 Q 2 -52 70 -62',
        0xf7e6c0,
        1.8,
        .9,
      );
      path(
        'M -30 -84 Q 3 -108 36 -84 Z',
        grad(-30, 0, 36, 0, const [0x8fc6d0, 0x3f8a9c, 0x2a6478]),
      );
      dot(3, -100, 7, radial(1, -102, 9, const [0xffe6ac, 0xc9843a]));
    });
    // The glass with tea and lemon.
    place(246, 892, 1, 0, () {
      shade(4, 6, 92, 15, .5, 6, 0x2a1612);
      oval(
        0,
        3,
        41,
        8,
        grad(-41, 0, 41, 0, const [0xffffff, 0xe6eaf0, 0xb4bccb]),
      );
      path(
        'M -21 -60 L -17 0 Q 0 6 17 0 L 21 -60 Z',
        grad(-21, 0, 21, 0, const [0xf3b45c, 0xd9802c, 0x9c4c18]),
      );
      path('M -23 -72 L -17 0 Q 0 6 17 0 L 23 -72', 0xffffff, 1.6, .8);
      oval(0, -60, 21, 4.6, 0xffcf86);
      place(3, -61, 1, 0, () {
        oval(0, 0, 13, 3.6, 0xffe46a);
        oval(0, 0, 10.4, 2.7, 0xfff6b8);
        for (int i = 0; i < 6; i++) {
          line(0, 0, 10 * cos(i * pi / 3), 2.6 * sin(i * pi / 3), 0xffd63e, .9);
        }
      });
      oval(0, -72, 23, 5, 0xffffff, 1.4, .8);
      line(-15, -54, -12, -10, 0xffffff, 3, .5);
    });
  }

  /// Steam: slow ribbons that turn round themselves.
  void _steam(double x, double y, double z, double seed) {
    for (int k = 0; k < 3; k++) {
      final f = (t * .13 + k / 3 + seed) % 1, a = sin(pi * f);
      final at = [
        for (int i = 0; i <= 9; i++)
          p(
            x +
                (k - 1) * 7 * z +
                (3 + 17 * f + i * 1.3) *
                    z *
                    sin(i * .72 + t * .9 + k * 2.1 + seed * 9),
            y - (96 * f + i * 9.0 * (.5 + f)) * z,
          ),
      ];
      path(through(at), 0xffffff, (9 + 9 * f) * z, a * .13);
      path(through(at), 0xffffff, (3 + 3 * f) * z, a * .30);
    }
  }

  @override
  void paintWorld() {
    final down = _down;
    group(() {
      c.translate(0, down);
      layer('out');
      // Smoke of the far house.
      final at = [
        for (int i = 0; i <= 8; i++)
          p(428 + i * 6.0 + 5 * sin(i * .8 - t * .6), 612.0 - i * 9),
      ];
      path(through(at), 0xeef3f9, 8, .28);
      path(through(at), 0xffffff, 3, .30);
      // Snow, far and near; it stays small behind the words.
      final r = Random(77), flakes = <int, Path>{};
      for (int i = 0; i < 230; i++) {
        final near = i % 5 == 0,
            v = near
                ? .085 + r.nextDouble() * .05
                : .040 + r.nextDouble() * .035,
            f = (r.nextDouble() + t * v) % 1,
            x0 = r.nextDouble() * 620 - 40;
        final x = x0 + (near ? 26 : 12) * sin(t * .5 + i) + 34 * f,
            y =
                f * 960 - 120, // down past the sill
            words = smooth(10, 60, y + down) * (1 - smooth(596, 650, y + down));
        final z = (near ? 3.4 : 1.2 + (i % 3) * .5) * (1 - .45 * words),
            a = near ? .85 * (1 - .84 * words) : .8 * (1 - .74 * words);
        (flakes[(a * 20).round() * 100 + (z * 5).round()] ??= Path()).addOval(
          Rect.fromCircle(center: p(x, y), radius: z),
        );
      }
      flakes.forEach((k, f) => path(f, 0xffffff, 0, (k ~/ 100) / 20));
      layer('frame');
      // The room is warm: lamplight from the right.
      dot(
        420,
        830,
        300,
        radial(420, 830, 300, const [0xffc070, 0xffa050], const [.36, 0]),
      );
      layer('table');
      _steam(246, 818, 1, .1);
      _steam(290, 800, .8, .6);
      rect(
        -10,
        _sill,
        560,
        220,
        radial(
          360,
          850,
          330,
          const [0xffd894, 0xffb060],
          [.28 + .02 * sin(t * 2), 0],
        ),
      );
    });
  }
}
