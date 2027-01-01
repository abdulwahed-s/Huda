import 'dart:math' hide e;
import 'dart:typed_data';
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../../../../../core/quran/surah_data.dart' as data;
import '../../engine/ink.dart';
import '../../engine/lettering.dart';
import '../../engine/noise.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../quran_page.dart';

/// The illuminated opening of a Mushaf: lapis, gold and flowers around a calm
/// sheet. Light moves slowly over the gold, as when a page is held. With
/// [night] it is a dark sheet with rose and gold.
class DecoratedPage extends QuranPage {
  DecoratedPage(QuranWords text, {bool night = false})
    : super(text, night ? _nightInks : _dayInks);

  static const _dayInks = FilmPalette(
    gold: 0xc8903f,
    gleam: 0xffe8a0,
    ink: 0x132536,
    accent: 0x9e251b,
    enamel: 0x123b74,
    sheet: [0xfffbde, 0xfbeac8, 0xd69e61],
    night: false,
  );
  static const _nightInks = FilmPalette(
    gold: 0xd9ad62,
    gleam: 0xffe9b4,
    ink: 0xfff2df,
    accent: 0xffcf8f,
    enamel: 0x4a1f3a,
    sheet: [0x1a2140, 0x131833, 0x0b0f24],
    night: true,
  );

  @override
  WordInk get words => night
      ? const WordInk(
          ink: 0xf8ecd2,
          lit: 0xffc766,
          glow: 0xffb95a,
          glowAlpha: .22,
          second: 0xd8cbb6,
        )
      : const WordInk(
          ink: 0x17233a,
          lit: 0xb02a14,
          glow: 0xffe9a8,
          glowAlpha: .85,
          second: 0x4c4a4a,
        );
  @override
  (double, double) get room => (236, 772);
  @override
  double get margin => -6;
  @override
  double get column => 436;
  @override
  double get largest => 58;
  @override
  double get smallest => 44;

  @override
  Future<void> prepareWorld() => Future.wait([
    bakePixels(this, 'paper', _all, 1, 3, _paper(night)),
    bake('art', _all, _art, 2.2),
    bake('gold', _all, _goldwork, 2.2),
  ]);

  static final _all = box(0, 0, leafWidth, leafHeight);

  static PixelField _paper(bool night) {
    final m = Noise(8), lit = Rgb.hex(night ? 0x222a4e : 0xfffaec);
    final edge = Rgb.hex(night ? 0x0d1128 : 0xefd9ac);
    return (n, x, y) {
      final d = sqrt(pow((x - 270) / 330, 2) + pow((y - 500) / 560, 2));
      final v =
          (n.fbm(x * .012, y * .012, 5) - .5) * .16 +
          (m.at(x * .9, y * .16) - .5) * .035 +
          (m.at(x * 2, y * 2) - .5) * .03;
      return (
        lit.mix(edge, clamp(pow(d, 2.4) * .8 + v * .6)) * (1 + v * .35),
        1,
      );
    };
  }

  // -------------------------------------------------------------- the frame

  static const _gilt = 0xe9bb5c, _bright = 0xf2c667, _pale = 0xffedb4;
  static const _red = 0xc8322a, _blue = 0x1c5b9c, _rust = 0xffcf8f;

  static const _rule = Rect.fromLTWH(16, 128, 508, 724);

  /// Clears what is drawn under it.
  static Paint get _cut => Paint()..blendMode = BlendMode.dstOut;

  /// 1 for the piece above the text, less for the flatter one under it.
  double _flat = 1;
  double _v(double y) => 214 - (214 - y) * _flat;

  /// The same art again, turned over and flatter, under the text.
  void _under(void Function() f) => group(() {
    c.translate(0, 996);
    c.scale(1, -1);
    _flat = .80;
    f();
    _flat = 1;
  });

  /// The head-piece: a cusped dome of lapis over the text.
  Path _dome(double grow) {
    final half = Path()
      ..moveTo(270, 34 - grow * 1.3)
      ..cubicTo(286, 52 - grow, 300, 54 - grow, 316, 58 - grow)
      ..cubicTo(332, 62 - grow, 336, 76 - grow, 352, 78 - grow)
      ..cubicTo(374, 80 - grow, 378, 96 - grow, 396, 98 - grow)
      ..cubicTo(420, 100 - grow, 424, 116 - grow, 442, 118 - grow)
      ..cubicTo(470, 122 - grow, 486, 134 - grow, 510 + grow, 138 - grow)
      ..lineTo(510 + grow, 214 + grow)
      ..lineTo(270, 214 + grow)
      ..close();
    return Path.combine(
      PathOperation.union,
      half,
      half.transform(_flip(-1, 1, 540, 0)),
    ).transform(_flip(1, _flat, 0, 214 * (1 - _flat)));
  }

  static Float64List _flip(double sx, double sy, double dx, double dy) =>
      Float64List(16)
        ..[0] = sx
        ..[5] = sy
        ..[10] = 1
        ..[15] = 1
        ..[12] = dx
        ..[13] = dy;

  /// A vine that curls into itself, with leaves and small flowers unless only
  /// its [gold] is wanted.
  void _scroll(
    double x,
    double y,
    double r,
    double start,
    double turn, {
    required bool gold,
    required int seed,
  }) {
    final vine = Path(), at = <(Offset, double)>[];
    const n = 60;
    for (int i = 0; i <= n; i++) {
      final v = i / n, rr = r * (1 - .80 * v), a = start + turn * v * 4.7;
      final q = p(x + cos(a) * rr, y + sin(a) * rr);
      i == 0 ? vine.moveTo(q.dx, q.dy) : vine.lineTo(q.dx, q.dy);
      if (i > 2 && i % 6 == 0) at.add((q, a + turn * pi / 2));
    }
    path(vine, _gilt, 1.6);
    if (gold) return;
    for (final (i, (q, a)) in at.indexed) {
      final z = (1 - i / at.length * .45) * r / 34;
      place(q.dx, q.dy, z, a + pi / 2 + (i.isEven ? .85 : -.85), () {
        path(
          'M 0 0 C -5 -4 -5 -11 1 -15 C 6 -10 5 -4 0 0 Z',
          i % 3 == 0 ? 0x7fd0c4 : 0xf4dc9c,
        );
        path('M 0 -1 Q -.4 -8 .8 -13', 0x9c6a26, .7, .8);
      });
      if (i.isEven) continue;
      place(q.dx, q.dy, z * .9, a, () {
        final ink = const [0xf4907c, 0xfff0dc, 0xf6b9c4][(i + seed) % 3];
        for (int k = 0; k < 5; k++) {
          place(
            0,
            0,
            1,
            tau * k / 5,
            () => path('M 0 0 C -3 -2 -4 -6 0 -7.4 C 4 -6 3 -2 0 0 Z', ink),
          );
        }
        dot(0, 0, 1.7, _red);
      });
    }
  }

  void _tulip() {
    outline(
      'M 0 6 C -15 2 -8 -10 -15 -19 Q -9 -18 -6 -12 Q -6 -20 1 -25 Q 0 -15 6 -12 Q 10 -20 14 -20 C 9 -12 15 1 0 6',
      grad(-10, 1, 13, -14, [0x67133f, 0xe92727, 0xfa7547, 0x98122d]),
      0xffdf95,
      1,
    );
    path(
      'M -11 -15 Q -3 -10 0 4 Q 2 -8 6 -13 M -1 -1 Q -5 -14 0 -20 M 2 2 Q 8 -3 9 -10',
      0xffedb3,
      .89,
    );
    path('M -9 0 L 0 9 L 9 0 Q 2 5 -9 0', 0x79cbb7);
  }

  void _peony() {
    for (int j = 0; j < 3; j++) {
      for (int i = 0; i < 8; i++) {
        place(0, 0, 1 - j * .23, tau * (i + .5 * j) / 8, () {
          outline(
            'M 0 0 Q -11 -8 -7 -16 Q -9 -20 -2 -20 Q 1 -24 5 -19 Q 9 -17 6 -13 Q 8 -6 0 0',
            grad(0, 0, 1, -21, [0x67183e, 0xc35170, 0xffbea7, 0xfff0cc]),
            0x662240,
            .58,
          );
          path('M -2 -6 L -4 -17 M 1 -6 L 3 -17', 0xad4768, .69, .71);
        });
      }
    }
    dot(0, 0, 5.4, 0x8c372d);
    for (int j = 0; j < 9; j++) {
      final a = tau * j / 9;
      dot(3.7 * cos(a), 3.7 * sin(a), 1.28, gleam);
    }
  }

  void _flower(double x, double y, double z, double a, bool peony) =>
      place(x, y, z, a, peony ? _peony : _tulip);

  void _panel({required bool gold}) {
    final dome = _dome(0), around = _dome(3);
    if (!gold) {
      _rays(around);
      path(around, 0xfff3cf);
      path(around, 0x8c5a24, .8);
      final lapis = night ? 0x3c1734 : 0x123e86;
      path(
        dome,
        grad(0, _v(34), 0, 214, [
          blend(lapis, 0x4a8ad0, night ? .05 : .25),
          lapis,
          night ? 0x200c22 : 0x0a2558,
        ]),
      );
    }
    final z = _flat < 1 ? .88 : 1.0;
    mask(dome, () {
      mirror(() {
        for (final (i, (x, y, r, a, turn)) in const [
          (330.0, 104.0, 30.0, 2.6, 1.0),
          (392.0, 138.0, 30.0, -2.4, -1.0),
          (456.0, 164.0, 31.0, 2.4, 1.0),
          (300.0, 62.0, 18.0, 1.2, -1.0),
          (366.0, 98.0, 15.0, .4, 1.0),
          (430.0, 128.0, 16.0, .4, 1.0),
          (498.0, 188.0, 22.0, -2.2, -1.0),
          (494.0, 150.0, 13.0, 1.2, 1.0),
        ].indexed) {
          _scroll(x, _v(y), r * z, a, turn, gold: gold, seed: i);
        }
        for (final (x, y, r, a, peony) in const [
          (392.0, 138.0, .66, .2, true),
          (330.0, 104.0, .60, 0.0, true),
          (456.0, 166.0, .66, -.2, true),
          (424.0, 110.0, .54, .5, false),
          (362.0, 78.0, .50, .35, false),
          (498.0, 186.0, .56, -.6, false),
        ]) {
          // Where a flower lies over the gold, no light runs through it.
          gold
              ? c.drawCircle(p(x, _v(y)), (peony ? 26 : 15) * r * z, _cut)
              : _flower(x, _v(y), r * z, a, peony);
        }
      });
      gold
          ? c.drawCircle(p(270, _v(74)), 21, _cut)
          : _flower(270, _v(74), .82, 0, true);
    });
    path(dome, _bright, 2.2);
    path(_dome(-5), _gilt, .8, .9);
  }

  /// Fine rays around the edge, tipped with buds.
  void _rays(Path edge) {
    final m = edge.computeMetrics().first;
    for (int i = 0; i * 9.4 < m.length; i++) {
      final at = m.getTangentForOffset(i * 9.4)!.position;
      if (at.dy > 205) continue;
      final up =
          11.0 +
          (i % 4 == 0
              ? 15
              : i.isEven
              ? 6
              : 0);
      place(at.dx, at.dy, 1, (at.dx - 270) / 270 * .55, () {
        line(0, 0, 0, -up, night ? gold : _blue, .95, .9);
        if (i % 4 == 0) {
          c.translate(0, -up);
          path(
            'M 0 -9 C -4.6 -4 -3 0 0 1.4 C 3 0 4.6 -4 0 -9 Z',
            night ? _rust : _red,
          );
        } else {
          dot(0, -up, i.isEven ? 1.7 : 1.2, night ? _rust : _blue);
        }
      });
    }
  }

  /// The surah's name on gold, held by two smaller stars.
  void _cartouche({required bool gold}) {
    const shape =
        'M 270 126 C 330 126 352 132 376 132 C 384 146 396 150 408 160 C 396 170 384 174 376 188 C 352 188 330 194 270 194 C 210 194 188 188 164 188 C 156 174 144 170 132 160 C 144 150 156 146 164 132 C 188 132 210 126 270 126 Z';
    if (gold) {
      c.drawPath(d(shape), _cut);
      return path(shape, _pale, 1.5);
    }
    path(shape, 0x0a1d40, 0, .6);
    path(
      shape,
      grad(
        132,
        126,
        408,
        194,
        night
            ? [0x8c5a2c, 0xe8bd6c, 0xffeab4, 0xd9a24c, 0x9c6a30]
            : [0xb87a2c, _bright, 0xfff0b8, 0xe8b14e, 0xb87a2c],
      ),
    );
    place(270, 160, .90, 0, () {
      c.translate(-270, -160);
      path(shape, night ? 0x2a1030 : 0xfffaea);
      path(shape, 0xb87a2c, 1);
    }, .84);
    // As the Mushaf writes it above the first ayah.
    final name = data.surah[text.surah - 1]['arabicName'] as String;
    say(
      name,
      270,
      157,
      oneLine(name, 31, 214, face: FilmFonts.hafs),
      260,
      colour: night ? 0xffe2a0 : 0x8f1f16,
      face: FilmFonts.hafs,
      height: 1.3,
    );
    path(shape, _pale, 1.5);
    mirror(
      () => place(436, 184, 1, 0, () {
        path(star(17, 8, .76), _bright);
        path(star(13, 8, .72), night ? enamel : 0xa82a20);
        path(star(7.4, 8, .6), _pale);
        dot(0, 0, 2, 0x123e86);
      }),
    );
  }

  /// Flowers instead of a name, on the lower piece.
  void _medallion({required bool gold}) => group(() {
    const shape =
        'M 270 132 C 306 132 322 140 336 160 C 322 180 306 188 270 188 C 234 188 218 180 204 160 C 218 140 234 132 270 132 Z';
    c.translate(0, _v(160) - 160);
    if (gold) {
      c.drawPath(d(shape), _cut);
    } else {
      path(
        shape,
        grad(204, 132, 336, 188, [
          0xb87a2c,
          _bright,
          0xfff0b8,
          0xe8b14e,
          0xb87a2c,
        ]),
      );
      place(270, 160, .88, 0, () {
        c.translate(-270, -160);
        path(shape, night ? 0x2a1030 : 0xa82a20);
      }, .82);
      for (final s in const [-1.0, 1.0]) {
        _flower(270 + s * 30, 162, .52, s * 1.35 + pi, false);
      }
      _flower(270, 160, .80, 0, true);
    }
    path(shape, _pale, 1.4);
  });

  void _art() {
    void frame(double inset, int k, double w) =>
        path(Path()..addRect(_rule.deflate(inset)), k, w);
    frame(0, night ? 0x6a3a50 : 0x154a90, 6);
    frame(0, _gilt, 3);
    frame(8, night ? 0xc98a5c : _red, 1);
    // Small leaves run beside the text.
    mirror(() {
      for (double y = 236; y < 770; y += 19) {
        place(20, y, 1, 0, () {
          path(
            'M 0 -7 C -3 -3 -3 3 0 7 C 3 3 3 -3 0 -7 Z',
            night ? _rust : _blue,
            0,
            .85,
          );
          dot(0, 9.5, 1.3, _red);
        });
      }
    });
    _panel(gold: false);
    _cartouche(gold: false);
    _under(() {
      _panel(gold: false);
      _medallion(gold: false);
    });
  }

  /// Only what is gold, for the moving light.
  void _goldwork() {
    path(Path()..addRect(_rule), 0xffffff, 2.6);
    // The rules run behind the two pieces.
    c.drawPath(_dome(3), _cut);
    _under(() => c.drawPath(_dome(3), _cut));
    _panel(gold: true);
    _cartouche(gold: true);
    _under(() {
      _panel(gold: true);
      _medallion(gold: true);
    });
  }

  @override
  void paintWorld() {
    layer('paper');
    layer('art');
    // The light crosses the page slowly, once on the way in and once out.
    final x = 270 + 460 * sin(t * .30 - 1.1);
    c.saveLayer(_all, Paint());
    layer('gold');
    c.drawRect(
      _all,
      Paint()
        ..blendMode = BlendMode.srcIn
        ..shader = grad(
          x - 190,
          0,
          x + 190,
          170,
          [0xfff2c0, 0xfffbe6, 0xffffff, 0xfffbe6, 0xfff2c0],
          null,
          [0, .55, 1, .55, 0],
        ),
    );
    c.restore();
    dot(
      x,
      480,
      460,
      radial(x, 480, 460, [0xffffff, 0xffffff], [night ? .05 : .16, 0]),
    );
  }
}
