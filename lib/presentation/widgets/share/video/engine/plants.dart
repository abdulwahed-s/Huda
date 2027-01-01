import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import 'sketch.dart';

/// Plants close enough to touch, and trees a little further away.
extension PlantBrush on Sketch {
  /// Five notched petals, [r] wide; [turn] below 1 shows them half from the
  /// side. [k] runs from the heart to the rim.
  void blossom(
    double x,
    double y,
    double r,
    double angle, {
    double turn = 1,
    List<int> k = const [0xe78aa5, 0xffdfe4, 0xffffff],
    int heart = 0xb8375e,
  }) {
    const petal =
        'M 0 0 C -5 -4 -13 -10 -9 -17 C -7 -21 -2 -20 0 -17.5 C 2 -20 7 -21 9 -17 C 13 -10 5 -4 0 0 Z';
    place(x, y, r / 20, angle, () {
      c.scale(1, turn);
      for (int i = 0; i < 5; i++) {
        place(0, 0, .9 + .1 * sin(i * 4.1), tau * i / 5, () {
          path(petal, radial(0, 0, 21, k, const [1, 1, 1]));
          path(
            'M 0 -3 Q -2 -9 -4 -14 M 0 -3 L 0 -14 M 0 -3 Q 2 -9 4 -14',
            k[0],
            .5,
            .5,
          );
          path(petal, blend(k[0], k[2], .4), .5, .8);
        });
      }
      dot(0, 0, 3.6, heart, .85);
      for (int i = 0; i < 11; i++) {
        final f = i * 2.4, l = 4.5 + (i % 3) * 1.7;
        line(0, 0, sin(f) * l, -cos(f) * l, 0xffe9ee, .5, .85);
        dot(sin(f) * l, -cos(f) * l, .95, 0xf4c25e);
      }
      dot(0, 0, 1.5, 0xd7e08a);
    });
  }

  /// Wood that thins from [from] to [to] along [shape], with light on one
  /// side. Returns places along it, with their direction, for whatever grows
  /// there.
  List<(Offset, double)> bough(
    String shape,
    double from,
    double to, {
    required int dark,
    required int mid,
    required int hi,
  }) {
    final places = <(Offset, double)>[];
    for (final m in d(shape).computeMetrics()) {
      final n = max(8, (m.length / 3).round());
      Offset at(double f) => m.getTangentForOffset(m.length * f)!.position;
      for (int pass = 0; pass < 3; pass++) {
        for (int i = 0; i < n; i++) {
          final f = i / n, a = at(f), b = at((i + 1) / n);
          final w =
              mix(from, to, pow(f, .8).toDouble()) * (1 + .10 * sin(i * .9));
          final up = p(-w * .24, -w * .20);
          switch (pass) {
            case 0:
              c.drawLine(a, b, brush(dark, w + 1.6));
            case 1:
              c.drawLine(a, b, brush(mid, w));
            default:
              c.drawLine(a + up, b + up, brush(hi, max(.5, w * .22), .8));
          }
        }
      }
      for (double l = 6; l < m.length; l += 12) {
        final q = m.getTangentForOffset(l)!;
        places.add((q.position, q.vector.direction));
      }
    }
    return places;
  }

  /// A long leaf with a rib, [l] long, light on one edge.
  void blade(
    double x,
    double y,
    double l,
    double angle, {
    int dark = 0x2c5a3f,
    int hi = 0x8fbf6a,
    double wide = 1,
  }) => place(x, y, l / 40, angle, () {
    c.scale(wide, 1);
    path(
      'M 0 0 C -10 -10 -9 -27 1 -40 C 11 -28 11 -10 0 0 Z',
      grad(-9, 0, 10, 0, [hi, blend(hi, dark, .55), dark]),
    );
    path(
      'M 0 0 Q -1 -20 1 -38 M 0 -9 L -6 -16 M 0 -9 L 7 -15 M 0 -18 L -6 -25 M 0 -18 L 7 -24 M 0 -27 L -4 -32 M 0 -27 L 5 -31',
      blend(hi, 0xffffdc, .55),
      .8,
      .6,
    );
  });

  /// A cypress, [h] tall, standing on ([x], [y]), its light on [side].
  void cypress(
    double x,
    double y,
    double h, {
    required int dark,
    required int mid,
    required int hi,
    required int seed,
    double side = 1,
  }) => place(x, y, h / 100, 0, () {
    path('M -1.8 0 L 1.8 0 L 1.4 -14 L -1.4 -14 Z', 0x4b2e2a);
    const shape =
        'M 0 -100 C 4 -84 11 -58 11 -34 C 11 -16 6 -8 0 -7 C -6 -8 -11 -16 -11 -34 C -11 -58 -4 -84 0 -100 Z';
    path(shape, grad(11 * side, 0, -11 * side, 0, [dark, mid]));
    mask(d(shape), () {
      final r = Random(seed);
      for (int i = 0; i < 150; i++) {
        final y = -8 - r.nextDouble() * 90, x = (r.nextDouble() - .5) * 22;
        final lit = (x * side > 0) == r.nextInt(5) > 0;
        path(
          Path()
            ..moveTo(x, y)
            ..quadraticBezierTo(x + 1.6 * side, y - 4, x + .4, y - 9),
          lit ? hi : dark,
          .5 + r.nextDouble(),
          .25 + r.nextDouble() * .5,
        );
      }
    });
  });

  /// A round garden tree in clumps of leaves, [h] tall, its light on [side];
  /// with a colour for [fruit] it bears some.
  void roundTree(
    double x,
    double y,
    double h, {
    required int dark,
    required int mid,
    required int hi,
    required int seed,
    double wide = 1,
    int? fruit,
    double side = 1,
  }) => place(x, y, h / 100, 0, () {
    final r = Random(seed);
    path('M -4 0 Q -1 -24 -5 -50 L 3 -50 Q 1 -24 5 0 Z', 0x4f3129);
    path('M -2.6 0 Q 0 -24 -3.6 -48', 0xb98556, 1);
    for (int i = -2; i <= 2; i++) {
      line(0, -30, i * 11.0 * wide, -58, 0x4f3129, 1.8);
    }
    for (final (pass, ink) in [dark, mid, hi].indexed) {
      for (int i = 0; i < 26; i++) {
        final a = i * 2.4 + pass, l = sqrt((i + .5) / 26);
        final cx = cos(a) * l * 34 * wide + side * pass * 3.2;
        final cy = -66 + sin(a) * l * 27 - pass * 4.6;
        final z = (12 - pass * 2.6) * (.8 + r.nextDouble() * .5);
        // The lightest leaves only where the light falls.
        if (pass == 2 && (cx * side < -8 || cy > -58)) continue;
        for (int j = 0; j < 7; j++) {
          final b = r.nextDouble() * tau, q = r.nextDouble() * z;
          oval(
            cx + cos(b) * q,
            cy + sin(b) * q * .8,
            4.6 - pass * 1.1,
            3.0 - pass * .7,
            blend(ink, pass == 0 ? 0x0e2620 : hi, r.nextDouble() * .3),
            0,
            .92,
          );
        }
      }
    }
    if (fruit == null) return;
    for (int i = 0; i < 15; i++) {
      final a = i * 2.4 + 1, l = sqrt((i + .5) / 15);
      final fx = cos(a) * l * 31 * wide, fy = -66 + sin(a) * l * 24;
      dot(
        fx,
        fy,
        3.1,
        radial(fx - 1, fy - 1.2, 4.4, [blend(fruit, 0xffffff, .5), fruit]),
      );
    }
  });
}
