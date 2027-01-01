import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import 'noise.dart';
import 'sketch.dart';

/// Where in a picture something may be, 0 to 1. Clouds are computed on
/// another isolate, so it must be a static function.
typedef Gate = double Function(double x, double y);

/// A star that is large enough to be taken for a dot of a letter; [k] is its
/// colour's place on the sheet.
typedef _Star = ({double x, double y, double z, double a, int k});

/// Skies, and what is in them: washes of colour, clouds, stars, the moon,
/// the sun and its beams, and a few distant birds.
extension SkyBrush on Sketch {
  /// A sky painted in one wash: [stops] are its colours by height, uneven as
  /// a hand would leave them, with faint [stroke]s on top.
  Future<void> washSky(
    String id,
    Rect area,
    List<(double, int)> stops, {
    required int seed,
    int stroke = 0xfff5d8,
    double strokeAlpha = .055,
  }) async {
    final wash = '$id wash';
    await bakePixels(
      this,
      wash,
      area,
      .5,
      seed,
      _wash(area.top, area.height, stops),
    );
    await bake(id, area, () {
      layer(wash);
      final r = Random(seed);
      for (int i = 0; i < 420; i++) {
        final x = area.left - 40 + r.nextDouble() * (area.width + 40);
        final y = area.top + r.nextDouble() * area.height;
        line(
          x,
          y,
          x + 8 + r.nextDouble() * 60,
          y - .8,
          stroke,
          .3 + r.nextDouble() * 1.1,
          strokeAlpha * .55 * (.3 + r.nextDouble()),
        );
      }
    });
    dropLayer(wash);
  }

  static PixelField _wash(double top, double high, List<(double, int)> stops) {
    final ramp = Ramp(stops);
    return (n, x, y) {
      final w = (n.fbm(x * .0042 + 5, y * .012, 4) - .5) * .1;
      final grain = 1 + (n.fbm(x * .03, y * .06, 3) - .5) * .035;
      return (ramp.read((y - top) / high + w) * grain, 1);
    };
  }

  /// Clouds in a few flat tones like gouache, lit from [sun]. More [cover]
  /// leaves less cloud; [where] says in which part of the sky they may be.
  Future<void> cloudBank(
    String id,
    Rect area, {
    required int seed,
    required int light,
    required int mid,
    required int shade,
    double cover = .53,
    double size = .0085,
    double stretch = 2.4,
    double soft = .05,
    (double, double) sun = (.5, -1),
    double alpha = 1,
    required Gate where,
  }) => bakePixels(
    this,
    id,
    area,
    1,
    seed,
    _clouds(
      Ramp([(0, shade), (.5, mid), (1, light)]),
      cover,
      size,
      stretch,
      soft,
      sun,
      alpha,
      where,
    ),
  );

  static PixelField _clouds(
    Ramp ramp,
    double cover,
    double size,
    double stretch,
    double soft,
    (double, double) sun,
    double alpha,
    Gate where,
  ) => (n, x, y) {
    const none = (Rgb(0, 0, 0), .0);
    final gate = where(x, y);
    if (gate <= 0) return none;
    double thick(double x, double y) =>
        n.fbm(x * size / stretch + 11, y * size, 5, .52);
    final v = thick(x, y), need = cover + (1 - gate) * .10;
    final m = smooth(need - soft, need + soft, v) * smooth(0, .85, gate);
    if (m <= 0) return none;
    // The side turned to the sun is lighter, in four steps.
    final lit = clamp(
      .5 +
          (v - thick(x + sun.$1 * 20, y + sun.$2 * 12)) * 5.2 -
          (v - need) * .5,
    );
    final q = lit * 4, step = q.floorToDouble();
    return (ramp.read((step + smooth(.16, .84, q - step)) / 4), m * alpha);
  };

  /// A night of stars, fewer towards the bottom.
  Future<void> starSheet(
    String id,
    Rect area, {
    required int seed,
    required int count,
  }) => _starry(id, area, const [0xffe2b8, 0xcfe0ff, 0xfffbf0], (large) {
    final r = Random(seed);
    for (int i = 0; i < count; i++) {
      final x = area.left + r.nextDouble() * area.width;
      final y = area.top + r.nextDouble() * area.height;
      final f = (y - area.top) / area.height;
      final big = i % 23 == 0;
      final z = big ? .95 + r.nextDouble() * .75 : .3 + r.nextDouble() * .55;
      final a = (.3 + r.nextDouble() * .65) * (1 - f * f);
      final k = i % 5 == 0
          ? 0
          : i % 3 == 0
          ? 1
          : 2;
      if (big) {
        large.add((x: x, y: y, z: z, a: a, k: k));
      } else {
        dot(x, y, z, const [0xffe2b8, 0xcfe0ff, 0xfffbf0][k], a);
      }
    }
  });

  /// A sky of stars with the river of the galaxy in it: bright clouds, dark
  /// lanes, a warm heart. It runs through [centre] at the angle [lean], and
  /// [fade] takes it away towards the horizon.
  Future<void> galaxy(
    String id,
    Rect area, {
    required int seed,
    required Offset centre,
    required double lean,
    required double glow,
    double fade = 0,
    int small = 6200,
    int large = 95,
  }) async {
    final river = '$id river';
    final frame = _Along(centre.dx, centre.dy, lean);
    await bakePixels(
      this,
      river,
      area,
      1,
      seed,
      _river(frame, seed, glow, fade, area.top, area.height),
    );
    await _starry(id, area, const [0xffffff, 0xcfe0ff, 0xffe0ba], (all) {
      layer(river);
      final r = Random(41);
      for (int i = 0; i < small; i++) {
        final x = area.left + r.nextDouble() * area.width;
        final y = area.top + r.nextDouble() * area.height;
        final (_, off) = frame.at(x, y);
        final inside = exp(-pow(off / 80, 2).toDouble());
        if (r.nextDouble() > .16 + .84 * inside) continue;
        dot(
          x,
          y,
          .20 + pow(r.nextDouble(), 3) * .62,
          i % 4 == 0
              ? 0xffe3c4
              : i % 3 == 0
              ? 0xbfd2ff
              : 0xffffff,
          .22 + r.nextDouble() * .62,
        );
      }
      for (int i = 0; i < large; i++) {
        final x = area.left + r.nextDouble() * area.width;
        final y = area.top + r.nextDouble() * area.height;
        final z = .8 + pow(r.nextDouble(), 2) * 1.3;
        all.add((x: x, y: y, z: z, a: .95, k: i % 3));
      }
    });
    dropLayer(river);
  }

  /// A sheet of small stars, and beside it one large star of each colour.
  Future<void> _starry(
    String id,
    Rect area,
    List<int> colours,
    void Function(List<_Star> large) f,
  ) async {
    final large = memo(('large', id), () => <_Star>[])..clear();
    await bake(id, area, () => f(large));
    await bake('$id large', box(0, 0, 10.0 * colours.length, 10), () {
      for (final (i, k) in colours.indexed) {
        final x = 10.0 * i + 5;
        dot(x, 5, 4.4, radial(x, 5, 4.4, [k, k], [.34, 0]));
        dot(x, 5, 1, k);
      }
    }, 3.4);
  }

  /// The stars of a [starSheet] or a [galaxy].
  void stars(String id, [double a = 1]) {
    layer(id, a);
    final sheet = layers['$id large']!, k = sheet.height.toDouble();
    final clear = _clear;
    for (final star in memo(('large', id), () => const <_Star>[])) {
      final v = a * star.a * clear(star.x, star.y);
      if (v < .01) continue;
      c.drawImageRect(
        sheet,
        box(k * star.k, 0, k, k),
        Rect.fromCircle(center: p(star.x, star.y), radius: star.z * 5),
        brush(0xffffff, 0, v)..filterQuality = FilterQuality.low,
      );
    }
  }

  /// How brightly a star may shine at a point of the present drawing: not at
  /// all beside a word. It is dim before the words come, and shines again
  /// slowly when they have gone.
  double Function(double x, double y) get _clear {
    final near = [
      for (final words in standing)
        if (e(words.from - 1, words.from) *
                (1 - e(words.to + .1, words.to + 1.5))
            case final a when a > 0)
          for (final place in words.places) (place, a),
    ];
    if (near.isEmpty) return (_, _) => 1;
    final leaf = onLeaf;
    return (x, y) {
      final at = leaf(x, y);
      double v = 1;
      for (final (r, a) in near) {
        final dx = max(0.0, max(r.left - at.dx, at.dx - r.right));
        final dy = max(0.0, max(r.top - at.dy, at.dy - r.bottom));
        if (dx > 30 || dy > 30) continue;
        v = min(v, 1 - a * (1 - smooth(8, 30, sqrt(dx * dx + dy * dy))));
      }
      return v;
    };
  }

  static PixelField _river(
    _Along frame,
    int seed,
    double glow,
    double fade,
    double top,
    double high,
  ) {
    final m = Noise(seed + 66), q = Noise(seed + 5);
    return (n, x, y) {
      final (along, off) = frame.at(x, y);
      final wide = 82 + 26 * sin(along * .005 + 1);
      final body = exp(-pow(off / wide, 2).toDouble());
      if (body < .01) return (const Rgb(0, 0, 0), 0);
      final cloud = n.fbm(along * .012 + 7, off * .017, 6, .56);
      final fine = m.fbm(along * .05, off * .06, 4);
      // Lanes of dust along the middle, with ragged edges.
      final lane = m.fbm(along * .010 + 30, off * .030 + 5, 6, .60);
      final dust =
          smooth(.47, .62, lane) *
          exp(-pow((off + 8) / (wide * .52), 2).toDouble());
      final core = exp(
        -pow((along - 60) / 210, 2) - pow(off / 46, 2),
      ).toDouble();
      final v =
          (body *
                  (.16 + .98 * smooth(.30, .74, cloud)) *
                  (.78 + .5 * (fine - .5)) +
              core * .34) *
          (1 - .80 * dust);
      final k = Rgb.hex(0x7f9cdd)
          .mix(Rgb.hex(0xc9c3ea), clamp(body * .9))
          .mix(Rgb.hex(0xffd7b0), clamp(core * 1.05))
          .mix(
            Rgb.hex(0xd98fb0),
            .30 * smooth(.62, .74, q.fbm(along * .02, off * .02, 3)) * body,
          );
      final low = smooth(top + high * .55, top + high, y);
      return (k, clamp(v * glow) * (1 - fade * low));
    };
  }

  /// [lit] as far down as the light has come: its slanting, soft edge is at
  /// [y] now.
  void litDownTo(
    double y,
    double soft,
    void Function() lit, {
    double lean = 0,
  }) {
    if (y < -soft) return;
    final all = box(-20, -20, leafWidth + 40, leafHeight + 40);
    c.saveLayer(all, Paint());
    lit();
    c.drawRect(
      all,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = grad(
          270 - lean * soft,
          y - soft,
          270 + lean * soft,
          y + soft,
          [0xffffff, 0xffffff],
          null,
          [1, 0],
        ),
    );
    c.restore();
  }

  /// A few stars that breathe.
  void twinkle(Rect area, int seed, int count, [double a = 1]) {
    final r = Random(seed), clear = _clear;
    for (int i = 0; i < count; i++) {
      final x = area.left + r.nextDouble() * area.width;
      final y = area.top + r.nextDouble() * area.height;
      final v = .5 + .5 * sin(t * (.7 + r.nextDouble() * .9) + i * 2.1);
      final z = .8 + r.nextDouble() * .8, on = a * clear(x, y);
      if (on < .01) continue;
      dot(
        x,
        y,
        z * 4.5,
        radial(x, y, z * 4.5, const [0xfff3d6, 0xfff3d6], [.30 * v * on, 0]),
      );
      dot(x, y, z * (.75 + .25 * v), 0xfffaf0, (.45 + .5 * v) * on);
    }
  }

  /// A full moon with its seas, of radius [r] round 0.
  Future<void> moonDisc(String id, double r, {required int seed}) => bakePixels(
    this,
    id,
    Rect.fromCircle(center: Offset.zero, radius: r + 2),
    2.4,
    seed,
    _moon(r, seed),
  );

  static PixelField _moon(double r, int seed) {
    final m = Noise(seed + 3);
    final light = Rgb.hex(0xfffbe8), warm = Rgb.hex(0xf3e2bd);
    final sea = Rgb.hex(0xbfae98);
    return (n, x, y) {
      final d = sqrt(x * x + y * y), f = d / r;
      final on = 1 - smooth(r - .7, r + .5, d);
      if (on <= 0) return (const Rgb(0, 0, 0), 0);
      final u = x / r, v = y / r;
      final seas =
          smooth(.50, .66, n.fbm(u * 1.7 + 4.2, v * 1.7 + 1.4, 5, .55)) *
          (1 - smooth(.55, 1.0, f) * .7);
      final fine = m.fbm(u * 9, v * 9, 4) - .5;
      final near = m.nearest(u * 6 + 20, v * 6 + 20);
      final pit = smooth(.20, .13, near) - 1.4 * smooth(.13, .05, near);
      final k = light
          .mix(warm, .35 * f * f + .22 * fine)
          .mix(sea, .62 * seas + .1 * fine.abs());
      return (k * (1 + .035 * pit - .14 * pow(f, 6)), on);
    };
  }

  /// The [disc] of radius [r] in its [phase], 0 new to 1 full: lit on the
  /// right while it grows, on the [left] while it wanes.
  void phasedMoon(
    String disc,
    double x,
    double y,
    double r,
    double phase, {
    bool left = false,
  }) => place(x, y, 1, 0, () {
    if (phase >= .995) return layer(disc);
    dot(0, 0, r, 0x9fb4d8, .10);
    final k = (1 - 2 * phase) * r * 1.333, way = left ? -1.0 : 1.0;
    c.scale(way, 1);
    mask(
      Path()
        ..moveTo(0, -r)
        ..arcToPoint(p(0, r), radius: Radius.circular(r))
        ..cubicTo(k, r, k, -r, 0, -r)
        ..close(),
      () {
        c.scale(way, 1);
        layer(disc);
      },
    );
  });

  /// Slow, broad beams from a low sun.
  void beams(
    double x,
    double y,
    double reach,
    int colour,
    double a, {
    int count = 9,
    int seed = 6,
  }) {
    final r = Random(seed);
    for (int i = 0; i < count; i++) {
      final at =
          mix(-1.35, 1.35, (i + .5) / count) +
          (r.nextDouble() - .5) * .12 +
          .018 * sin(t * .23 + i * 1.7);
      final w = .035 + r.nextDouble() * .07;
      final v = a * (.45 + .55 * sin(t * .31 + i * 2.3).abs());
      path(
        Path()
          ..moveTo(x, y)
          ..lineTo(x + sin(at - w) * reach, y - cos(at - w) * reach)
          ..lineTo(x + sin(at + w) * reach, y - cos(at + w) * reach)
          ..close(),
        radial(x, y, reach, [colour, colour, colour], [v, v * .45, 0]),
      );
    }
  }

  /// A sun with a wide, soft air around it.
  void sunOrb(
    double x,
    double y,
    double r, {
    required int core,
    required int halo,
    double glow = 1,
  }) {
    dot(
      x,
      y,
      r * 9,
      radial(x, y, r * 9, [halo, halo, halo], [.5 * glow, .15 * glow, 0]),
    );
    dot(x, y, r * 2.6, radial(x, y, r * 2.6, [core, halo], [.8 * glow, 0]));
    dot(x, y, r, core);
  }

  /// A few birds, tiny and far away. With [away] from 0 to 1 they fly off
  /// into the distance until they are too small to see.
  void farBirds(
    double x,
    double y, {
    required int k,
    int count = 3,
    double z = 1,
    double a = .8,
    double away = 0,
  }) {
    if (away >= 1) return;
    z /= 1 + 7 * away;
    a *= smooth(0, .45, 1 - away);
    y -= 26 * away;
    for (int j = 0; j < count; j++) {
      final bx = x + j * 19 * z + 3 * sin(j * 2.2);
      final by = y + j * 7.0 * z * (j.isEven ? 1 : .55) + 5 * sin(t * .5 + j);
      final flap = (-3.4 - 2.8 * sin(t * 3.4 + j * 1.7)) * z;
      path(
        Path()
          ..moveTo(bx - 7 * z, by + flap)
          ..quadraticBezierTo(bx - 2.6 * z, by + flap - .6, bx, by)
          ..quadraticBezierTo(
            bx + 3 * z,
            by + flap,
            bx + 6.4 * z,
            by + flap - .6,
          )
          ..quadraticBezierTo(bx + 3 * z, by + flap + .8, bx, by + 1.3 * z)
          ..quadraticBezierTo(
            bx - 2.6 * z,
            by + flap + .8,
            bx - 7 * z,
            by + flap,
          ),
        k,
        0,
        a,
      );
    }
  }
}

/// Measures along the galaxy and away from its spine, which bends a little.
class _Along {
  _Along(this.x, this.y, double lean) : _cos = cos(lean), _sin = sin(lean);
  final double x, y, _cos, _sin;

  (double, double) at(double px, double py) {
    final along = (px - x) * _cos + (py - y) * _sin;
    final off = (px - x) * _sin - (py - y) * _cos;
    return (along, off + 26 * sin(along * .006));
  }
}
