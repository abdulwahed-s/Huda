import 'dart:math';
import 'dart:ui';

import 'sketch.dart';

class Strokes {
  final _paths = <(int, int, int), Path>{};

  static const _width = .3, _strength = .08;

  void line(
    double x0,
    double y0,
    double x1,
    double y1,
    int colour, [
    double w = 1,
    double a = 1,
  ]) {
    final strong = (a.clamp(0.0, 1.0) / _strength).round();
    if (strong == 0) return;
    (_paths[(colour, max(1, (w / _width).round()), strong)] ??= Path())
      ..moveTo(x0, y0)
      ..lineTo(x1, y1);
  }

  void paint(Sketch k) {
    for (final MapEntry(key: (colour, w, a), value: path) in _paths.entries) {
      k.path(path, colour, w * _width, a * _strength);
    }
  }
}

extension Dots on Path {
  void dot(double x, double y, double r) =>
      addOval(Rect.fromCircle(center: Offset(x, y), radius: r));
}
