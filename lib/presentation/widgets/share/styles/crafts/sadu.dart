// Sadu: the weaving of the Bedouin of Arabia. Every yarn is drawn. Warp bands
// run down one side of the cloth, the words sit on the plain field, and the
// warp ends hang as a twisted fringe.
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'core.dart';

class Sadu extends Art {
  const Sadu();


  @override
  bool get start => true;
  @override
  double get reach => .86;

  @override
  bool get hushesItself => true;

  @override
  Color field(Palette m) => m.dark ? m[0].down(.3) : m[0].up(.12);
  @override
  double calm(Palette m) => m.dark ? .42 : .55;

  static const cw = 2.4, ch = 3.0;
  int _band(Frame f) => f.load == 2 ? 16 : 32;
  double _fringe(Frame f) => f.story ? 84 : f.load == 2 ? 16 : 34;

  @override
  Room room(Frame f) {
    final top = f.story ? 104.0 : f.square || f.load == 2 ? 22.0 : 38.0, band = _band(f) * cw + (f.load == 2 ? 17 : 26);
    final near = f.load == 2 ? 19.0 : 30.0, end = f.story ? f.h - 125 : f.h - _fringe(f);
    double l(double a) => f.rtl ? a : 360 - a;
    final x0 = l(band), x1 = l(360 - near);
    final a = min(x0, x1), b = max(x0, x1);
    return Room(
      title: Rect.fromLTRB(a, top, b, top + 28),
      text: Rect.fromLTRB(a, top + 31, b, end - 38),
      foot: Rect.fromLTRB(a, end - 33, b, end - 11),
      footSpread: false,
    );
  }

  static ui.Image? _yarn;
  static ui.Image get yarn => _yarn ??= () {
    final rec = ui.PictureRecorder(), c = Canvas(rec);
    // Two leaning stitches, as spun wool shows them.
    // The second pair is the same yarn, finer and paler, for a light field.
    for (var k = 0; k < 4; k++) {
      c.save();
      c.translate(k * 16.0, 0);
      c.clipRect(const Rect.fromLTWH(0, 0, 16, 20));
      c.drawRect(const Rect.fromLTWH(0, 0, 16, 20), fill(const Color(0xff8a8a8a)));
      if (k.isOdd) {
        c.translate(16, 0);
        c.scale(-1, 1);
      }
      final p = Path()
        ..moveTo(1, 5)
        ..cubicTo(4, -1, 13, -2, 15, 3)
        ..cubicTo(16, 9, 13, 20, 9, 21)
        ..cubicTo(3, 21, 0, 12, 1, 5);
      c.drawPath(p, Paint()..shader = ui.Gradient.linear(const Offset(1, 0), const Offset(15, 4), const [Color(0xffb8b8b8), Color(0xffffffff), Color(0xffd0d0d0)], const [0, .45, 1]));
      for (var i = 0; i < 4; i++) {
        c.drawLine(Offset(2.0 + i * 3.4, 2), Offset(4.0 + i * 3, 19), stroke(const Color(0xff9c9c9c).at(.55), .9));
      }
      if (k > 1) c.drawRect(const Rect.fromLTWH(-1, -1, 18, 22), fill(Colors.white.at(.82)));
      c.restore();
    }
    final pic = rec.endRecording(), i = pic.toImageSync(64, 20);
    pic.dispose();
    return i;
  }();

  /// The colour at one yarn of the wide band: [u] across, [v] down.
  int _motif(int u, int v, int wide) {
    if (wide == 16) {
      // Long text: teeth, a plain warp, one row of small triangles.
      if (u < 3) return u == 1 ? (v ~/ 2).isEven ? 4 : 3 : 3;
      if (u < 5) return 5;
      if (u < 12) return _tri(u - 5, v, 7, 4, 3);
      if (u < 14) return 5;
      return 3;
    }
    if (u < 2) return 3;
    if (u < 5) return (v ~/ 3).isEven == (u != 3) ? 4 : 3; // horse teeth
    if (u < 7) return 5;
    if (u >= 30) return 3;
    if (u >= 27) return (v ~/ 3).isEven == (u != 28) ? 4 : 3;
    if (u >= 25) return 5;
    // The tree: stepped lozenges, one in another.
    final x = (u - 15.5).abs(), y = ((v % 36) - 17.5).abs();
    final d = x + (y / 2).floorToDouble() * 1.0;
    if (d < 1.6) return 4;
    if (d < 3.6) return 3;
    if (d < 5.6) return 5;
    if (d < 6.6) return 4;
    if (d < 9.0) return 2;
    // Between them, stepped triangles face in from both edges.
    final z = (((v + 18) % 36) - 17.5).abs(), e = 9.4 - x;
    if (e >= 0 && z / 2 + e < 5.4) return z / 2 + e < 2.2 ? 5 : z / 2 + e < 3.8 ? 4 : 6;
    return 3;
  }

  int _tri(int u, int v, int w, int a, int b) {
    final p = v % 12, up = (v ~/ 12).isEven;
    final k = (up ? p : 11 - p) / 12 * w / 2 + .4;
    return (u - (w - 1) / 2).abs() < k ? a : b;
  }

  @override
  void paint(Canvas c, Frame f, Palette m) {
    final w = f.w, h = f.h, wide = _band(f), end = h - _fringe(f);
    c.save();
    if (!f.rtl) {
      c.translate(w, 0);
      c.scale(-1, 1);
    }
    // Sand behind the hanging cloth.
    final back = Rect.fromLTRB(0, end - 10, w, h);
    c.drawRect(back, line(back, [m[7].down(.4), m[7].down(.08), m[7]], stops: const [0, .4, 1]));
    Tex.grain(c, back, .3);
    final nx = (w / cw).ceil() + 1, ny = (end / ch).ceil() + 1;
    final n = nx * ny, xf = Float32List(n * 4), src = Float32List(n * 4), col = Int32List(n);
    final rng = Random(12), wool = Noise(5);
    final base = [for (var i = 0; i < 8; i++) m[i]];
    const s = cw / 16;
    var k = 0;
    final lead = f.load == 2 ? 2 : 4;
    for (var j = 0; j < ny; j++) {
      for (var i = 0; i < nx; i++, k++) {
        // Warps never lie quite straight.
        final x = i * cw + (wool(i * .4, j * .05) - .5) * .8, y = j * ch - (i.isOdd ? ch / 2 : 0);
        xf[k * 4] = s * 1.12;
        xf[k * 4 + 1] = 0;
        xf[k * 4 + 2] = x;
        xf[k * 4 + 3] = y;
        final u = i - lead, far = nx - 2 - i;
        Color t;
        var o = (i + j).isEven ? 0.0 : 16.0;
        if (u >= 0 && u < wide) {
          t = base[_motif(u, j, wide)];
        } else if (u == -1 || u == wide || u == wide + 1) {
          t = base[u == wide + 1 ? 5 : 3];
        } else if (far >= 3 && far < 9 && f.load < 2) {
          t = base[far == 3 || far == 8 ? 3 : far == 4 || far == 7 ? 5 : (j ~/ 2).isEven == (far == 5) ? 4 : 3];
        } else {
          t = mix(base[0], base[1], wool(i * .16, j * .02) * 1.3 - .1);
          if (!m.dark) o += 32;
        }
        src[k * 4] = o;
        src[k * 4 + 1] = 0;
        src[k * 4 + 2] = o + 16;
        src[k * 4 + 3] = 20;
        final v = rng.nextDouble();
        col[k] = (v > .5 ? t.up((v - .5) * .14) : t.down((.5 - v) * .22)).toARGB32();
      }
    }
    c.save();
    c.clipRect(Rect.fromLTRB(0, 0, w, end));
    c.drawRect(Rect.fromLTRB(0, 0, w, end), fill(m[1].down(m.dark ? .35 : .12)));
    c.drawRawAtlas(yarn, xf, src, col, BlendMode.modulate, null, Paint()..filterQuality = FilterQuality.low);
    // Folds, as it hangs.
    for (final (x, wd, deep) in const [(96.0, 60.0, .16), (206.0, 84.0, .1), (320.0, 70.0, .15)]) {
      final a = m.dark ? deep : deep * .6;
      final q = Rect.fromLTWH(x - wd / 2, 0, wd, end);
      c.drawRect(q, line(q, [Colors.black.at(0), Colors.black.at(a), Colors.white.at(a * .5), Colors.white.at(0)], from: Alignment.centerLeft, to: Alignment.centerRight, stops: const [0, .42, .62, 1]));
    }
    // The plain field is spun paler and calmer than the bands, all of it alike.
    c.drawRect(Rect.fromLTRB((lead + wide + 2) * cw, 0, (nx - 2 - (f.load < 2 ? 8 : -2)) * cw, end), fill(field(m).at(calm(m))));
    c.restore();
    _tassels(c, m, f, end, rng, wide, lead);
    c.restore();
    shade(c, f.s, Colors.black, m.dark ? .34 : .13, light: Offset(w * .45, h * .36), reach: .85);
  }

  void _tassels(Canvas c, Palette m, Frame f, double end, Random rng, int wide, int lead) {
    final len = f.story ? 74.0 : min(_fringe(f) - 6, 26.0);
    const step = 12.0;
    final n = (f.w / step).ceil();
    for (var i = 0; i < n; i++) {
      final x = i * step + 6, u = ((x / cw).floor() - lead);
      final k = u >= 0 && u < wide ? m[const [3, 5, 2, 4][i % 4]] : m[0];
      final l = len * rnd(rng, .86, 1.04), sway = rnd(rng, -2.5, 2.5);
      Offset at(double t) => Offset(x + sway * t * t, end - 1 + l * t);
      final body = Path()
        ..moveTo(x - 2.6, end - 1)
        ..quadraticBezierTo(at(.5).dx - 2.4, at(.5).dy, at(1).dx - 2, at(1).dy)
        ..lineTo(at(1).dx + 2, at(1).dy)
        ..quadraticBezierTo(at(.5).dx + 2.4, at(.5).dy, x + 2.6, end - 1)
        ..close();
      c.drawPath(body.shift(const Offset(3, 4)), stroke(Colors.black.at(.12), 3));
      c.drawPath(body.shift(const Offset(2, 3)), fill(Colors.black.at(.3)));
      c.drawPath(body, span(Offset(x - 2.6, 0), Offset(x + 2.6, 0), [k.down(.35), k.up(.12), k.down(.25)]));
      for (var t = .02; t < .97; t += 3.2 / l) {
        c.drawLine(at(t) + const Offset(-2.3, 1.4), at(t) + const Offset(2.3, -1.2), stroke(k.down(.42).at(.8), .55));
        c.drawLine(at(t) + const Offset(-1.8, 2.4), at(t) + const Offset(1.9, .2), stroke(k.up(.3).at(.5), .45));
      }
      for (var j = 0; j < 7; j++) {
        c.drawLine(at(.98) + Offset(j * .6 - 1.8, 0), at(1) + Offset(j * 1.1 - 3.3, rnd(rng, 3, 7)), stroke(k.up(j.isEven ? .1 : -.0), .5));
      }
    }
    final rib = Rect.fromLTWH(0, end - 3.4, f.w, 3.8);
    c.drawRect(rib, line(rib, [m[3].up(.1), m[3], m[3].down(.3)]));
  }

  @override
  void mark(Canvas c, Size s, Palette m) {
    final o = s.center(Offset.zero), r = s.width * .5;
    final p = Path()..addPolygon([o + Offset(0, -r), o + Offset(r, 0), o + Offset(0, r), o + Offset(-r, 0)], true);
    c.drawPath(p, fill(m.dark ? m[3].at(.55) : m[4]));
    c.drawPath(p, stroke(m.brass, .8));
  }

  @override
  void divider(Canvas c, Size s, Palette m) {
    for (var i = 0; i < 6; i++) {
      final o = Offset(4 + i * 9.0, s.height / 2), r = i.isEven ? 4.0 : 2.4;
      c.drawPath(Path()..addPolygon([o + Offset(0, -r), o + Offset(r, 0), o + Offset(0, r), o + Offset(-r, 0)], true), fill(i.isEven ? m.brass : m.quiet.at(.8)));
    }
  }
}
