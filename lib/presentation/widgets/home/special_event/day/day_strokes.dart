import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

class DayStrokes {
  var _at = Float32List(4096);
  var _ink = Int32List(2048);
  var _corners = Uint16List(8192);
  int _points = 0, _length = 0;
  double _half = .5;

  bool get waiting => _points > 0;

  set pixels(double unit) => _half = .5 / math.max(unit, .01);

  bool small(double size) => size < 24 * _half * 2;

  static const _cap = 5;
  static final _along = Float64List.fromList([for (var i = 0; i < _cap; i++) math.sin(math.pi * i / (_cap - 1))]);
  static final _aside = Float64List.fromList([for (var i = 0; i < _cap; i++) math.cos(math.pi * i / (_cap - 1))]);
  static final _round = {
    for (final n in const [12, 20, 32, 72])
      n: [for (var i = 0; i < n; i++) (math.cos(2 * math.pi * i / n), math.sin(2 * math.pi * i / n))],
  };

  static int _between(int a, double alphaA, int b, double alphaB, double f) {
    int mix(int by) => ((a >> by & 255) + ((b >> by & 255) - (a >> by & 255)) * f).round() << by;
    return _color(mix(16) | mix(8) | mix(0), alphaA + (alphaB - alphaA) * f);
  }

  static int _color(int ink, double alpha) =>
      ((alpha <= 0 ? 0 : alpha >= 1 ? 255 : (alpha * 255).round()) << 24 | ink).toSigned(32);

  void _room(int points, int corners) {
    if ((_points + points) * 2 > _at.length) {
      _at = Float32List(_at.length * 2)..setAll(0, _at);
      _ink = Int32List(_ink.length * 2)..setAll(0, _ink);
    }
    if (_length + corners > _corners.length) _corners = Uint16List(_corners.length * 2)..setAll(0, _corners);
  }

  bool get full => _points > 60000;

  void _point(double x, double y, int color) {
    _at[_points * 2] = x;
    _at[_points * 2 + 1] = y;
    _ink[_points++] = color;
  }

  void _corner(int a, int b, int c) {
    _corners[_length++] = a;
    _corners[_length++] = b;
    _corners[_length++] = c;
  }

  void _edged(int from, int n) {
    for (var i = 1; i < n - 1; i++) {
      _corner(from, from + i, from + i + 1);
    }
    _band(from, from + n, n);
  }

  static final _shapes = <int, Uint16List>{};
  static Uint16List _shape(int n) => _shapes[n] ??= () {
    final one = DayStrokes().._edged(0, n);
    return one._corners.sublist(0, one._length);
  }();

  void _lay(int from, Uint16List shape) {
    final corners = _corners, at = _length, n = shape.length;
    for (var i = 0; i < n; i++) {
      corners[at + i] = from + shape[i];
    }
    _length = at + n;
  }

  void _band(int inner, int outer, int n) {
    for (var i = 0; i < n; i++) {
      final j = i + 1 == n ? 0 : i + 1;
      _corner(inner + i, inner + j, outer + i);
      _corner(outer + i, inner + j, outer + j);
    }
  }

  void line(double x, double y, double toX, double toY, double width, int ink, double alpha) {
    var half = width / 2;
    if (half < _half) {
      alpha *= half / _half;
      half = _half;
    }
    if (alpha <= 0) return;
    var dx = toX - x, dy = toY - y;
    final long = math.sqrt(dx * dx + dy * dy);
    if (long < 1e-6) {
      dx = 1;
      dy = 0;
    } else {
      dx /= long;
      dy /= long;
    }
    _room(4 * _cap, 6 * _cap * 3 + 6 * _cap);
    final from = _points, at = _at, inks = _ink, along = _along, aside = _aside;
    for (var ring = 0, k = from; ring < 2; ring++, k += 2 * _cap) {
      final radius = ring == 0 ? half - _half : half + _half, color = _color(ink, ring == 0 ? alpha : 0);
      for (var i = 0; i < _cap; i++) {
        final a = along[i] * radius, b = aside[i] * radius, one = k + i, two = one + _cap;
        at[one * 2] = toX + dx * a + dy * b;
        at[one * 2 + 1] = toY + dy * a - dx * b;
        at[two * 2] = x - dx * a - dy * b;
        at[two * 2 + 1] = y - dy * a + dx * b;
        inks[one] = inks[two] = color;
      }
    }
    _points = from + 4 * _cap;
    _lay(from, _shape(2 * _cap));
  }

  void trail(Float64List points, double width, int ink, double alpha) {
    var half = width / 2;
    if (half < _half) {
      alpha *= half / _half;
      half = _half;
    }
    final n = points.length ~/ 2;
    if (alpha <= 0 || n < 2) return;
    _room(4 * (n + 4), 18 * (n + 3));
    final from = _points, on = _color(ink, alpha), off = _color(ink, 0);
    var dx = 1.0, dy = 0.0;
    void across(double x, double y, double along, double part) {
      final px = x + dx * along * half, py = y + dy * along * half;
      final inner = math.max(0.0, half * part - _half), outer = half * part + _half, at = _points;
      _point(px + dy * outer, py - dx * outer, off);
      _point(px + dy * inner, py - dx * inner, on);
      _point(px - dy * inner, py + dx * inner, on);
      _point(px - dy * outer, py + dx * outer, off);
      if (at == from) return;
      for (var j = at; j < at + 3; j++) {
        _corner(j - 4, j - 3, j);
        _corner(j, j - 3, j + 1);
      }
    }

    for (var i = 0; i < n; i++) {
      final a = i == 0 ? 0 : i - 1, b = i == n - 1 ? i : i + 1, x = points[i * 2], y = points[i * 2 + 1];
      final toX = points[b * 2] - points[a * 2], toY = points[b * 2 + 1] - points[a * 2 + 1], long = math.sqrt(toX * toX + toY * toY);
      if (long > 1e-6) {
        dx = toX / long;
        dy = toY / long;
      }
      if (i == 0) {
        across(x, y, -1, .25);
        across(x, y, -.7, .71);
      }
      across(x, y, 0, 1);
      if (i == n - 1) {
        across(x, y, .7, .71);
        across(x, y, 1, .25);
      }
    }
  }

  void dot(double x, double y, double radius, int ink, double alpha) {
    if (radius < _half) {
      alpha *= radius * radius / (_half * _half);
      radius = _half;
    }
    if (alpha <= 0) return;
    final n = radius < 10 * _half ? 12 : radius < 28 * _half ? 20 : 32, ring = _round[n]!;
    _room(2 * n, 9 * n);
    final from = _points;
    for (final (r, color) in [(radius - _half, _color(ink, alpha)), (radius + _half, _color(ink, 0))]) {
      for (final (dx, dy) in ring) {
        _point(x + dx * r, y + dy * r, color);
      }
    }
    _lay(from, _shape(n));
  }

  void rect(double x, double y, double w, double h, int ink, double alpha) {
    if (w <= 0 || h <= 0 || alpha <= 0) return;
    alpha *= math.min(1, w / _half / 2) * math.min(1, h / _half / 2);
    _room(8, 30);
    final from = _points, inX = math.min(_half, w / 2), inY = math.min(_half, h / 2);
    for (final (l, t, r, b, color) in [
      (x + inX, y + inY, x + w - inX, y + h - inY, _color(ink, alpha)),
      (x + inX - 2 * _half, y + inY - 2 * _half, x + w - inX + 2 * _half, y + h - inY + 2 * _half, _color(ink, 0)),
    ]) {
      _point(l, t, color);
      _point(r, t, color);
      _point(r, b, color);
      _point(l, b, color);
    }
    _edged(from, 4);
  }

  static int corners(double pixels) => pixels < 150 ? 32 : 72;

  void glow(double x, double y, double radius, List<int> inks, List<double> alphas) {
    final n = corners(radius / _half / 2);
    final ring = _round[n]!, last = inks.length - 1;
    final steps = <(double, int)>[
      for (var i = 0; i <= last; i++) ...[
        (i / last, _color(inks[i], alphas[i])),
        if (i < last && inks[i] != inks[i + 1])
          for (final f in const [.25, .5, .75])
            ((i + f) / last, _between(inks[i], alphas[i], inks[i + 1], alphas[i + 1], f)),
      ],
    ];
    _room(1 + n * (steps.length - 1), 3 * n + 6 * n * (steps.length - 2));
    final middle = _points;
    _point(x, y, steps.first.$2);
    for (final (at, color) in steps.skip(1)) {
      for (final (dx, dy) in ring) {
        _point(x + dx * at * radius, y + dy * at * radius, color);
      }
    }
    for (var i = 0; i < n; i++) {
      _corner(middle, middle + 1 + i, middle + 1 + (i + 1) % n);
    }
    for (var i = 0; i < steps.length - 2; i++) {
      _band(middle + 1 + i * n, middle + 1 + (i + 1) * n, n);
    }
  }

  void draw(Canvas canvas) {
    final all = Vertices.raw(
      VertexMode.triangles,
      Float32List.sublistView(_at, 0, _points * 2),
      colors: Int32List.sublistView(_ink, 0, _points),
      indices: Uint16List.sublistView(_corners, 0, _length),
    );
    _points = _length = 0;
    canvas.drawVertices(all, BlendMode.dst, Paint());
    all.dispose();
  }
}
