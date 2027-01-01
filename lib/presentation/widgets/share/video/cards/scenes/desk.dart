import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/film.dart';
import '../../engine/noise.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../card_page.dart';
import 'scene_kit.dart';

/// To my teacher: a writing desk from above. On the sheet the first letters
/// are written, each measured with the dots of the pen, as every teacher of
/// writing shows it; the light of the window wanders over the desk.
class DeskPage extends CardPage {
  DeskPage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xa8763a,
          gleam: 0xfff0cc,
          ink: 0x2c241e,
          accent: 0x9c2f1c,
          sheet: [0xfcf6e8, 0xf0e2c6, 0xc9ab80],
          night: false,
        ),
      );

  @override
  WordInk get words => const WordInk(
    ink: 0x2a221c,
    lit: 0xb02a18,
    glow: 0xffffff,
    glowAlpha: .8,
    second: 0x51443a,
  );
  @override
  CardInk get cover =>
      const CardInk(ink: 0x2c241e, second: 0x5b4c40, accent: 0x9c2c18);
  @override
  (double, double) get coverRoom => (56, 430);
  @override
  (double, double) get ayahRoom => (50, 590);
  @override
  (double, double) get letterRoom => (44, 594);
  @override
  double get coverSize => 116;
  @override
  FilmNature get nature => around(NatureSound.page);

  double get _down => mix(mix(0, 124, rise), 122, back);

  static (Rgb, double) _paper(Noise n, double x, double y) {
    final v =
            (n.fbm(x * .010, y * .010, 5) - .5) * .07 +
            (n.at(x * .9, y * .9) - .5) * .018 +
            (n.fbm(x * .10, y * .02, 2) - .5) * .02,
        d = sqrt(pow((x - 200) / 560, 2) + pow((y - 200) / 900, 2));
    return (
      Rgb.hex(0xfffaee).mix(Rgb.hex(0xf5e8cd), smooth(.2, 1.1, d)) * (1 + v),
      1,
    );
  }

  static (Rgb, double) _wood(Noise n, double x, double y) {
    final a = n.fbm(x * .0045 + 1.6 * n.fbm(x * .003, y * .02, 3), y * .055, 5),
        ring = .5 + .5 * sin((a * 9 + y * .035) * 3.1);
    final k = Rgb.hex(0x8a5836)
        .mix(Rgb.hex(0xb98052), smooth(.25, .7, a))
        .mix(Rgb.hex(0xd9a670), ring * .35);
    return (k * (1 + (n.at(x * .25, y * 1.7) - .5) * .10), 1);
  }

  static const _edge = 846.0;

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      bakePixels(this, 'wood', box(-10, 700, 560, 420), 1.4, 3, _wood),
      bakePixels(this, 'paper', box(-10, -150, 560, _edge + 150), 1, 9, _paper),
      bake('rule', box(-10, 440, 560, 420), _rules, 2.2),
      bake('things', box(-10, 760, 560, 350), _things, 2.4),
      bake('leaves', box(-20, 420, 600, 560), _shadow, 1),
    ]);
  }

  /// Thin lines drawn with a point, and the paper's lower edge.
  void _rules() {
    for (final y in const [644.0, 756.0]) {
      line(20, y, 520, y, 0xb98a78, .9, .5);
      if (y > 600) line(20, y - 56, 520, y - 56, 0xb98a78, .7, .30);
    }
    rect(28, 560, 1, 292, 0xc4685a, .35);
  }

  void _things() {
    rect(
      -10,
      _edge,
      560,
      20,
      grad(
        0,
        _edge,
        0,
        _edge + 20,
        const [0x2a160c, 0x2a160c],
        null,
        const [.5, 0],
      ),
    );
    // Two reed pens, the inkwell and a glass of tea.
    void pen(
      double x,
      double y,
      double a,
      double l,
      int k,
    ) => place(x, y, 1, a, () {
      c.drawRect(
        box(-l / 2, 6, l, 12),
        brush(0x1c0e08, 0, .42)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
      path(
        'M ${-l / 2} -7 L ${l / 2 - 26} -7 L ${l / 2} -1.6 L ${l / 2} 1.6 L ${l / 2 - 34} 7 L ${-l / 2} 7 Z',
        grad(0, -7, 0, 7, [
          blend(k, 0xfff0cc, .55),
          k,
          blend(k, 0x2a160c, .45),
        ]),
      );
      path(
        'M ${l / 2 - 26} -5 L ${l / 2} -1.6 L ${l / 2} 1.6 L ${l / 2 - 32} 5 Z',
        blend(k, 0xfff0cc, .7),
      );
      path(
        'M ${l / 2 - 9} -2.9 L ${l / 2} -1.6 L ${l / 2} 1.6 L ${l / 2 - 9} 3.2 Z',
        0x1e1712,
      );
      for (final f in const [-.30, .02, .26]) {
        line(l * f, -7, l * f, 7, blend(k, 0x2a160c, .5), 2, .7);
        line(l * f + 2, -7, l * f + 2, 7, 0xfff0cc, 1, .5);
      }
    });
    pen(210, 908, -.10, 330, 0xb57a42);
    pen(196, 946, .03, 300, 0x7c4a2a);
    shade(452, 916, 112, 112, .5, 9, 0x1c0e08);
    dot(
      448,
      906,
      50,
      radial(434, 890, 74, const [0xbfe0e6, 0x3f8496, 0x1c4a5c]),
    );
    oval(448, 906, 50, 50, 0xe9f6f6, 1.4, .8);
    for (int i = 0; i < 16; i++) {
      place(
        448,
        906,
        1,
        tau * i / 16,
        () => path('M 0 -47 Q 6 -41 0 -35 Q -6 -41 0 -47 Z', 0xf2d79a, 0, .9),
      );
    }
    dot(448, 906, 30, 0xf0d089);
    dot(448, 906, 26, radial(440, 896, 36, const [0x3a3440, 0x15121a]));
    path('M 432 896 Q 440 886 454 888', 0xffffff, 2, .5);
  }

  void _shadow() {
    Paint soft(double w) =>
        brush(0x5a3a24, w, 1)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    c.drawPath(
      d(
        'M 580 520 C 480 560 420 620 330 640 M 560 640 C 500 640 470 690 400 720 M 470 566 C 440 540 420 520 400 480',
      ),
      soft(5),
    );
    final r = Random(9);
    for (int i = 0; i < 44; i++) {
      final f = r.nextDouble();
      final (x, y) = switch (i % 3) {
        0 => (mix(330, 575, f), 640 - 118 * f),
        1 => (mix(400, 560, f), 720 - 84 * f),
        _ => (mix(400, 470, f), 480 + 86 * f),
      };
      group(() {
        c.translate(x + r.nextDouble() * 34 - 17, y + r.nextDouble() * 40 - 20);
        c.rotate(r.nextDouble() * tau);
        c.drawPath(
          d('M 0 0 C -13 -11 -12 -32 0 -46 C 12 -32 13 -11 0 0 Z'),
          soft(0),
        );
      });
    }
  }

  // ------------------------------------------------------------- the letters

  /// A stroke of a reed pen: its nib is held slanted, so the line swells and
  /// thins by itself. It touches the paper with a corner first.
  void _pen(String shape, double nib, double f) {
    if (f <= 0) return;
    final wide = nib * min(1.0, sqrt(f / .02));
    final n = Offset(cos(-1.02), sin(-1.02)) * wide / 2, out = Path();
    for (final m in d(shape).computeMetrics()) {
      final end = m.length * f;
      Offset? last;
      for (double l = 0; l <= end + 1.5; l += 1.5) {
        final q = m.getTangentForOffset(min(l, end))!.position;
        if (last != null) {
          out.addPolygon([last - n, last + n, q + n, q - n], true);
        }
        last = q;
      }
    }
    path(out, 0x241c18);
    path(out, 0x241c18, .8);
  }

  /// The square dot of the pen.
  void _nokta(double x, double y, double z, double f, [int k = 0xb8341f]) {
    if (f <= 0) return;
    path(
      'M $x ${y - z * f} L ${x + z * .92 * f} $y L $x ${y + z * f} L ${x - z * .92 * f} $y Z',
      k,
      0,
      .92,
    );
  }

  @override
  void paintWorld() {
    final down = _down;
    group(() {
      c.translate(0, down);
      layer('wood');
      layer('paper');
      layer('rule');
      // Three lines of practice; the first letters are there from the start.
      double w(double a, double b) =>
          e(1.0 + a * (duration - 4) / 10, 1.0 + b * (duration - 4) / 10);
      // Alif, five dots high.
      _pen('M 466 572 C 463 590 462 616 465 642', 15, 1);
      for (int i = 0; i < 5; i++) {
        _nokta(488, 579 + i * 14.2, 6.6, 1);
      }
      // Ba, and its dot.
      _pen(
        'M 408 612 C 408 634 396 642 366 643 C 338 644 322 640 316 622',
        15,
        w(0, 2.0),
      );
      _nokta(362, 668, 8, w(2.0, 2.4), 0x241c18);
      for (int i = 0; i < 5; i++) {
        _nokta(334 + i * 14.6, 628, 5.6, w(2.4 + i * .16, 2.7 + i * .16));
      }
      // Jim: its head, then the bowl that turns back under it.
      _pen('M 208 609 C 220 598 236 607 258 602', 14, w(3.5, 4.2));
      _pen(
        'M 256 603 C 226 612 196 632 200 660 C 204 688 238 692 262 676',
        14,
        w(4.2, 5.8),
      );
      _nokta(236, 650, 8, w(5.8, 6.2), 0x241c18);
      // Dal.
      _pen(
        'M 118 604 C 130 612 144 628 140 637 C 134 645 112 643 92 639',
        14,
        w(6.6, 8.0),
      );
      // The second line begins with the same alif.
      _pen('M 466 686 C 463 704 462 728 465 754', 15, w(8.4, 9.2));
      for (int i = 0; i < 5; i++) {
        _nokta(488, 692 + i * 14.2, 6.6, w(9.2 + i * .1, 9.4 + i * .1));
      }
      layer('things');
      // Light of the window with the shadow of a branch in it.
      final go = 60 * life, sun = .85 + .1 * sin(t * .5) + .05 * sin(t * 1.2);
      for (final x in const [40.0, 296.0]) {
        path(
          Path()
            ..moveTo(x + go, 380)
            ..lineTo(x + 206 + go, 380)
            ..lineTo(x + 96 + go, 1110)
            ..lineTo(x - 110 + go, 1110)
            ..close(),
          grad(
            0,
            400,
            0,
            900,
            const [0xfff6d6, 0xffe9b4],
            null,
            [0, .34 * sun],
          ),
        );
      }
      group(() {
        c.translate(go * .8 + 6 * sin(t * .8), 4 * sin(t * 1.05));
        c.rotate(.012 * sin(t * .9));
        layer('leaves', .15 * sun);
      });
      rect(
        -10,
        700,
        560,
        300,
        grad(0, 700, 0, 960, const [0x2a160c, 0x2a160c], null, const [0, .16]),
      );
    });
  }
}
