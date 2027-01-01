import 'dart:math' hide e;
import 'dart:typed_data';
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/sketch.dart';

/// Small helpers that several paintings share.
extension SceneKit on Sketch {
  /// Land whose crest follows [y], painted with short strokes along it.
  void meadow(
    double Function(double x) y,
    List<int> k,
    int seed, {
    double deep = 130,
    int hi = 0xfff3c4,
    int lo = 0x55704a,
    int strokes = 900,
    double z = 1,
    double rim = .5,
    double foot = 1100,
    double left = -10,
    double right = 550,
  }) {
    final f = Path()..moveTo(left, foot);
    double top = double.infinity;
    for (double x = left; x <= right; x += 3) {
      f.lineTo(x, y(x));
      top = min(top, y(x));
    }
    f
      ..lineTo(right, foot)
      ..close();
    path(f, grad(0, top, 0, top + deep, k));
    final r = Random(seed);
    mask(f, () {
      for (int i = 0; i < strokes; i++) {
        final x = left + r.nextDouble() * (right - left);
        final yy = y(x) + pow(r.nextDouble(), 1.7) * deep * 1.4;
        final near = (yy - top) / deep;
        final lean = (y(x + 4) - y(x)) / 4;
        final l = (3 + r.nextDouble() * 9) * z * (.6 + near);
        line(
          x,
          yy,
          x + l,
          yy + lean * l - .5,
          i % 3 == 0 ? hi : lo,
          (.5 + r.nextDouble()) * z * (.6 + near * .6),
          .10 + r.nextDouble() * .20,
        );
      }
    });
    if (rim > 0) path(f, hi, 1, rim);
  }

  /// Layer [id] leaning in the wind round the line [foot].
  void swayed(String id, double foot, double by, [double a = 1]) => group(() {
    c.translate(0, foot);
    c.skew(by, 0);
    c.translate(0, -foot);
    layer(id, a);
  });

  /// The soft shadow under a thing. Bake it.
  void shade(
    double x,
    double y,
    double w,
    double h,
    double a,
    double blur, [
    int k = 0x1a1420,
  ]) => c.drawOval(
    Rect.fromCenter(center: p(x, y), width: w, height: h),
    brush(k, 0, a)..maskFilter = MaskFilter.blur(BlurStyle.normal, blur),
  );

  /// Draws [f], a flat picture [w] by [h], onto the four-cornered place
  /// [a], [b] (its far side), [d], [e] (its near side, right then left).
  void onQuad(
    double w,
    double h,
    Offset a,
    Offset b,
    Offset d,
    Offset e,
    void Function() f,
  ) => group(() {
    final x1 = b.dx - d.dx, x2 = e.dx - d.dx, x3 = a.dx - b.dx + d.dx - e.dx;
    final y1 = b.dy - d.dy, y2 = e.dy - d.dy, y3 = a.dy - b.dy + d.dy - e.dy;
    final n = x1 * y2 - x2 * y1,
        g = (x3 * y2 - x2 * y3) / n,
        k = (x1 * y3 - x3 * y1) / n;
    c.transform(
      Float64List.fromList([
        (b.dx - a.dx + g * b.dx) / w, (b.dy - a.dy + g * b.dy) / w, 0, g / w, //
        (e.dx - a.dx + k * e.dx) / h, (e.dy - a.dy + k * e.dy) / h, 0, k / h,
        0, 0, 1, 0, a.dx, a.dy, 0, 1,
      ]),
    );
    f();
  });

  /// A line through points, smooth.
  Path through(List<Offset> at) {
    final f = Path()..moveTo(at.first.dx, at.first.dy);
    for (int i = 1; i < at.length - 1; i++) {
      final m = (at[i] + at[i + 1]) / 2;
      f.quadraticBezierTo(at[i].dx, at[i].dy, m.dx, m.dy);
    }
    return f..lineTo(at.last.dx, at.last.dy);
  }
}
