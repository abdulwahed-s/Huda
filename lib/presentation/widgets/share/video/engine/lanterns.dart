import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import 'sketch.dart';

/// Lanterns close enough to touch, and the cords such things hang on.
extension LanternBrush on Sketch {
  /// A brass lantern with five panes of coloured [glass], hung from (0, 0)
  /// and about 118 tall. Bake it; [lanternLight] brings the flame.
  void fanoos({required List<int> glass, int rim = 0x3b1a24}) {
    final metal = grad(
      -30,
      0,
      30,
      0,
      const [0x5d3417, 0xd89a3b, 0xffe9a4, 0xc07f2c, 0xf3c464, 0x6a3b18],
      const [0, .2, .42, .62, .82, 1],
    );
    // Ring, neck and a small ribbed dome.
    oval(0, 6, 5.5, 6, metal, 1.9);
    outline('M -4 12 L 4 12 L 6 19 L -6 19 Z', metal, rim, .8);
    outline(
      'M -9 19 Q -9 15 0 15 Q 9 15 9 19 Q 22 23 24 38 L -24 38 Q -22 23 -9 19 Z',
      metal,
      rim,
      1,
    );
    for (int i = -3; i <= 3; i++) {
      path(
        Path()
          ..moveTo(i * 2.2, 17)
          ..quadraticBezierTo(i * 6.2, 24, i * 6.9, 38),
        0x7a4a1c,
        .7,
        .7,
      );
    }
    outline('M -30 38 L 30 38 L 27 44 L -27 44 Z', metal, rim, 1);
    for (int i = -4; i <= 4; i++) {
      dot(i * 6.2, 41, 1.25, 0x4a2415);
    }
    // The outer panes are turned away.
    const edge = [-25.0, -18.5, -7.6, 7.6, 18.5, 25.0];
    for (int i = 0; i < 5; i++) {
      final l = edge[i], r = edge[i + 1], m = (l + r) / 2, w = (r - l) / 2;
      final pane = Path()
        ..moveTo(l, 45)
        ..lineTo(r, 45)
        ..lineTo(r * .9, 93)
        ..lineTo(l * .9, 93)
        ..close();
      path(
        pane,
        grad(0, 45, 0, 93, [
          blend(glass[i], 0x2a0d14, .55),
          blend(glass[i], 0xffd98a, .22),
          blend(glass[i], 0x2a0d14, .35),
        ]),
      );
      mask(pane, () {
        // Pierced brass over the glass: a pointed arch and a star above it.
        path(
          Path()
            ..moveTo(m - w * .72, 93)
            ..lineTo(m - w * .72, 68)
            ..quadraticBezierTo(m - w * .72, 60, m, 55)
            ..quadraticBezierTo(m + w * .72, 60, m + w * .72, 68)
            ..lineTo(m + w * .72, 93),
          0xffdf9a,
          1.1,
          .9,
        );
        place(
          m,
          50,
          w / 7.6,
          0,
          () => path(star(3.4, 8, .5), 0xffe6a8, 0, .9),
          1,
        );
        for (int k = 0; k < 3; k++) {
          line(l, 72.0 + k * 7, r, 72.0 + k * 7, 0xe7b45c, .55, .7);
        }
        line(m, 60, m, 93, 0xe7b45c, .55, .7);
      });
      path(pane, metal, 1.7);
    }
    outline(
      'M -26 93 L 26 93 L 30 100 L 22 106 L -22 106 L -30 100 Z',
      metal,
      rim,
      1,
    );
    for (int i = -3; i <= 3; i++) {
      place(
        i * 7.2,
        99.5,
        1,
        0,
        () => path('M 0 -2.6 L 2.4 0 L 0 2.6 L -2.4 0 Z', 0x7d2230),
      );
    }
    outline(
      'M -12 106 L 12 106 Q 8 113 0 117 Q -8 113 -12 106 Z',
      metal,
      rim,
      .8,
    );
    dot(0, 119, 2.2, 0xf6cf7b);
  }

  /// The light inside a [fanoos], from 0 to 1. [phase] gives each lantern its
  /// own flicker.
  void lanternLight(double on, double phase) {
    if (on <= 0) return;
    final v =
        on *
        (.92 + .05 * sin(t * 3.1 + phase) + .03 * sin(t * 7.3 + phase * 2));
    dot(
      0,
      70,
      88,
      radial(
        0,
        70,
        88,
        const [0xffc05a, 0xff9a3a, 0xff8a2c],
        [.55 * v, .17 * v, 0],
      ),
    );
    oval(
      0,
      72,
      21,
      23,
      radial(
        0,
        74,
        23,
        const [0xfffbe0, 0xffdf86, 0xffa63c],
        [.95 * v, .55 * v, 0],
      ),
    );
    place(
      0,
      84,
      on,
      .05 * sin(t * 2.6 + phase),
      () => path(
        'M 0 0 C -5 -4 -1 -11 0 -17 C 2 -11 5 -4 0 0',
        grad(0, -17, 0, 0, const [0xfff7c8, 0xffffff, 0xffe28a]),
      ),
      on * (1 + .07 * sin(t * 5.1 + phase)),
    );
  }

  /// A cord from one point to another that hangs [sag] low. [at] draws each
  /// of the [n] things on it, given its place and the cord's direction there.
  void swag(
    double x0,
    double y0,
    double x1,
    double y1,
    double sag,
    int n,
    void Function(int i, double x, double y, double angle) at, {
    int cord = 0,
    double thick = 1.4,
  }) {
    if (thick > 0) {
      path(
        Path()
          ..moveTo(x0, y0)
          ..quadraticBezierTo((x0 + x1) / 2, (y0 + y1) / 2 + sag * 2, x1, y1),
        cord,
        thick,
      );
    }
    Offset on(double f) =>
        p(mix(x0, x1, f), mix(y0, y1, f) + sag * 4 * f * (1 - f));
    for (int i = 0; i < n; i++) {
      final f = (i + .5) / n, q = on(f);
      final way = on(min(1, f + .01)) - on(max(0, f - .01));
      at(i, q.dx, q.dy, way.direction);
    }
  }
}
