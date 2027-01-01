import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/film.dart';
import '../../engine/noise.dart';
import '../../engine/plants.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/strokes.dart';
import '../card_page.dart';
import 'scene_kit.dart';

/// Tears are allowed: rain runs down a window in the evening. Nothing hurries
/// it. While the ayah is recited it grows less, and the last drops hold the
/// light that comes back into the garden.
class PanePage extends CardPage {
  PanePage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0x9fa98c,
          gleam: 0xffe9c0,
          ink: 0xf4f5ee,
          accent: 0xf2d8a4,
          sheet: [0x5c7a80, 0x3b5760, 0x1f343f],
          night: true,
        ),
      );

  static const _shade = 0x142a35;

  @override
  bool get messageFirst => true;
  @override
  WordInk get words => const WordInk(
    ink: 0xf8f7ef,
    lit: 0xffdf9e,
    glow: 0xf4d49a,
    glowAlpha: .22,
    second: 0xe2eae8,
    shadow: 18,
    shadowColor: _shade,
  );
  @override
  CardInk get cover => const CardInk(
    ink: 0xf9f7ee,
    second: 0xe0e9e8,
    accent: 0xf3d9a2,
    shadow: _shade,
    blur: 18,
  );
  @override
  (double, double) get coverRoom => letterRoom;
  @override
  (double, double) get ayahRoom => (58, 600);
  @override
  (double, double) get letterRoom => (58, 660);

  @override
  FilmNature get nature => around(NatureSound.rain);

  static const _sill = 806.0;

  /// The rain grows less, and the light comes back.
  double get _after => e(duration * .30, duration * .92);

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      bake('garden', box(-30, -30, 600, 900), () => _garden(false), 1),
      bake('evening', box(-30, -30, 600, 900), () => _garden(true), 1),
      bake('beads', box(0, 0, 540, _sill), _beads, 2),
      bake('frame', box(-10, -10, 560, 980), _frame, 2),
      bake('cup', box(-60, -80, 130, 100), _cup, 3),
      bake('plant', box(-90, -190, 190, 230), _plant, 2.4),
    ]);
  }

  /// The garden outside, as a wet window shows it.
  void _garden(bool clear) {
    Paint soft(int k, double a, double b) =>
        brush(k, 0, a)..maskFilter = MaskFilter.blur(BlurStyle.normal, b);
    rect(
      -30,
      -30,
      600,
      900, //
      grad(
        0,
        -30,
        0,
        860,
        clear
            ? const [0x34596a, 0x47707b, 0x668580, 0xd9b27a, 0xd89a68, 0x54705c]
            : const [
                0x2f4a57,
                0x3f5e68,
                0x4e6b70,
                0x6d8781,
                0x5a7468,
                0x34503f,
              ],
        const [0, .32, .64, .77, .84, 1],
      ),
    );
    final r = Random(5);
    if (clear) {
      c.drawCircle(p(414, 624), 100, soft(0xffdc9c, .50, 44));
      c.drawCircle(p(414, 624), 34, soft(0xfff3d2, .9, 11));
    }
    // Hills, trees, a path: only their colours are left.
    c.drawOval(
      box(-120, 610, 420, 240),
      soft(clear ? 0x7f8f70 : 0x47645f, .85, 24),
    );
    c.drawOval(
      box(230, 636, 460, 240),
      soft(clear ? 0x8f8a62 : 0x4a675d, .85, 24),
    );
    for (int i = 0; i < 15; i++) {
      final x = -10 + i * 40.0 + r.nextDouble() * 18,
          y = 700 + r.nextDouble() * 40,
          z = 34 + r.nextDouble() * 30;
      c.drawCircle(
        p(x, y),
        z,
        soft(
          [0x2f5a4c, 0x3d6b50, 0x55764f][r.nextInt(3)],
          clear ? .75 : .7,
          15,
        ),
      );
      if (clear && x > 200) {
        c.drawCircle(p(x + 9, y - 12), z * .5, soft(0xe7bf72, .45, 13));
      }
    }
    c.drawPath(
      d('M 250 860 C 270 800 330 770 352 716 C 366 770 370 810 400 860 Z'),
      soft(clear ? 0xf2cf98 : 0x8a9c90, .8, 13),
    );
    for (int i = 0; i < 26; i++) {
      final x = r.nextDouble() * 540, y = 752 + r.nextDouble() * 60;
      c.drawCircle(
        p(x, y),
        5 + r.nextDouble() * 6,
        soft(
          [0xe58aa0, 0xf4c777, 0xf3eee6, 0xb39ad2][i % 4],
          clear ? .85 : .5,
          5,
        ),
      );
    }
    // Two far windows.
    for (final (x, y) in const [(108.0, 668.0), (130.0, 672.0)]) {
      c.drawCircle(p(x, y), 9, soft(0xffcf80, .9, 5));
      c.drawCircle(p(x, y), 26, soft(0xffb862, .35, 14));
    }
  }

  /// One drop on the glass: the garden stands in it upside down, light below.
  void _drop(double x, double y, double z, [double long = 1, double a = 1]) {
    final body = Path()
      ..moveTo(x, y - z * 1.15 * long)
      ..cubicTo(
        x + z * .62,
        y - z * .7 * long,
        x + z,
        y - z * .1,
        x + z * .92,
        y + z * .38,
      )
      ..cubicTo(
        x + z * .8,
        y + z * 1.08,
        x - z * .8,
        y + z * 1.08,
        x - z * .92,
        y + z * .38,
      )
      ..cubicTo(
        x - z,
        y - z * .1,
        x - z * .62,
        y - z * .7 * long,
        x,
        y - z * 1.15 * long,
      )
      ..close();
    path(
      body,
      grad(
        x,
        y - z * 1.1 * long,
        x,
        y + z,
        const [0x1d3a44, 0x54777a, 0xdfe9dc],
        const [0, .5, 1],
        const [.62, .34, .80],
      ),
      0,
      a,
    );
    path(body, 0x10262f, .5, .42 * a);
    oval(x - z * .30, y - z * .30, z * .20, z * .30, 0xffffff, 0, .92 * a);
    if (z > 3) {
      path(
        'M ${x - z * .5} ${y + z * .56} Q $x ${y + z * .98} ${x + z * .55} ${y + z * .5}',
        0xffffff,
        z * .13,
        .75 * a,
      );
    }
  }

  /// Small drops that stay where they are.
  void _beads() {
    final r = Random(71);
    for (int i = 0; i < 720; i++) {
      final x = r.nextDouble() * 540,
          y = r.nextDouble() * _sill,
          z = .8 + pow(r.nextDouble(), 4) * 4.4;
      // Where the words come the glass is clear: a drop there could be taken
      // for the dot of a letter.
      final clear =
          smooth(10, 56, y) *
          (1 - smooth(612, 660, y)) *
          smooth(6, 34, x) *
          (1 - smooth(506, 534, x));
      if (r.nextDouble() < clear) continue;
      _drop(x, y, z, 1 + r.nextDouble() * .25, .55);
    }
  }

  static const _posts = [(-10.0, 25.0), (525.0, 25.0)];
  void _frame() {
    // Painted wood round the glass; the panes meet under the words.
    const wood = [0x8fa59f, 0x5f7a78, 0x3c5558];
    for (final (x, w) in _posts) {
      rect(
        x,
        -10,
        w,
        _sill + 10,
        grad(x, 0, x + w, 0, x < 0 ? wood.reversed.toList() : wood),
      );
      line(x < 0 ? x + w : x, 0, x < 0 ? x + w : x, _sill, 0xd8e2d8, 1.4, .7);
      line(
        x < 0 ? x + w - 8 : x + 8,
        0,
        x < 0 ? x + w - 8 : x + 8,
        _sill,
        0x28403f,
        1.4,
        .6,
      );
    }
    rect(-10, 684, 560, 13, grad(0, 684, 0, 697, wood));
    line(-10, 684.6, 550, 684.6, 0xdfe8de, 1.2, .8);
    rect(264, 690, 12, 122, grad(264, 0, 276, 0, wood));
    line(264.6, 697, 264.6, 806, 0xdfe8de, 1, .7);
    // The sill.
    rect(
      -10,
      _sill,
      560,
      170,
      grad(0, _sill, 0, 960, [0x9fb0a5, 0x6a7f7a, 0x33484d]),
    );
    line(-10, _sill + 1, 550, _sill + 1, 0xf0f2e4, 2.4, .9);
    final r = Random(6);
    for (int i = 0; i < 240; i++) {
      final x = r.nextDouble() * 560 - 10, y = _sill + 5 + r.nextDouble() * 140;
      line(
        x,
        y,
        x + 14 + r.nextDouble() * 60,
        y + r.nextDouble() - .5,
        i.isEven ? 0xf0f2e4 : 0x28403f,
        .7 + r.nextDouble(),
        .13,
      );
    }
    line(-10, _sill + 62, 550, _sill + 62, 0x20353a, 2.4, .7);
    line(-10, _sill + 64.4, 550, _sill + 64.4, 0xdfe8de, 1, .4);
  }

  void _cup() {
    shade(3, 7, 96, 16, .45, 5, 0x14262c);
    oval(0, 4, 42, 8, grad(-42, 0, 42, 0, [0xf7f3e6, 0xcfd3c6, 0x90a09a]));
    path(
      'M -24 -36 C -24 -8 -16 3 -8 4 L 8 4 C 16 3 24 -8 24 -36 Z',
      grad(-24, 0, 24, 0, [0xfdf9ec, 0xe3e1d2, 0x9fada6]),
    );
    mask(d('M -24 -36 C -24 -8 -16 3 -8 4 L 8 4 C 16 3 24 -8 24 -36 Z'), () {
      for (int i = -2; i <= 2; i++) {
        place(i * 11.0, -18, 1, 0, () {
          path(star(5.6, 8, .6), 0x3f7a86);
          dot(0, 0, 1.6, 0xe0a24a);
        });
      }
      line(-26, -28, 26, -28, 0x3f7a86, 1.2);
      line(-26, -8, 26, -8, 0x3f7a86, 1.2);
    });
    path('M 23 -28 C 40 -30 40 -8 18 -8', 0xd9d8ca, 4);
    oval(0, -36, 24, 5, 0xfdf9ec);
    oval(0, -36, 21, 4, 0x8a4a22);
  }

  void _plant() {
    shade(4, 27, 110, 17, .45, 5, 0x14262c);
    path(
      'M -34 -22 L 34 -22 L 26 26 L -26 26 Z',
      grad(-34, 0, 34, 0, [0xd08a62, 0xa35d40, 0x633a32]),
    );
    rect(-38, -30, 76, 11, grad(-38, 0, 38, 0, [0xe8a880, 0xb06a4a, 0x70423a]));
    line(-38, -29.4, 38, -29.4, 0xffdcc0, 1.1, .8);
    final r = Random(3);
    for (int i = 0; i < 9; i++) {
      final a = (i - 4) * .22 + r.nextDouble() * .1,
          h = 78 + r.nextDouble() * 62;
      final x = sin(a) * h, y = -26 - cos(a) * h;
      path('M ${i * 4.0 - 16} -26 Q ${x * .3} ${y * .6} $x $y', 0x4f7f5c, 1.8);
      for (int j = 2; j < 8; j++) {
        final f = j / 8,
            xx = mix(i * 4.0 - 16, x, f * f * .5 + f * .5),
            yy = mix(-26, y, f);
        blade(
          xx,
          yy,
          15 - j * .6,
          a + (j.isEven ? 1.0 : -1.0),
          dark: 0x28523f,
          hi: 0x8fb98a,
        );
      }
      if (i.isOdd) {
        blossom(
          x,
          y,
          11,
          i * 1.0,
          turn: .8,
          k: const [0xd8dcec, 0xffffff, 0xffffff],
          heart: 0xe0b45c,
        );
      } else {
        place(
          x,
          y,
          .5,
          a,
          () => path('M 0 6 C -8 0 -6 -12 0 -20 C 6 -12 8 0 0 6 Z', 0xeef2ea),
        );
      }
    }
  }

  /// How much of the rain still falls at a time.
  double _raining(double at) => 1 - .94 * e(duration * .28, duration * .86, at);

  /// Rain outside, out of focus.
  void _rain() {
    final r = Random(40), s = Strokes();
    for (int i = 0; i < 130; i++) {
      final x = r.nextDouble() * 580 - 20,
          v = .9 + r.nextDouble() * .5,
          f = (r.nextDouble() + t * v) % 1;
      if (i / 130 >= _raining(t - f / v)) continue;
      final y = f * 900 - 60;
      s.line(x, y, x - 3, y + 42 * v, 0xdfeceb, 1.4, .16);
    }
    s.paint(this);
  }

  /// Drops that run down: they wait, let go, and wait again.
  void _runners() {
    final r = Random(16);
    for (int i = 0; i < 26; i++) {
      final x0 = 44 + r.nextDouble() * 452,
          long = 11.0 + r.nextDouble() * 11,
          off = r.nextDouble(),
          z = 3.4 + r.nextDouble() * 3,
          phase = r.nextDouble() * tau,
          stay = r.nextDouble();
      final turns = t / long + off, f = turns % 1;
      if (stay >= .12 + .88 * _raining(t - f * long)) continue;
      double fall(double f) =>
          f +
          .052 * sin(f * tau * 3 + phase) +
          .020 * sin(f * tau * 7 + phase * 2);
      double way(double y) =>
          x0 + 7 * sin(y * .013 + phase) + 3 * sin(y * .041 + phase * 2);
      // Down past the sill, until its wet way is gone too.
      final top = -30.0,
          y = mix(top, _sill + 200, (fall(f) - fall(0)) / (fall(1) - fall(0)));
      // The wet way behind it.
      final trail = Path();
      final from = max(top, y - 190);
      for (double q = from; q <= y; q += 9) {
        q == from ? trail.moveTo(way(q), q) : trail.lineTo(way(q), q);
      }
      // Behind the words only its wet way is seen, softly. The message, which
      // comes first here, reaches down further than the ayah.
      final low = mix(668, 612, u(hold + .4, hold + 2)),
          soft = 1 - .80 * smooth(6, 48, y) * (1 - smooth(low, low + 48, y));
      path(
        trail,
        grad(0, from, 0, y, const [0xeaf3ef, 0xeaf3ef], null, [0, .34 * soft]),
        z * .85,
      );
      path(
        trail,
        grad(0, from, 0, y, const [0x15303a, 0x15303a], null, [0, .30 * soft]),
        z * .28,
      );
      _drop(way(y), y, z, 1.35, soft);
    }
  }

  @override
  void paintWorld() {
    final after = _after;
    layer('garden');
    layer('evening', after);
    _rain();
    // The words lie on the calm upper pane. Without a recitation the message
    // is still there when the light comes back, so the calm reaches further.
    final calm = recited ? 700.0 : 770.0;
    rect(
      -10,
      0,
      560,
      calm,
      grad(
        0,
        0,
        0,
        calm,
        const [0x142a35, 0x142a35, 0x142a35],
        const [0, .72, 1],
        [.34, recited ? .22 : .32, 0],
      ),
    );
    layer('beads', .9);
    if (after > 0) {
      // Light from low on the right finds the drops.
      dot(
        414,
        624,
        300,
        radial(414, 624, 300, const [0xffe3ac, 0xffc67e], [.18 * after, 0]),
      );
    }
    _runners();
    layer('frame');
    rect(
      -10,
      _sill,
      560,
      160,
      radial(372, _sill, 360, const [0xffd99a, 0xffbe74], [.34 * after, 0]),
    );
    place(396, 852, 1.02, 0, () => layer('cup'));
    for (int k = 0; k < 2; k++) {
      final at = [
        for (int i = 0; i <= 9; i++)
          p(
            392 + k * 12 + (3 + i * .9) * sin(i * .7 + t * .8 + k * 2) * i / 9,
            812.0 - i * 9,
          ),
      ];
      path(through(at), 0xf4f6ee, 6, .10);
      path(through(at), 0xf4f6ee, 2, .20);
    }
    place(112, 838, .96, .004 * sin(t * .5), () => layer('plant'));
  }
}
