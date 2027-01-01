import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/noise.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../quran_page.dart';

/// Afternoon light: a white wall, sun through an arched window, and the shadow
/// of an olive branch that moves when the air does.
class LightPage extends QuranPage {
  LightPage(QuranWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xb07a3c,
          gleam: 0xfff3d6,
          ink: 0x1f2d3f,
          accent: 0xa8481f,
          sheet: [0xfff6e6, 0xf1e4d2, 0xc7c6cf],
          night: false,
        ),
      );

  @override
  WordInk get words => const WordInk(
    ink: 0x1f2d3f,
    lit: 0xa8481f,
    glow: 0xfff3cf,
    glowAlpha: .75,
    second: 0x42505f,
  );
  @override
  (double, double) get room => (150, 800);
  @override
  double get largest => 66;
  @override
  double get column => 440;

  static final _all = box(0, 0, leafWidth, leafHeight);

  late final List<_Twig> _twigs = () {
    final r = Random(9);
    _Twig twig(
      double x,
      double y,
      double degrees,
      double length,
      double bend,
      double soft,
      double dark,
    ) {
      final leaves = <_Leaf>[], n = (length / 21).round();
      for (int i = 1; i <= n; i++) {
        final f = i / n;
        for (final side in const [-1, 1]) {
          if (i == n && side > 0) continue;
          leaves.add((
            at: f - .02 * r.nextDouble(),
            length: mix(58, 38, f) * mix(.85, 1.15, r.nextDouble()),
            wide: mix(7.6, 5.4, f) * mix(.85, 1.2, r.nextDouble()),
            angle: i == n
                ? 0
                : side * mix(.95, .55, f) * mix(.8, 1.2, r.nextDouble()),
            own: r.nextDouble() * 9,
          ));
        }
      }
      return _Twig(x, y, degrees * pi / 180, length, bend, soft, dark, leaves);
    }

    // Nearest the wall is sharpest. Most of it stays clear of the words.
    return [
      twig(560, 60, 158, 330, .55, 3.2, .80),
      twig(575, 150, 171, 250, .40, 4.6, .72),
      twig(470, -30, 118, 250, -.35, 6.0, .62),
      twig(585, 300, 190, 170, -.4, 5.0, .62),
      twig(-40, 905, -22, 330, -.55, 4.4, .74),
      twig(40, 1000, -52, 260, .45, 7.0, .60),
      twig(330, -40, 82, 150, .5, 9.0, .45),
    ];
  }();

  @override
  Future<void> prepareWorld() => Future.wait([
    bakePixels(this, 'wall', _all, 1, 17, _wall),
    bakePixels(this, 'window', box(-40, 0, 620, 960), .5, 1, _window),
    for (final (i, twig) in _twigs.indexed)
      bakePixels(
        this,
        'leaf$i',
        box(
          -_long * .12,
          -_wide - twig.soft,
          _long * 1.24,
          (_wide + twig.soft) * 2,
        ),
        1,
        1,
        _leafShadow(twig.soft, twig.dark),
      ),
  ]);

  /// The plaster: broad trowel marks and fine grain, lit from the left.
  static (Rgb, double) _wall(Noise n, double x, double y) {
    double height(double x, double y) =>
        n.fbm(x * .010 + y * .004, y * .018 - x * .003, 4) * 2.4 +
        n.fbm(x * .09, y * .11, 3) * .34;
    final slope = height(x - 1.2, y - .9) - height(x + 1.2, y + .9);
    return (
      const Rgb(1, .945, .855).mix(
            const Rgb(1, .890, .741),
            smooth(200, 960, y) * .55 + smooth(120, 540, x) * .22,
          ) *
          (1 + slope * .20),
      1,
    );
  }

  /// The wall around the light of a pointed window, which leans as the sun
  /// does: sharp at the top, softer where the light has travelled further.
  static (Rgb, double) _window(Noise n, double x, double y) {
    final across = x - 282 + (y - 480) * .115, down = y + (x - 270) * .10;
    const half = 226.0, spring = 236.0;
    final double inside;
    if (down > spring) {
      inside = half - across.abs();
    } else {
      // Two arcs that meet in a point.
      final dx = across.abs() + 96, dy = down - spring;
      inside = half + 96 - sqrt(dx * dx + dy * dy);
    }
    final soft = mix(5, 15, smooth(80, 900, y));
    return (const Rgb(1, 1, 1), 1 - smooth(-soft, soft, inside));
  }

  /// A leaf's shadow is baked this long, and this wide from its rib.
  static const _long = 48.0, _wide = 6.5;

  static PixelField _leafShadow(double soft, double dark) => (n, x, y) {
    final u = clamp(x / _long);
    final edge = _wide * pow(sin(pi * (.03 + .94 * pow(u, .82))), .8);
    final off = y.abs() - edge + (x - u * _long).abs();
    // Leaf over leaf is a little darker, never black.
    return (const Rgb(1, 1, 1), .86 * dark * smooth(soft, -soft, off));
  };

  // ----------------------------------------------------------------- the air

  /// Long, uneven breaths of the breeze.
  double _breath(double k) =>
      (sin(t * .52 + k) +
          .55 * sin(t * .91 + k * 2.3) +
          .3 * sin(t * 1.7 + k * .7)) /
      1.85;

  double get _gust =>
      .45 + .55 * smooth(-.4, .9, sin(t * .33 - .6) + .4 * sin(t * .19 + 1));

  static const _steps = 22;

  void _shadow(int i, _Twig twig, double gust) {
    final sway = _breath(i * 1.7) * .034 * gust, from = twig.angle + sway;
    final at = <Offset>[p(twig.x, twig.y)], angles = <double>[from];
    for (int k = 1; k <= _steps; k++) {
      final a = from + (twig.bend + sway * 2.2) * k / _steps;
      at.add(at.last + p(cos(a), sin(a)) * (twig.length / _steps));
      angles.add(a);
    }
    _stem(twig, at, angles);
    for (final leaf in twig.leaves) {
      final f = clamp(leaf.at) * _steps, k = min(_steps - 1, f.floor());
      final o = Offset.lerp(at[k], at[k + 1], f - k)!;
      final angle =
          angles[k] +
          leaf.angle +
          _breath(leaf.own) * .10 * gust +
          sin(t * 2.6 + leaf.own * 5) * .030 * gust;
      // Leaves turn a little, so their shadows thin and fill.
      final turn = .80 + .20 * sin(t * .8 + leaf.own * 3) * gust;
      place(
        o.dx,
        o.dy,
        leaf.length / _long,
        angle,
        () => layer('leaf$i'),
        leaf.wide * turn / _wide,
      );
    }
  }

  /// A thin stem with soft edges: shapes within each other, whose shadows add
  /// up to one that fades from its middle to its sides.
  void _stem(_Twig twig, List<Offset> at, List<double> angles) {
    const n = 6;
    final soft = twig.soft * .8;
    double before = 0;
    for (int j = 0; j < n; j++) {
      final out = soft * (1 - (2 * j + 1) / n);
      final whole = twig.dark * .8 * smooth(soft, -soft, out - soft / n);
      final shape = Path();
      final back = <Offset>[];
      for (int k = 0; k <= _steps; k++) {
        final wide = mix(2.6, 1.1, k / _steps) + out;
        if (wide <= 0) break;
        final side = p(-sin(angles[k]), cos(angles[k])) * wide;
        final o = at[k] + side;
        k == 0 ? shape.moveTo(o.dx, o.dy) : shape.lineTo(o.dx, o.dy);
        back.add(at[k] - side);
      }
      if (back.length < 2) break;
      for (final o in back.reversed) {
        shape.lineTo(o.dx, o.dy);
      }
      path(shape..close(), 0xffffff, 0, 1 - (1 - whole) / (1 - before));
      before = whole;
    }
  }

  @override
  void paintWorld() {
    layer('wall');
    // All shadows together, and then their colour: cool, and warmer near the
    // ground.
    c.saveLayer(_all, Paint());
    group(() {
      c.translate(glide(.16, 28), 0);
      layer('window');
    });
    final gust = _gust;
    for (final (i, twig) in _twigs.indexed) {
      _shadow(i, twig, gust);
    }
    const cool = 0x8e9ab4, warm = 0xa19aa3;
    c.drawRect(
      _all,
      Paint()
        ..blendMode = BlendMode.srcIn
        ..shader = grad(
          0,
          0,
          0,
          leafHeight,
          [for (final f in _climb) blend(cool, warm, f)],
          const [0, .45, .55, .65, .725, .80, .90, 1],
          List.filled(8, .70),
        ),
    );
    c.restore();
  }

  static const _climb = [0.0, .0, .087, .297, .5, .705, .917, 1.0];
}

typedef _Leaf = ({
  double at,
  double length,
  double wide,
  double angle,
  double own,
});

class _Twig {
  const _Twig(
    this.x,
    this.y,
    this.angle,
    this.length,
    this.bend,
    this.soft,
    this.dark,
    this.leaves,
  );
  final double x, y, angle, length, bend, soft, dark;
  final List<_Leaf> leaves;
}
