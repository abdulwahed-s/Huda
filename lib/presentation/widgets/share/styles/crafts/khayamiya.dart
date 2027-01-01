// Khayamiya: the tentmakers' appliqué of Cairo. Cut cotton, turned under and
// sewn on in layers; a lotus plant grows from the foot of the tent wall and the
// scalloped valance hangs over the words.
import 'dart:ui' as ui;
import 'dart:typed_data';
import 'core.dart';

class Khayamiya extends Art {
  const Khayamiya();

  double _plant(Frame f) => switch (f.load) { 0 => f.square ? 84 : 120, 1 => f.square ? 62 : 78, _ => 24 };
  double _hem(Frame f) => f.story ? 162 : 27;
  double _val(Frame f) => f.story ? (f.load == 2 ? 84 : 118) : f.load == 2 ? 26 : f.square ? 33 : 43;

  @override
  Room room(Frame f) {
    final v = _val(f), hem = _hem(f), p = _plant(f);
    final side = f.load == 0 ? 44.0 : f.load == 1 ? 34.0 : 23.0;
    final top = v + (f.load == 2 ? 11 : 14);
    return Room(
      title: Rect.fromLTWH(60, top, 240, 28),
      text: Rect.fromLTRB(side, top + (f.load == 2 ? 30 : 34), 360 - side, f.h - hem - 12 - p / 142 * 161 - (p > 71 ? 20 : f.load == 2 && f.h > 500 && !f.story ? (f.h > 640 ? 28 : 19) : 11)),
      foot: f.story ? Rect.fromLTWH(40, f.h - 157, 280, 22) : Rect.fromLTWH(24, f.h - 22, 312, 19),
    );
  }

  @override
  bool get hushesItself => true;
  @override
  double calm(Palette m) => .4;

  // The mark always sits on the dark hem.
  @override
  Color footInk(Palette m) => const Color(0xffffe0a0);
  @override
  Color footQuiet(Palette m) => const Color(0xfff8ecd4);

  @override
  void paint(Canvas c, Frame f, Palette m) {
    final r = Offset.zero & f.s, w = f.w, h = f.h;
    c.drawRect(r, line(r, [m[0].down(.1), m[0], m[0], m[0].down(.12)], stops: const [0, .2, .75, 1]));
    // The wall hangs in soft folds.
    for (final (x, wide, a) in const [(38.0, 50.0, .10), (118.0, 66.0, .06), (214.0, 58.0, .08), (306.0, 62.0, .11)]) {
      final q = Rect.fromLTWH(x - wide / 2, 0, wide, h);
      c.drawRect(q, line(q, [Colors.black.at(0), Colors.black.at(a), Colors.white.at(a * .55), Colors.white.at(0)], from: Alignment.centerLeft, to: Alignment.centerRight, stops: const [0, .42, .6, 1]));
    }
    soft(c, Offset(w * .5, h * .4), 230, h * .42, m[0].up(m.dark ? .14 : .6), m.dark ? .4 : .8);
    c.drawRect(r, fill(field(m).at(calm(m))));
    final cut = _Cut(c, m);
    final foot = h - _hem(f);
    _grow(c, cut, m, foot, _plant(f), f);
    _base(c, cut, m, Rect.fromLTRB(0, foot, w, h), f);
    _valance(c, cut, m, _val(f), w);
    Tex.cloth(c, r, m.dark ? .13 : .1);
    shade(c, f.s, Colors.black, m.dark ? .26 : .09, light: Offset(w * .42, h * .3), reach: .8);
  }

  void _valance(Canvas c, _Cut cut, Palette m, double v, double w) {
    const n = 7;
    final step = w / n;
    Path drop(double x, double len, double half) => Path()
      ..moveTo(x - half, -4)
      ..lineTo(x - half, v * .46)
      ..cubicTo(x - half, v * .74, x - half * .42, v * .72, x - half * .3, v * .86)
      ..quadraticBezierTo(x - half * .12, len * .98, x, len)
      ..quadraticBezierTo(x + half * .12, len * .98, x + half * .3, v * .86)
      ..cubicTo(x + half * .42, v * .72, x + half, v * .74, x + half, v * .46)
      ..lineTo(x + half, -4)
      ..close();
    for (var i = 0; i < n; i++) {
      final p = drop(step * (i + .5), v + 2, step / 2);
      for (var k = 5; k > 0; k--) {
        c.drawPath(p.shift(Offset(0, k * 1.5)), stroke(Colors.black.at(.05), k * 1.8));
      }
      c.drawPath(p.shift(const Offset(0, 5)), fill(Colors.black.at(.22)));
    }
    for (var i = 0; i < n; i++) {
      final x = step * (i + .5), odd = i.isOdd;
      cut(drop(x, v + 2, step / 2 - .4), odd ? m[6] : m[1], shadow: false);
      cut(drop(x, v - 5, step / 2 - 6), odd ? m[2] == m[6] ? m[0] : m[2] : m[7], shadow: false);
      put(c, Offset(x, v * .5), 0, v / 43, () {
        for (final a in [-.62, .62, 0.0]) {
          put(c, const Offset(0, 9), a, 1, () => cut(petal(5, 21), odd ? m[6] : m[1], lift: .5));
        }
      });
    }
  }

  void _base(Canvas c, _Cut cut, Palette m, Rect r, Frame f) {
    cut(Path()..addRect(r.inflate(3).translate(0, 3)), m[1]);
    // A row of pointed leaves stands on the hem.
    const n = 15;
    for (var i = 0; i < n; i++) {
      final x = (i + .5) * 360 / n;
      cut(
        Path()
          ..moveTo(x - 11.6, r.top + 1)
          ..quadraticBezierTo(x - 10, r.top - 8, x, r.top - 14)
          ..quadraticBezierTo(x + 10, r.top - 8, x + 11.6, r.top + 1)
          ..close(),
        i.isEven ? m[7] : m[3],
        lift: .6,
      );
    }
    cut(Path()..addRect(Rect.fromLTWH(-4, r.top - 1, 368, 5)), m[6], lift: .5);
    if (f.story) {
      cut(Path()..addRect(Rect.fromLTWH(-4, r.top + 34, 368, 4)), m[3], lift: .5);
      for (var i = 0; i < 9; i++) {
        final o = Offset(20 + i * 40, r.top + 67);
        rosette(c, cut, o, 17, [i.isEven ? m[2] : m[7], i.isEven ? m[7] : m[3], m[1]]);
      }
      cut(Path()..addRect(Rect.fromLTWH(-4, r.top + 96, 368, 4)), m[3], lift: .5);
      for (var i = 0; i < 9; i++) {
        lotus(c, cut, Offset(i * 45, r.bottom - 6), 30, 0, [i.isEven ? m[2] : m[7], i.isEven ? m[4] : m[3], m[7]], m[5]);
      }
    }
  }

  static Path petal(double w, double l) => Path()
    ..moveTo(0, 0)
    ..cubicTo(-w * .9, -l * .28, -w * 1.05, -l * .62, 0, -l)
    ..cubicTo(w * 1.05, -l * .62, w * .9, -l * .28, 0, 0)
    ..close();

  static void rosette(Canvas c, _Cut cut, Offset o, double r, List<Color> k) {
    for (var i = 0; i < 8; i++) {
      put(c, o, i * pi / 4, 1, () => cut(petal(r * .36, r), k[0], lift: .4));
    }
    for (var i = 0; i < 8; i++) {
      put(c, o, i * pi / 4 + pi / 8, 1, () => cut(petal(r * .2, r * .66), k[1], lift: .3));
    }
    cut(Path()..addOval(Rect.fromCircle(center: o, radius: r * .24)), k[2], lift: .4);
  }

  /// The lotus from the side: three rows of petals on a calyx.
  static void lotus(Canvas c, _Cut cut, Offset o, double r, double turn, List<Color> k, Color leaf) {
    put(c, o, turn, 1, () {
      for (final a in [-1.38, 1.38, -1.0, 1.0]) {
        put(c, Offset.zero, a, 1, () => cut(petal(r * .2, r * .96), k[0]));
      }
      for (final a in [-.64, .64, -.3, .3]) {
        put(c, Offset.zero, a, 1, () => cut(petal(r * .22, r * 1.06), k[0]));
      }
      for (final a in [-.86, .86, -.45, .45, 0.0]) {
        put(c, Offset.zero, a, 1, () => cut(petal(r * .17, r * .8), k[1], lift: .7));
      }
      for (final a in [-.3, .3, 0.0]) {
        put(c, Offset.zero, a, 1, () => cut(petal(r * .13, r * .54), k[2], lift: .6));
      }
      for (final a in [-1.15, 1.15, -.55, .55, 0.0]) {
        put(c, Offset(0, r * .06), a, 1, () => cut(petal(r * .11, r * .36), leaf, lift: .5));
      }
      cut(Path()..addOval(Rect.fromCenter(center: Offset(0, r * .07), width: r * .3, height: r * .2)), k[2], lift: .5);
    });
  }

  /// A split leaf, the oldest leaf of the arabesque.
  static Path split(double l, double w) => Path()
    ..moveTo(0, 0)
    ..cubicTo(-w * .5, -l * .1, -w * 1.1, -l * .34, -w * .86, -l * .66)
    ..cubicTo(-w * .8, -l * .8, -w * .55, -l * .86, -w * .38, -l * .78)
    ..cubicTo(-w * .52, -l * .6, -w * .3, -l * .44, 0, -l * .42)
    ..cubicTo(w * .1, -l * .7, w * .42, -l * .92, w * .95, -l)
    ..cubicTo(w * .95, -l * .6, w * .72, -l * .1, 0, 0)
    ..close();

  void _grow(Canvas c, _Cut cut, Palette m, double foot, double p, Frame f) {
    final y = foot - 12, tall = p / 142;
    for (final s in [1.0, -1.0]) {
      c.save();
      c.translate(180, 0);
      c.scale(s, 1);
      // The stems: one long scroll and one small.
      final long = Path();
      run(long, [
        Offset(0, y),
        Offset(34, y - 16 * tall),
        Offset(84, y - 12 * tall),
        Offset(128, y - 44 * tall),
        Offset(148, y - 92 * tall),
        Offset(151, y - 140 * tall),
        Offset(134, y - 160 * tall),
        Offset(120, y - 143 * tall),
        Offset(130, y - 130 * tall),
      ]);
      final small = Path();
      run(small, [
        Offset(58, y - 16 * tall),
        Offset(82, y - 44 * tall),
        Offset(82, y - 78 * tall),
        Offset(62, y - 86 * tall),
        Offset(54, y - 68 * tall),
        Offset(66, y - 60 * tall),
      ]);
      for (final q in [long, small]) {
        cut.stem(q, m[5], 4.6);
      }
      final pts = along(long, 24, from: 20);
      for (var i = 0; i < pts.length - 2; i++) {
        final (o, a) = pts[i];
        final side = i.isEven ? 1 : -1;
        put(c, o, a + pi / 2 + side * .85, 1, () => cut(split(19 - i * .7, 8.5), i % 3 == 1 ? m[3] : m[5].up(.12), lift: .7), sx: side.toDouble());
      }
      for (final (o, a) in along(small, 21, from: 14).take(4)) {
        put(c, o, a + pi / 2 + .9, 1, () => cut(petal(4.6, 15), m[5].up(.12), lift: .6));
      }
      if (tall > .5) {
        rosette(c, cut, Offset(128, y - 146 * tall), 17, [m[2], m[7], m[1]]);
        rosette(c, cut, Offset(66, y - 68 * tall), 15, [m[7], m[2], m[1]]);
        lotus(c, cut, Offset(116, y - 34 * tall), 27, .62, [m[4], m[6], m[7]], m[5]);
      } else {
        rosette(c, cut, Offset(142, y - 23), 13, [m[2], m[7], m[1]]);
        lotus(c, cut, Offset(82, y - 12), 24, .5, [m[4], m[6], m[7]], m[5]);
      }
      c.restore();
    }
    final r = (46 * tall).clamp(f.load == 2 ? 26.0 : 33.0, 60.0);
    lotus(c, cut, Offset(180, y - 2), r * 1.38, 0, [m[2], m[4], m[7]], m[5]);
  }

  @override
  void mark(Canvas c, Size s, Palette m) {
    final o = s.center(Offset.zero), r = s.width / 2;
    for (var i = 0; i < 8; i++) {
      put(c, o, i * pi / 4, 1, () => c.drawPath(petal(r * .34, r), fill(m.brass.at(.9))));
    }
    c.drawCircle(o, r * .68, fill(m[0]));
    c.drawCircle(o, r * .68, stroke(m.brass, .7));
  }

  @override
  void divider(Canvas c, Size s, Palette m) {
    final o = s.center(Offset.zero);
    for (var i = -3; i <= 3; i++) {
      final x = o.dx + i * 11.0;
      if (i == 0) {
        for (var k = 0; k < 8; k++) {
          put(c, o, k * pi / 4, 1, () => c.drawPath(petal(1.9, 5.6), fill(m.brass)));
        }
      } else {
        c.drawLine(Offset(x - 3, o.dy), Offset(x + 3, o.dy), stroke(m.brass.at(.8), 1.3));
      }
    }
  }
}

/// Scissors, needle and thread.
class _Cut {
  _Cut(this.c, this.m);
  final Canvas c;
  final Palette m;

  void call(Path p, Color k, {bool shadow = true, double lift = 1}) {
    if (shadow) {
      c.drawPath(p.shift(Offset(.5, 1.5 * lift)), stroke(Colors.black.at(.1), 2.6 * lift));
      c.drawPath(p.shift(Offset(.4, 1.1 * lift)), fill(Colors.black.at(.3)));
    }
    final b = p.getBounds();
    c.drawPath(p, span(b.topLeft, b.bottomRight, [k.up(.1), k, k.down(.08)]));
    c.drawPath(p, stroke(k.down(.22), .5));
    _sew(p, k);
  }

  /// Small hem stitches just inside the turned edge.
  void _sew(Path p, Color k) {
    final area = _turn(p);
    final pts = along(p, 3.1, from: 1);
    final a = Float32List(pts.length * 4);
    var n = 0;
    for (final (o, t) in pts) {
      final d = Offset(cos(t), sin(t)), q = o + Offset(-d.dy, d.dx) * (area > 0 ? 1.25 : -1.25);
      a[n++] = q.dx - d.dx * .75;
      a[n++] = q.dy - d.dy * .75;
      a[n++] = q.dx + d.dx * .75;
      a[n++] = q.dy + d.dy * .75;
    }
    final light = k.computeLuminance() > .4;
    c.drawRawPoints(ui.PointMode.lines, a, stroke(light ? k.down(.34).at(.75) : k.up(.5).at(.75), .5));
  }

  double _turn(Path p) {
    var s = 0.0;
    Offset? first, last;
    for (final (o, _) in along(p, 6)) {
      first ??= o;
      if (last != null) s += last.dx * o.dy - o.dx * last.dy;
      last = o;
    }
    if (first != null && last != null) s += last.dx * first.dy - first.dx * last.dy;
    return s;
  }

  void stem(Path p, Color k, double w) {
    c.drawPath(p.shift(const Offset(.4, 1.3)), stroke(Colors.black.at(.28), w + .6));
    c.drawPath(p, stroke(k.down(.2), w));
    c.drawPath(p, stroke(k, w - .9));
    final pts = along(p, 3.2);
    final a = Float32List(pts.length * 8);
    var n = 0;
    for (final (o, t) in pts) {
      final d = Offset(cos(t), sin(t)), q = Offset(-d.dy, d.dx) * (w / 2 - 1.2);
      for (final s in [1.0, -1.0]) {
        a[n++] = o.dx + q.dx * s - d.dx * .7;
        a[n++] = o.dy + q.dy * s - d.dy * .7;
        a[n++] = o.dx + q.dx * s + d.dx * .7;
        a[n++] = o.dy + q.dy * s + d.dy * .7;
      }
    }
    c.drawRawPoints(ui.PointMode.lines, a, stroke(k.up(.5).at(.7), .45));
  }
}
