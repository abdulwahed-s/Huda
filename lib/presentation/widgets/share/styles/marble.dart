import 'dart:math';
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'craft.dart';
import 'fit.dart';
import 'palette.dart';

enum _Pull { tide, comb, shawl, nest, swell }

/// Marbled paper, made as it is made: colour is dropped on water, every
/// new drop pushes the others aside, and a comb or a needle is drawn
/// through them. The sums are exact, so the veins stay sharp at any size
/// and nothing has to be baked or stored.
///
/// mat: water, then the colours in the order they are thrown.
class Marble {
  Marble(this.c, this.s, this.m, this.fit);
  final Canvas c;
  final Size s;
  final Palette m;
  final Fit fit;
  double get w => s.width;
  double get h => s.height;

  static final _kept = <(String, Size), List<(int, Path)>>{};

  late final _Pull pull = switch (m.id) {
    'rose' => _Pull.tide,
    'peacock' => _Pull.nest,
    'turquoise' => _Pull.comb,
    'saffron' => _Pull.swell,
    'plum' => _Pull.shawl,
    'sage' => _Pull.tide,
    'indigo' => _Pull.comb,
    _ => _Pull.swell,
  };

  // Drops, last thrown last: x, y, r², colour, and the pulls through them.
  late final List<(double, double, double, int)> _drops = () {
    final r = Random(m.id.codeUnits.fold<int>(17, (a, b) => (a * 31 + b) & 0xffff)), out = <(double, double, double, int)>[];
    const pad = 70.0;
    final k = (w + 2 * pad) * (h + 2 * pad) / 1e5;
    void round(int color, double per, double lo, double hi) {
      for (var i = 0; i < per * k; i++) {
        final v = lo + (hi - lo) * pow(r.nextDouble(), 1.6);
        out.add((r.nextDouble() * (w + 2 * pad) - pad, r.nextDouble() * (h + 2 * pad) - pad, v * v, color));
      }
    }
    // A drop inside a drop inside a drop, for ringed stones.
    void ringed(double per, double lo, double hi, List<int> colors) {
      for (var i = 0; i < per * k; i++) {
        final v = lo + (hi - lo) * pow(r.nextDouble(), 1.5), x = r.nextDouble() * (w + 2 * pad) - pad, y = r.nextDouble() * (h + 2 * pad) - pad;
        for (final (j, color) in colors.indexed) {
          final q = v * const [1.0, .52, .60, .42][j];
          out.add((x, y, q * q, color));
        }
      }
    }
    round(1, 12, 14, 30);
    round(2, 12, 10, 28);
    round(4, 9, 8, 22);
    ringed(9, 10, 24, const [3, 5, 1]);
    round(2, 9, 8, 20);
    ringed(8, 9, 20, const [1, 5, 2, 5]);
    ringed(9, 7, 17, const [4, 3, 5]);
    ringed(7, 7, 16, const [2, 5, 3]);
    round(5, 12, 1.5, 7);
    round(6, 26, .8, 3.0);
    return out;
  }();

  double _fold(double v, double g, double k) {
    final x = cos(pi * v / g);
    return (x < 0 ? -1 : 1) * pow(x.abs(), k).toDouble();
  }

  Offset _drawn(double x, double y) {
    switch (pull) {
      case _Pull.swell:
        x += 40 * _fold(y + 7 * sin(x / 37), 19, 1.15);
        y += 10 * sin(x / 34) + 3.4 * sin(x / 13 + 1);
        x += 5 * sin(y / 15);
      case _Pull.tide:
        y += 34 * _fold(x + 5 * sin(y / 41), 17, 1.3);
        x += 7 * sin(y / 31) + 2.6 * sin(y / 11);
      case _Pull.comb:
        y += 38 * _fold(x, 26, 1.1);
        x += 13 * _fold(y + 4 * sin(x / 30), 13, 2.2);
      case _Pull.shawl:
        y += 30 * _fold(x, 20, 1.2);
        x += 17 * sin(y / 23) + 5 * sin(x / 40);
        y += 9 * sin(x / 19);
      case _Pull.nest:
        x += 9 * sin(y / 36);
        for (var i = -1; i <= (w / 74).ceil(); i++) {
          for (var j = -1; j <= (h / 74).ceil(); j++) {
            final o = Offset(i * 74.0 + (j.isOdd ? 37 : 0) + 14, j * 66.0 + 18), dx = x - o.dx, dy = y - o.dy, d = sqrt(dx * dx + dy * dy);
            if (d > 44) continue;
            final a = 5.4 * pow(1 - d / 44, 1.4) * ((i + j).isEven ? 1 : -1), u = cos(a), v = sin(a);
            x = o.dx + dx * u - dy * v;
            y = o.dy + dx * v + dy * u;
          }
        }
    }
    return Offset(x, y);
  }

  List<(int, Path)> _made() {
    final drops = _drops, n = drops.length, out = <(int, Path)>[];
    // Flat numbers: this loop runs millions of times.
    final xs = Float64List(n), ys = Float64List(n), qs = Float64List(n);
    for (final (i, d) in drops.indexed) {
      xs[i] = d.$1;
      ys[i] = d.$2;
      qs[i] = d.$3;
    }
    final seen = (Offset.zero & s).inflate(14);
    for (var i = 0; i < n; i++) {
      final (cx, cy, r2, color) = drops[i];
      final r = sqrt(r2);
      Offset at(double a) {
        var x = cx + r * cos(a), y = cy + r * sin(a);
        for (var j = i + 1; j < n; j++) {
          final dx = x - xs[j], dy = y - ys[j], d = dx * dx + dy * dy, k = sqrt(1 + qs[j] / (d < .01 ? .01 : d));
          x = xs[j] + dx * k;
          y = ys[j] + dy * k;
        }
        return _drawn(x, y);
      }
      final base = r < 4 ? 12 : 26, pts = <Offset>[];
      void between(double a, Offset p, double b, Offset q, int deep) {
        if (deep > 0 && (q - p).distanceSquared > 26) {
          final k = (a + b) / 2, o = at(k);
          between(a, p, k, o, deep - 1);
          between(k, o, b, q, deep - 1);
        } else {
          pts.add(q);
        }
      }
      var a = 0.0, p = at(0);
      final first = p;
      for (var k = 1; k <= base; k++) {
        final b = k * 2 * pi / base, q = k == base ? first : at(b);
        between(a, p, b, q, r < 4 ? 1 : 4);
        a = b;
        p = q;
      }
      final path = outline(pts);
      if (path.getBounds().overlaps(seen)) out.add((color, path));
    }
    return out;
  }

  void paint() {
    final key = (m.id, s);
    var made = _kept.remove(key);
    if (made == null) {
      made = _made();
      if (_kept.length > 3) _kept.remove(_kept.keys.first);
    }
    _kept[key] = made;
    c.drawRect(Offset.zero & s, fillOf(m.mat[0]));
    for (final (color, path) in made) {
      c.drawPath(path, fillOf(m.mat[color]));
    }
    grain(c, s, Colors.black, Colors.white, a: .07, per: .03, size: .6);
    _page();
  }

  /// The page for the words, pasted on and ruled the way a manuscript is:
  /// a fine line, a band of gold leaf, a fine line, and one line of colour.
  void _page() {
    final i = fit.art, r = fit.story ? Rect.fromLTRB(i, 70, w - i, h - 116) : Rect.fromLTRB(i, i, w - i, h - i);
    c.drawRect(r.shift(const Offset(0, 2.6)), soft(Colors.black, m.dark ? .55 : .34, 5.5));
    c.drawRect(r.shift(const Offset(0, .8)), soft(Colors.black, m.dark ? .4 : .30, 1));
    c.drawRect(r, ramp(r.topLeft, r.bottomRight, [for (final k in m.dark ? [lerp(m.base, m.light, .05), m.base, lerp(m.base, m.edge, .7)] : [lerp(m.base, m.light, .7), m.base, lerp(m.base, m.edge, .45)]) k.withValues(alpha: .965)], const [0, .5, 1]));
    Paint rule(double k, Color color) => lineOf(color, k)..strokeJoin = StrokeJoin.miter;
    final leafed = ramp(r.topLeft, r.bottomRight, [for (final k in const [.05, .55, .0, .65, .1, .45]) lerp(_gilt, Colors.white, k)], const [0, .22, .45, .62, .8, 1])
      ..style = PaintingStyle.stroke
      ..strokeWidth = fit.tight ? 1.5 : 2.3
      ..strokeJoin = StrokeJoin.miter;
    final k = fit.tight ? 1.0 : 1.6;
    c.drawRect(r.deflate(k), leafed);
    c.drawRect(r, rule(.7, lerp(_gilt, Colors.black, .55)));
    c.drawRect(r.deflate(2 * k), rule(.6, lerp(_gilt, Colors.black, .55)));
    c.drawRect(r.deflate(2 * k + (fit.tight ? 1.5 : 2.2)), rule(fit.tight ? .8 : 1.1, m.mat[m.dark ? 3 : 1]));
  }

  Color get _gilt => const Color(0xffcf9f4c);
}
