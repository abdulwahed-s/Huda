import 'dart:math';
import 'package:material_ui/material_ui.dart';
import 'craft.dart';
import 'fit.dart';
import 'palette.dart';

/// A tile panel of Iznik: one tuft of tulips, carnations and a long toothed
/// leaf, painted under the glaze, rising on both sides of the words.
///
/// mat: line, tomato red (it stands proud of the tile), cobalt, turquoise,
/// green, white, joint.
class Garden {
  Garden(this.c, this.s, this.m, this.fit);
  final Canvas c;
  final Size s;
  final Palette m;
  final Fit fit;
  double get w => s.width;
  double get h => s.height;
  late final Color ink = m.mat[0], red = m.mat[1], blue = m.mat[2], sky = m.mat[3], green = m.mat[4], white = m.mat[5], joint = m.mat[6];

  void paint() {
    _tile();
    if (!fit.tight) _tall(fit.story ? h - 500 : h - (h < 400 ? 330 : 400));
    fit.tight ? _border() : _edge();
    _gloss();
  }

  void _tile() {
    c.drawRect(Offset.zero & s, ramp(Offset.zero, Offset(w * .6, h), [lerp(m.base, m.light, m.dark ? .06 : .7), m.base, lerp(m.base, m.edge, .7)], const [0, .5, 1]));
    // The glaze pools a little bluer here and there.
    final r = Random(6);
    for (var i = 0; i < 10; i++) {
      final p = Offset(r.nextDouble() * w, r.nextDouble() * h), k = 40 + 60 * r.nextDouble();
      c.drawCircle(p, k, pool(p, k, [m.edge.withValues(alpha: .30), m.edge.withValues(alpha: 0)]));
    }
  }

  static const _cell = 90.0;
  void _gloss() {
    // The panel is made of square tiles; the joints are lost where the
    // words are and show again among the flowers.
    final dy = h / (h / _cell).round(), side = fit.tight ? 13 : 8, words = Rect.fromLTRB(fit.start - side, fit.top - 8, w - fit.end + side, h - fit.bottom + 8);
    final marks = <Offset>[], shine = <Offset>[];
    void joint_(Offset a, Offset b) {
      final n = ((b - a).distance / 6).round();
      for (var i = 0; i < n; i++) {
        final p = Offset.lerp(a, b, i / n)!, q = Offset.lerp(a, b, (i + 1) / n)!;
        if (words.contains(p) || words.contains(q)) continue;
        marks..add(p)..add(q);
        shine..add(p + const Offset(.7, .7))..add(q + const Offset(.7, .7));
      }
    }
    for (var x = _cell; x < w - 5; x += _cell) {
      joint_(Offset(x, 0), Offset(x, h));
    }
    for (var y = dy; y < h - 5; y += dy) {
      joint_(Offset(0, y), Offset(w, y));
    }
    lines(c, marks, lineOf(joint, .7, m.dark ? .40 : .32));
    lines(c, shine, lineOf(Colors.white, .5, m.dark ? .14 : .6));
    grain(c, s, joint, Colors.white, a: .06, per: .010);
  }

  void _edge() {
    final k = fit.tight ? 4.5 : 6.5, r = (Offset.zero & s);
    c.drawRect(r.deflate(k / 2), lineOf(blue, k)..strokeJoin = StrokeJoin.miter);
    c.drawRect(r.deflate(k + 1.1), lineOf(m.dark ? white : ink, .9, .9)..strokeJoin = StrokeJoin.miter);
    c.drawRect(r.deflate(k + 3.4), lineOf(sky, 1.5)..strokeJoin = StrokeJoin.miter);
  }

  // Under-glaze colour: a soft pool of pigment inside one drawn line.
  void _enamel(Pts p, Color col, {double line = 1, bool raised = false}) {
    final path = outline(p), b = path.getBounds();
    if (raised) c.drawPath(path.shift(const Offset(.7, 1.1)), fillOf(m.dark ? Colors.black : ink, .28));
    c.drawPath(path, ramp(b.topLeft, b.bottomRight, [lerp(col, white, .24), col, lerp(col, ink, .20)], const [0, .45, 1]));
    if (raised) (Mesh()..bevel(p, 1.4, Colors.white, lerp(col, Colors.black, .6), power: .55)).draw(c);
    c.drawPath(path, lineOf(ink, line));
  }

  void _put(Offset o, double turn, double k, void Function() draw) {
    c.save();
    c.translate(o.dx, o.dy);
    c.rotate(turn);
    c.scale(k);
    draw();
    c.restore();
  }

  Path _stem(Pts p, double k) {
    final path = outline(p, false);
    c.drawPath(path, lineOf(ink, k + 1.5));
    c.drawPath(path, lineOf(green, k));
    return path;
  }

  /// The long tulip of the Ottoman gardens: petals like daggers.
  void _tulip([Color? tint, Color? inner]) {
    final a = tint ?? red, b = inner ?? blue;
    for (final x in [-1.0, 1.0]) {
      _enamel([for (final p in (Pen(0, 0)..c(8, -3, 13, -14, 9.5, -27)..c(8.5, -34, 12, -41, 15, -47)..c(5, -43, 0, -32, 0, -18)).pts) Offset(p.dx * x, p.dy)], a, raised: true);
      c.drawPath((Path()..moveTo(x * 3.4, -7)..cubicTo(x * 8, -16, x * 6, -28, x * 10, -39)), lineOf(white, 1.3, .95));
    }
    _enamel((Pen(0, -1)..c(-8.5, -8, -7.5, -28, 0, -47)..c(7.5, -28, 8.5, -8, 0, -1)).pts, a, raised: true);
    _enamel((Pen(0, -8)..c(-3.6, -13, -3.2, -23, 0, -32)..c(3.2, -23, 3.6, -13, 0, -8)).pts, white, line: .5);
    _enamel((Pen(0, -10.5)..c(-1.8, -14, -1.6, -21, 0, -26)..c(1.6, -21, 1.8, -14, 0, -10.5)).pts, b, line: .3);
    c.drawCircle(const Offset(0, 0), 2.2, fillOf(green));
    c.drawCircle(const Offset(0, 0), 2.2, lineOf(ink, .8));
  }

  /// A carnation seen from the side, toothed like a fan.
  void _carnation([Color? tint]) {
    final a = tint ?? red;
    for (final i in const [-3, 3, -2, 2, -1, 1, 0]) {
      c.save();
      c.rotate(i * .36);
      final top = -31.0 + i.abs() * 1.5;
      _enamel((Pen(0, -5)..c(-3, -14, -8.2, -20, -8, top + 4)..l(-6, top + 1)..l(-4.4, top + 3.4)..l(-2.4, top - 1)..l(0, top + 1.8)..l(2.4, top - 1)..l(4.4, top + 3.4)..l(6, top + 1)..l(8, top + 4)..c(8.2, -20, 3, -14, 0, -5)).pts, i.isEven ? a : lerp(a, ink, .10), raised: true, line: .9);
      c.drawPath((Path()..moveTo(0, -10)..lineTo(0, top + 8)), lineOf(white, 1.2, .9));
      c.drawCircle(Offset(0, top + 5.6), 1.15, fillOf(white));
      c.restore();
    }
    _enamel((Pen(0, 1)..c(-6, -1, -6.4, -9, -7.8, -14)..l(-4, -11.4)..l(0, -15)..l(4, -11.4)..l(7.8, -14)..c(6.4, -9, 6, -1, 0, 1)).pts, green, line: .9);
    c.drawLine(const Offset(0, -2), const Offset(0, -9), lineOf(white, .8, .8));
  }

  /// A garden rose from above: two rows of petals.
  void _rose([Color? tint]) {
    final a = tint ?? sky;
    for (final (n, r, k, col) in [(8, 15.0, 7.0, a), (6, 8.6, 4.8, white)]) {
      for (var i = 0; i < n; i++) {
        final d = i * 2 * pi / n + (n == 6 ? .3 : 0);
        c.save();
        c.rotate(d);
        _enamel((Pen(1, 0)..c(r * .4, -k, r * .95, -k * 1.05, r, -k * .30)..q(r * .93, 0, r, k * .30)..c(r * .95, k * 1.05, r * .4, k, 1, 0)).pts, col, line: .8);
        c.restore();
      }
    }
    c.drawCircle(Offset.zero, 4.4, fillOf(red));
    c.drawCircle(Offset.zero, 4.4, lineOf(ink, .8));
    for (var i = 0; i < 6; i++) {
      c.drawCircle(pol(Offset.zero, 2.3, i * pi / 3), .7, fillOf(white));
    }
  }

  void _spring(double r) {
    for (var i = 0; i < 5; i++) {
      final p = pol(Offset.zero, r * .62, i * 2 * pi / 5 - pi / 2);
      c.drawCircle(p, r * .46, fillOf(blue));
      c.drawCircle(p, r * .46, lineOf(ink, r * .09));
      c.drawCircle(pol(Offset.zero, r * .72, i * 2 * pi / 5 - pi / 2), r * .17, fillOf(white));
    }
    c.drawCircle(Offset.zero, r * .30, fillOf(red));
    c.drawCircle(Offset.zero, r * .30, lineOf(ink, r * .08));
  }

  /// A spike of hyacinth.
  void _hyacinth() {
    c.drawLine(const Offset(0, 2), const Offset(0, -48), lineOf(green, 1.4));
    for (var i = 0; i < 8; i++) {
      final y = -5.0 - i * 6, k = 1 - i * .095;
      for (final x in i == 7 ? const [0.0] : const [-1.0, 1.0]) {
        _put(Offset(x * 5.8 * k, y), 0, 1, () => _spring(4.5 * k + .4));
      }
    }
  }

  /// The toothed "saz" leaf, a line of blossom along its rib.
  void _saz(Pts spine, double wide, bool flowers) {
    final n = spine.length, a = <Offset>[], b = <Offset>[];
    for (var i = 0; i < n; i++) {
      final v = spine[min(n - 1, i + 1)] - spine[max(0, i - 1)], u = Offset(v.dy, -v.dx) / max(1e-6, v.distance), t = i / (n - 1);
      final body = wide * pow(sin(pi * pow(t, .72)), .85), saw = 1 - .30 * ((t * 13) % 1);
      a.add(spine[i] + u * (body * saw));
      b.add(spine[i] - u * (body * .62 * (1 - .22 * ((t * 13 + .5) % 1))));
    }
    _enamel([...a, ...b.reversed], sky, line: 1.1);
    c.drawPath(outline([...a, ...spine.reversed]), fillOf(blue, .22));
    c.drawPath(outline(spine, false), lineOf(white, 1.5));
    for (var i = 5; i < n - 4; i += 4) {
      c.drawLine(spine[i], Offset.lerp(spine[min(n - 1, i + 3)], a[min(n - 1, i + 3)], .78)!, lineOf(white, .7, .8));
      c.drawLine(spine[i], Offset.lerp(spine[min(n - 1, i + 3)], b[min(n - 1, i + 3)], .72)!, lineOf(white, .7, .8));
    }
    if (!flowers) return;
    for (final t in const [.24, .44, .62, .77]) {
      _put(spine[(t * (n - 1)).round()], t * 3, 1, () => _spring(wide * (.46 - t * .20)));
    }
  }

  void _blade(Offset o, double long, double turn, double bend) => _put(o, turn, 1, () {
    final p = (Pen(0, 0)..c(-5, -long * .3, -4 + bend * .4, -long * .7, bend, -long)..c(4 + bend * .5, -long * .62, 7, -long * .25, 3, 0)).pts;
    _enamel(p, green, line: .95);
    c.drawPath((Path()..moveTo(1, -2)..cubicTo(0, -long * .3, bend * .3, -long * .65, bend * .92, -long * .92)), lineOf(white, .7, .7));
  });

  Offset _end(Pts p) => p.last;
  double _dir(Pts p) => atan2(p.last.dy - p[p.length - 3].dy, p.last.dx - p[p.length - 3].dx) + pi / 2;

  void _tall(double top) {
    final y = h - 9, x = w / 2, deep = fit.art, small = h < 400, mid_ = fit.mid;
    // Places are measured from the root; [r] is how high the sides climb.
    final r = y - top, k = mid_ ? .80 : small ? .92 : 1.0, q_ = min(1.0, deep / 118);
    final left = (Pen(x - 4, y)..c(x - 50, y - deep * .66, 36, y - deep * .34, 27, y - r * .46)..c(24, y - r * .60, 21, y - r * .66, mid_ ? 25 : 25.5, y - r * .80)).pts;
    final right = (Pen(x + 5, y)..c(x + 56, y - deep * .70, w - 33, y - deep * .42, w - 28, y - r * .36)..c(w - 25, y - r * .45, w - 25, y - r * .50, w - (mid_ ? 27 : 26), y - r * .56)).pts;
    // In the middle picture they reach further out, clear of the last line.
    final far = fit.mid ? 1.26 : 1.0, up = fit.mid ? .22 : .46, l2 = (Pen(x - 2, y)..c(x - 22, y - deep * up, x - 58, y - deep * up, x - 84 * far, y - deep * .58)).pts;
    final r2 = (Pen(x + 2, y)..c(x + 18, y - deep * up, x + 44, y - deep * (up + .1), x + (mid_ ? 92 : 66), y - deep * .48)).pts;
    final high = mid_ ? .18 : .38, mid = (Pen(x, y)..c(x - 3, y - deep * high * .5, x + 6, y - deep * high * .8, x + 1, y - deep * high)).pts;
    // The long leaves sweep up behind everything.
    final sweep = (Pen(x + 24, y - 1)..c(x + 96, y - 5, w - 24, y - deep * .30, w - 19, y - deep * 1.02)..c(w - 16, y - deep * 1.30, w - 18, y - deep * 1.55, w - 26, y - deep * 1.80)).pts;
    _saz(_even(sweep, 44), 16 * k, true);
    final low = (Pen(x - 22, y - 1)..c(x - 80, y - 3, x - 122, y - 10, 23, y - deep * .62)).pts;
    _saz(_even(low, 34), 14 * k, false);
    for (final p in [l2, r2, mid, left, right]) {
      _stem(p, 2.5);
    }
    // Leaves and small flowers all the way up the climbing stems.
    for (final (p, t, turn, long) in [(left, .40, -.5, 30.0), (left, .50, .8, 26.0), (left, .62, -.6, 28.0), (left, .74, .7, 24.0), (left, .88, -.5, 22.0), (right, .50, -.5, 25.0), (right, .62, .6, 24.0), (right, .74, -.7, 26.0), (right, .88, .5, 15.0), (l2, .62, -.9, 26.0), (l2, .5, .7, 22.0), (r2, .52, .2, 26.0), (r2, .7, 1.0, 20.0)]) {
      final i = (t * (p.length - 1)).round();
      _blade(p[i], long * k * (mid_ && (p == l2 || p == r2) ? .5 : mid_ ? .60 : .54), atan2(p[i].dy - p[i - 1].dy, p[i].dx - p[i - 1].dx) + pi / 2 + turn, turn * 9);
    }
    // A second flower leaves each climbing stem on its own stalk.
    void side(Pts p, double t, Offset to, double turn, double z, void Function() draw) {
      final a = p[(t * (p.length - 1)).round()], b = a + to;
      final q = (Pen(a.dx, a.dy)..q(a.dx + to.dx * .9, a.dy + to.dy * .25, b.dx, b.dy)).pts;
      _stem(q, 1.8);
      _put(b, turn, z * k, draw);
    }
    side(right, .52, const Offset(-3, -25), -.3, .54, _rose);
    _put(_end(left), _dir(left) * .4, (mid_ ? .92 : .80) * k, _tulip);
    _put(_end(right), _dir(right) * .5, .62 * k, _carnation);
    _put(_end(l2), -1.02, 1.30 * k * q_, _carnation);
    _put(_end(r2), .92, 1.22 * k * q_, () => _tulip(blue, red));
    // In the middle picture the mark hangs low: a small flower stands under it.
    if (fit.mid) {
      _put(_end(mid) + const Offset(0, 3), 0, 1.05, () => _spring(8));
    } else {
      _put(_end(mid), .03, min(1.22 * k, (deep * .60 - 9) / 47), _tulip);
    }
    // Smaller things in the gaps.
    _put(left[(left.length * .70).round()] + const Offset(3, -2), .5, 1.1 * k, () => _spring(7));
    _put(right[(right.length * .80).round()] + const Offset(-3, 2), 0, 1.1 * k, () => _spring(7));
    _put(Offset(x - 46, y - deep * .24), -.25, 1.05 * k, _rose);
    _put(Offset(x + 42, y - deep * .20), .3, .98 * k, _rose);
    _put(Offset(x - 116, y - deep * .20), -.62, .84 * k, _hyacinth);
    _put(Offset(x + 110, y - deep * .30), .5, 1.0 * k, () => _spring(8));
    _tuft(x, y, mid_ ? .82 : 1.1);
  }

  /// Long words: the garden gives way to a border of spring flowers on a
  /// running stem, as tiled walls are edged.
  void _border() {
    const k = 11.6, half = k / 2;
    c.drawPath(Path()..fillType = PathFillType.evenOdd..addRect(Offset.zero & s)..addRect((Offset.zero & s).deflate(k)), ramp(Offset.zero, Offset(w, h), [lerp(blue, sky, .16), blue, lerp(blue, ink, .22)], const [0, .5, 1]));
    void run(Offset a, Offset b) {
      final long = (b - a).distance - 2 * k, u = (b - a) / (b - a).distance, v = Offset(-u.dy, u.dx), from = a + u * k;
      final n = (long / 25).round(), step = long / n;
      Offset at(double t, double y) => from + u * (t * step) + v * y;
      final stem = [for (var i = 0; i <= n * 8; i++) at(i / 8, 2.7 * cos(pi * i / 8))];
      final leaves = Path(), veins = <Offset>[], petals = Path(), hearts = Path(), buds = Path();
      for (var i = 0; i < n; i++) {
        final up = i.isEven ? 1.0 : -1.0, o = at(i.toDouble(), up * .6);
        if (i > 0) {
          for (var q = 0; q < 6; q++) {
            petals.addOval(Rect.fromCircle(center: o + pol(Offset.zero, 2.75, q * pi / 3 + .3), radius: 1.95));
          }
          hearts.addOval(Rect.fromCircle(center: o, radius: 1.55));
        }
        // A pair of leaves curling away from the stem between two flowers.
        for (final e in [1.0, -1.0]) {
          final root = at(i + .5, 0), tip = at(i + .5 + e * .26, e * up * 4.4), side = at(i + .5 + e * .02, e * up * 4.6), low = at(i + .5 + e * .26, e * up * 1.0);
          leaves
            ..moveTo(root.dx, root.dy)
            ..quadraticBezierTo(side.dx, side.dy, tip.dx, tip.dy)
            ..quadraticBezierTo(low.dx, low.dy, root.dx, root.dy);
          veins..add(root)..add(Offset.lerp(root, tip, .8)!);
        }
        buds.addOval(Rect.fromCircle(center: at(i + .5, 0), radius: 1.25));
      }
      c.drawPath(outline(stem, false), lineOf(lerp(green, white, .30), 1.0));
      c.drawPath(leaves, fillOf(lerp(sky, white, .22)));
      lines(c, veins, lineOf(lerp(blue, ink, .4), .45, .8));
      c.drawPath(petals, fillOf(white));
      c.drawPath(hearts, fillOf(red));
      c.drawPath(buds, fillOf(red));
    }
    run(const Offset(0, half), Offset(w, half));
    run(Offset(0, h - half), Offset(w, h - half));
    run(const Offset(half, 0), Offset(half, h));
    run(Offset(w - half, 0), Offset(w - half, h));
    for (final o in [const Offset(half, half), Offset(w - half, half), Offset(half, h - half), Offset(w - half, h - half)]) {
      for (var q = 0; q < 8; q++) {
        c.drawCircle(pol(o, 3.7, q * pi / 4), 1.9, fillOf(white));
      }
      c.drawCircle(o, 2.9, fillOf(red));
      c.drawCircle(o, 1.1, fillOf(white));
    }
    final r = (Offset.zero & s).deflate(k);
    c.drawRect(r.deflate(.5), lineOf(m.dark ? white : ink, 1, .9)..strokeJoin = StrokeJoin.miter);
    c.drawRect(r.deflate(3.0), lineOf(sky, 1.4)..strokeJoin = StrokeJoin.miter);
  }

  void _tuft(double x, double y, double k) {
    for (final (dx, long, a, b) in const [(-9.0, 34.0, -.95, -5.0), (9.0, 34.0, .95, 5.0), (-5.0, 30.0, -.45, -3.0), (5.0, 30.0, .45, 3.0), (0.0, 22.0, 0.0, 0.0)]) {
      _put(Offset(x + dx * k, y + 1), 0, k, () => _blade(Offset.zero, long, a, b));
    }
  }

  static Pts _even(Pts p, int n) {
    final len = <double>[0];
    for (var i = 1; i < p.length; i++) {
      len.add(len.last + (p[i] - p[i - 1]).distance);
    }
    final out = <Offset>[];
    var j = 0;
    for (var i = 0; i <= n; i++) {
      final d = len.last * i / n;
      while (j < len.length - 2 && len[j + 1] < d) {
        j++;
      }
      out.add(Offset.lerp(p[j], p[j + 1], ((d - len[j]) / max(1e-6, len[j + 1] - len[j])).clamp(0, 1))!);
    }
    return out;
  }
}
