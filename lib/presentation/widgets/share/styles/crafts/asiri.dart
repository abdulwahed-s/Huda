// The Asiri wall (al-Qatt al-Asiri): the women of Asir paint the guest room.
// White gypsum above for the words; under the line, bands with names of their
// own: al-banat, al-balsanah, al-amshat, ar-rukun.
import 'core.dart';

class Asiri extends Art {
  const Asiri();


  /// The bands from the line down; each with its height.
  List<(int, double)> _bands(Frame f) => switch (f.load) {
    0 => f.square ? const [(0, 26), (1, 30), (2, 12), (4, 34)] : const [(0, 34), (3, 12), (1, 40), (2, 13), (4, 48)],
    1 => f.square ? const [(0, 20), (1, 26), (2, 10)] : const [(0, 28), (1, 34), (2, 11), (4, 32)],
    _ => const [(0, 15), (1, 20)],
  };
  double _foot(Frame f) => f.story ? 158 : 32;
  double _low(Frame f) => _bands(f).fold(_foot(f), (s, b) => s + b.$2);

  @override
  Room room(Frame f) {
    final top = f.story ? 98.0 : f.square || f.load == 2 ? 20.0 : 32.0, side = f.load == 2 ? 26.0 : 38.0;
    return Room(
      title: Rect.fromLTWH(60, top, 240, 28),
      text: Rect.fromLTRB(side, top + 30, 360 - side, f.h - _low(f) - (f.load == 0 && !f.square ? 44 : f.load < 2 ? 31 : f.story ? 20 : 10)),
      foot: Rect.fromLTWH(26, f.h - _foot(f) + (f.story ? 5 : 6), 308, 22),
      sit: f.load == 0 ? .1 : 0,
    );
  }

  @override
  Color footInk(Palette m) => m[7];
  @override
  Color footQuiet(Palette m) => m[7];

  static final _n = Noise(19);
  static Offset _hand(double x, double y) => Offset(x + (_n(x * .11, y * .11) - .5) * 1.7, y + (_n(x * .09 + 50, y * .13) - .5) * 1.7);

  /// A shape as a steady hand paints it, with the brush showing.
  void _blot(Canvas c, List<Offset> p, Color k) {
    final q = <Offset>[];
    for (var i = 0; i < p.length; i++) {
      final a = p[i], b = p[(i + 1) % p.length], n = max(1, ((b - a).distance / 5).round());
      for (var j = 0; j < n; j++) {
        final o = Offset.lerp(a, b, j / n)!;
        q.add(_hand(o.dx, o.dy));
      }
    }
    final path = Path()..addPolygon(q, true), b = path.getBounds();
    final v = _n(b.left * .3, b.top * .3);
    c.drawPath(path, span(b.topLeft, b.bottomLeft + Offset(b.width * .3, 0), [k.up(.10 * v), k, k.down(.10)]));
  }

  void _rule(Canvas c, double y, double w, double wide, Color k) => _blot(c, [Offset(-4, y - wide / 2), Offset(w + 4, y - wide / 2), Offset(w + 4, y + wide / 2), Offset(-4, y + wide / 2)], k);

  @override
  void paint(Canvas c, Frame f, Palette m) {
    final r = Offset.zero & f.s, w = f.w, h = f.h, line0 = h - _low(f);
    c.drawRect(r, line(r, [m[0].up(m.dark ? .06 : .3), m[0], m[0].down(.05)], from: Alignment.topLeft, to: Alignment.bottomRight));
    // Gypsum smoothed by hand: broad soft strokes of the palm.
    sheet(c, r, 72, (h / 5).round(), (x, y) {
      final a = _n.fbm(x * .02 + y * .006, y * .035 - x * .008, 4) - .5;
      return argb(a > 0 ? (m.dark ? m[0].up(.4) : Colors.white) : m[1], a.abs() * (m.dark ? .42 : a > 0 ? .8 : .2));
    });
    // Late sun lies across the wall from a high window.
    c.save();
    if (f.rtl) {
      c.translate(w, 0);
      c.scale(-1, 1);
    }
    final sun = Path()
      ..moveTo(w * .50, -10)
      ..lineTo(w * 1.1, -10)
      ..lineTo(w * 1.1, h * .30)
      ..lineTo(w * .30, h * .88)
      ..lineTo(w * .02, h * .88)
      ..lineTo(w * .02, h * .56)
      ..close();
    final beam = m.dark ? const Color(0xffffd9a0) : const Color(0xfffff6d8);
    for (var i = 0; i < 5; i++) {
      c.drawPath(sun, Paint()
        ..style = i == 0 ? PaintingStyle.fill : PaintingStyle.stroke
        ..strokeWidth = i * 7.0
        ..color = beam.at(i == 0 ? (m.dark ? .055 : .24) : (m.dark ? .010 : .045)));
    }
    c.restore();

    var y = line0;
    _rule(c, y, w, 3.4, m[1]);
    // The girls (al-banat): small trees that stand on the line, hand in hand.
    if (f.load < 2) _trees(c, m, y, w, f);
    for (final (kind, tall) in _bands(f)) {
      _band(c, m, kind, y, tall, w);
      y += tall;
      _rule(c, y, w, 2.6, m[1]);
    }
    // The skirting, one plain colour.
    final base = Rect.fromLTRB(0, y + 1, w, h);
    c.drawRect(base, line(base, [m[1].up(.05), m[1], m[1].down(.2)]));
    if (f.story) {
      // The bands go on under the mark, down to the floor.
      y += 34;
      _rule(c, y, w, 3.4, m[7]);
      for (final (kind, tall) in const [(3, 13.0), (1, 40.0), (2, 12.0)]) {
        _band(c, m, kind, y, tall, w);
        y += tall;
        _rule(c, y, w, 2.6, m[1]);
      }
      final floor = Rect.fromLTRB(0, y + 1, w, h);
      c.drawRect(floor, line(floor, [m[2], m[2].down(.2)]));
    }
    // Brush hairs and the grain of the wall over the paint.
    final rng = Random(3), q = Quads(700);
    for (var i = 0; i < 700; i++) {
      final a = Offset(rng.nextDouble() * w, line0 + rng.nextDouble() * (y - line0));
      if (room(f).foot.inflate(3).contains(a)) continue;
      q.bar(a, a + Offset(rnd(rng, 5, 22), rnd(rng, -.6, .6)), .45, .1, argb(i.isEven ? Colors.white : m[1], rnd(rng, .05, .16)));
    }
    q.draw(c);
    Tex.grain(c, r, .4);
    shade(c, f.s, m[1], m.dark ? .42 : .20, light: Offset(w * (f.rtl ? .34 : .66), h * .3), reach: .86);
  }

  void _trees(Canvas c, Palette m, double y, double w, Frame f) {
    const n = 9;
    final k = [m[2], m[4], m[5], m[6]], tall = f.square || f.load > 0 ? 15.0 : 24.0;
    for (var i = 0; i < n; i++) {
      final x = (i + .5) * w / n, up = tall * (i.isEven ? 1 : .66), half = w / n * .43;
      // A stepped foot, then a stem with rising branches.
      _blot(c, [Offset(x - half, y - 1), Offset(x, y - up * .62), Offset(x + half, y - 1)], k[i % 4]);
      _blot(c, [Offset(x - half * .5, y - 2), Offset(x, y - up * .36), Offset(x + half * .5, y - 2)], m[3]);
      for (var j = 0; j < 4; j++) {
        final by = y - up * (.66 + j * .17), l = up * (.30 - j * .055);
        final p = Path()
          ..moveTo(_hand(x - l, by - l * .8).dx, _hand(x - l, by - l * .8).dy)
          ..lineTo(x, by)
          ..lineTo(_hand(x + l, by - l * .8).dx, _hand(x + l, by - l * .8).dy);
        c.drawPath(p, stroke(j.isEven ? m.dark ? m[7] : m[1] : k[(i + 1) % 4], 1.7));
      }
      c.drawCircle(Offset(x, y - up * 1.34), 1.9, fill(m[2]));
    }
  }

  void _band(Canvas c, Palette m, int kind, double y, double t, double w) {
    final k = [m[2], m[3], m[4], m[5], m[6]];
    void field(Color a) => c.drawRect(Rect.fromLTWH(0, y, w, t), fill(a));
    switch (kind) {
      case 0: // ar-rukun: triangles nose to nose
        field(m[7]);
        final n = (w / (t * 1.06)).round(), s = w / n;
        for (var i = 0; i < n; i++) {
          final x = i * s, a = k[i % 5], b = k[(i + 2) % 5];
          _blot(c, [Offset(x + 1, y + t - 1.5), Offset(x + s / 2, y + 1.5), Offset(x + s - 1, y + t - 1.5)], a);
          _blot(c, [Offset(x + s * .27, y + t - 1.5), Offset(x + s / 2, y + t * .46), Offset(x + s * .73, y + t - 1.5)], m[7]);
          _blot(c, [Offset(x + s * .38, y + t - 1.5), Offset(x + s / 2, y + t * .68), Offset(x + s * .62, y + t - 1.5)], b);
          _blot(c, [Offset(x + s / 2 + 1.6, y + 1.5), Offset(x + s * 1.5 - 1.6, y + 1.5), Offset(x + s, y + t * .62)], m[1]);
          _blot(c, [Offset(x + s * .76, y + 1.5), Offset(x + s * 1.24, y + 1.5), Offset(x + s, y + t * .34)], b);
        }
      case 1: // al-balsanah: nets of lozenges, a seed in each
        field(m[2]);
        final n = (w / (t * .98)).round(), s = w / n, cy = y + t / 2;
        List<Offset> loz(double x, double z) => [Offset(x, cy - t / 2 * z), Offset(x + s / 2 * z, cy), Offset(x, cy + t / 2 * z), Offset(x - s / 2 * z, cy)];
        for (var i = 0; i <= n; i++) {
          for (final v in [-1.0, 1.0]) {
            _blot(c, [Offset(i * s - s * .36, cy + v * t / 2), Offset(i * s + s * .36, cy + v * t / 2), Offset(i * s, cy + v * t * .17)], i.isEven ? m[3] : m[7]);
          }
        }
        for (var i = 0; i < n; i++) {
          final x = (i + .5) * s, a = [m[4], m[5], m[6]][i % 3];
          _blot(c, loz(x, .98), m[1]);
          _blot(c, loz(x, .83), m[7]);
          _blot(c, loz(x, .66), a);
          _blot(c, loz(x, .42), m[3]);
          _blot(c, loz(x, .23), m[1]);
          for (var j = 0; j < 4; j++) {
            final o = polar(Offset(x, cy), min(s, t) * .272, j * pi / 2 + pi / 4);
            c.drawCircle(_hand(o.dx, o.dy), t * .034, fill(m[7]));
          }
        }
      case 2: // al-amshat: combs of short lines
        field(m[3]);
        for (var x = 1.0, i = 0; x < w; x += 4.6, i++) {
          final g = (i ~/ 6) % 5;
          _blot(c, [Offset(x, y + 1.6), Offset(x + 2.5, y + 1.6), Offset(x + 2.5, y + t - 1.6), Offset(x, y + t - 1.6)], g == 1 || g == 4 ? m[1] : k[g]);
        }
      case 3: // a row of dots between two thin rules
        field(m[5]);
        for (var x = 7.0, i = 0; x < w; x += 12, i++) {
          final o = _hand(x, y + t / 2);
          c.drawCircle(o, t * .27, fill(i.isEven ? m[7] : m[3]));
          c.drawCircle(o + const Offset(.2, .3), t * .1, fill(m[1]));
        }
      default: // tall stripes with a stepped peak in each
        field(m[4]);
        final n = (w / (t * .92)).round(), s = w / n;
        for (var i = 0; i < n; i++) {
          final x = (i + .5) * s, a = i.isEven ? m[2] : m[6];
          for (var j = 0; j < 4; j++) {
            final z = 1 - j * .24, half = s * .47 * z, top = y + t * (.10 + j * .19);
            _blot(c, [Offset(x - half, y + t - 1), Offset(x - half * .5, y + t * .5 + (top - y) * .4), Offset(x, top), Offset(x + half * .5, y + t * .5 + (top - y) * .4), Offset(x + half, y + t - 1)], [m[1], m[3], a, m[7]][j]);
          }
          _blot(c, [Offset(x + s / 2 - 4, y + 2), Offset(x + s / 2 + 4, y + 2), Offset(x + s / 2, y + t * .34)], m[7]);
        }
    }
  }

  @override
  void mark(Canvas c, Size s, Palette m) {
    final o = s.center(Offset.zero), r = s.width * .5;
    for (final (z, k) in [(1.0, m[2]), (.82, m[3]), (.7, m.dark ? m[1] : m[7])]) {
      c.drawPath(Path()..addPolygon([for (var i = 0; i < 4; i++) polar(o, r * z * 1.12, i * pi / 2)], true), fill(k));
    }
  }

  @override
  void divider(Canvas c, Size s, Palette m) {
    final o = s.center(Offset.zero), k = [m[4], m[5], m[2], m[6], m[4]];
    for (var i = -2; i <= 2; i++) {
      final x = o.dx + i * 12, z = i == 0 ? 5.6 : 4.2;
      _blot(c, [Offset(x, o.dy - z), Offset(x + z, o.dy), Offset(x, o.dy + z), Offset(x - z, o.dy)], k[i + 2]);
      c.drawCircle(Offset(x, o.dy), 1.3, fill(m[7]));
    }
  }
}
