// Paper garden: the Ottoman art of cut paper (kaatı). Sheets of coloured paper,
// each cut into tulips, cypress and leaves, stand one behind the other with
// real shade between them; the words are on the far, lit sheet.
import 'core.dart';

class Paper extends Art {
  const Paper();


  double _low(Frame f) => switch (f.load) { 0 => f.square ? 104 : 150, 1 => f.square ? 74 : 104, _ => 52 };
  double _tall(Frame f) => switch (f.load) { 0 => f.square ? 42 : 86, 1 => f.square ? 34 : 54, _ => 26 };

  /// In a story the garden stands on a higher sheet, with another in front.
  double _floor(Frame f) => f.h - (f.story ? 134 : 0);

  @override
  Room room(Frame f) {
    final top = f.story ? 98.0 : f.square || f.load == 2 ? 24.0 : 38.0;
    final side = f.load == 2 ? 28.0 : 42.0;
    return Room(
      title: Rect.fromLTWH(80, top, 200, 28),
      text: Rect.fromLTRB(side, top + 31, 360 - side, _floor(f) - _low(f) * .72 - _tall(f) - (f.load == 2 ? 9 : f.square ? 18 : 14)),
      foot: f.story ? Rect.fromLTWH(40, f.h - 153, 280, 22) : Rect.fromLTWH(24, f.h - 29, 312, 22),
      sit: -.1,
    );
  }

  @override
  Color footInk(Palette m) => m.dark ? m.brass : const Color(0xfffff0cf);
  @override
  Color footQuiet(Palette m) => m.dark ? m.quiet : const Color(0xfffff0cf);

  // Plain paper: a patch would show, so the sheet itself is deep enough.
  @override
  double calm(Palette m) => 0;

  static final _n = Noise(77);

  void _sheet(Canvas c, Frame f, Path p, Color k, Palette m, double lift, {List<Path> holes = const [], Color? behind}) {
    c.drawPath(p.shift(Offset(-1.2 * lift, 2.4 * lift)), Paint()
      ..color = (m.dark ? m[4].down(.5) : m[4].down(.35)).at(m.dark ? .5 : .34)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 2.6 * lift));
    c.drawPath(p.shift(const Offset(.35, .9)), fill(k.down(.3)));
    c.drawPath(p.shift(const Offset(-.35, -.55)), fill(k.up(m.dark ? .3 : .6)));
    c.drawPath(p, line(p.getBounds(), [k.up(.09), k, k.down(.06)]));
    for (final h in holes) {
      c.drawPath(h, fill((behind ?? k).down(.1)));
      c.drawPath(h.shift(const Offset(.5, .8)), fill(behind ?? k));
    }
  }

  static Path _leaf(double w, double l, double bend) => Path()
    ..moveTo(-w * .12, 0)
    ..cubicTo(-w, -l * .3, -w * .7 + bend * .5, -l * .75, bend, -l)
    ..cubicTo(w * .8 + bend * .3, -l * .66, w, -l * .28, w * .12, 0)
    ..close();

  static Matrix4 _at(Offset o, double a, double s, [double sx = 1]) => Matrix4.identity()
    ..translateByDouble(o.dx, o.dy, 0, 1)
    ..rotateZ(a)
    ..scaleByDouble(s * sx, s, 1, 1);

  void _add(Path to, Path p, Offset o, double a, double s, [double sx = 1]) => to.addPath(p, Offset.zero, matrix4: _at(o, a, s, sx).storage);

  /// A pointed tulip; its slits are cut right through.
  static final _tulip = Path()
    ..moveTo(0, 2)
    ..cubicTo(-7, 0, -8.5, -8, -5.6, -14)
    ..cubicTo(-5.6, -18, -7.5, -21, -8.4, -25)
    ..cubicTo(-5, -23, -3.4, -20, -2.4, -17.5)
    ..cubicTo(-2, -22, -1, -26, 0, -30)
    ..cubicTo(1, -26, 2, -22, 2.4, -17.5)
    ..cubicTo(3.4, -20, 5, -23, 8.4, -25)
    ..cubicTo(7.5, -21, 5.6, -18, 5.6, -14)
    ..cubicTo(8.5, -8, 7, 0, 0, 2)
    ..close();
  static final _tulipCut = Path()
    ..addPath(_slit(1.1, 11), const Offset(-3.4, -3))
    ..addPath(_slit(1.1, 11), const Offset(3.4, -3))
    ..addPath(_slit(1.2, 15), const Offset(0, -6));
  static Path _slit(double w, double l) => Path()
    ..moveTo(0, 0)
    ..quadraticBezierTo(-w, -l * .5, 0, -l)
    ..quadraticBezierTo(w, -l * .5, 0, 0)
    ..close();

  /// A carnation: a saw-edged fan on a cup.
  static final _pink = () {
    final p = Path()..moveTo(-2.6, 0);
    for (var i = 0; i <= 12; i++) {
      final a = -pi / 2 + (i - 6) * .19;
      final o = polar(const Offset(0, -2), 17 + (i.isEven ? 0 : 3), a);
      p.lineTo(o.dx, o.dy);
    }
    return p
      ..lineTo(2.6, 0)
      ..cubicTo(3, 5, 1.6, 8, 0, 9)
      ..cubicTo(-1.6, 8, -3, 5, -2.6, 0)
      ..close();
  }();
  static final _pinkCut = () {
    final p = Path();
    for (var i = -2; i <= 2; i++) {
      p.addPath(_slit(.9, 8), Offset.zero, matrix4: _at(Offset(i * 1.4, -4.5), i * .38, 1).storage);
    }
    return p;
  }();

  static final _five = () {
    final p = Path();
    for (var i = 0; i < 5; i++) {
      p.addPath(
        Path()
          ..moveTo(0, 0)
          ..cubicTo(-7, -4, -6, -12, 0, -10.5)
          ..cubicTo(6, -12, 7, -4, 0, 0)
          ..close(),
        Offset.zero,
        matrix4: _at(Offset.zero, i * 2 * pi / 5, 1).storage,
      );
    }
    return p;
  }();

  @override
  void paint(Canvas c, Frame f, Palette m) {
    final r = Offset.zero & f.s, w = f.w, h = f.h, low = _low(f), g = low / 150;
    c.save();
    if (f.rtl) {
      c.translate(w, 0);
      c.scale(-1, 1);
    }
    c.drawRect(r, line(r, [m[0], m[0].up(m.dark ? .05 : .2), m[0]]));
    soft(c, Offset(w * .46, h * .42), 260, h * .5, m[7], m.dark ? .24 : .8);
    Path ground(double y, int seed, double amp) {
      final p = Path();
      run(p, [for (var x = -20.0; x <= w + 20; x += 40) Offset(x, y + (_n.one(x * .011 + seed * 3.7) - .5) * amp)]);
      return p
        ..lineTo(w + 20, h + 20)
        ..lineTo(-20, h + 20)
        ..close();
    }

    double groundY(double y, int seed, double amp, double x) => y + (_n.one(x * .011 + seed * 3.7) - .5) * amp;
    final e0 = _floor(f);
    // Sheet 1: the far hill and its cypress trees.
    final far = ground(e0 - low * .72, 1, 34 * g);
    for (final (x, t, s) in [(300.0, 1.0, 1.0), (326.0, .74, .9), (272.0, .6, .8), (40.0, .52, .8), (62.0, .38, .7)]) {
      final y = groundY(e0 - low * .72, 1, 34 * g, x) + 5, tall = _tall(f) * t;
      far.addPath(
        Path()
          ..moveTo(-2, 0)
          ..lineTo(-2, -6)
          ..cubicTo(-13 * s, -tall * .12, -10 * s, -tall * .62, 0, -tall)
          ..cubicTo(10 * s, -tall * .62, 13 * s, -tall * .12, 2, -6)
          ..lineTo(2, 0)
          ..close(),
        Offset(x, y),
      );
    }
    _sheet(c, f, far, m[1], m, 1.3);
    // Slits in the cypress show the light behind.
    final slits = Path();
    for (final (x, t) in [(300.0, 1.0), (326.0, .74), (272.0, .6), (40.0, .52), (62.0, .38)]) {
      final y = groundY(e0 - low * .72, 1, 34 * g, x) + 5, tall = _tall(f) * t;
      for (var i = 0; i < (tall / 11).floor(); i++) {
        final v = .14 + i * 11 / tall;
        if (v > .82) break;
        slits.addPath(_slit(1.2, 9 * (1 - v * .4)), Offset.zero, matrix4: _at(Offset(x + (i.isEven ? 3.2 : -3.2) * (1 - v * .7), y - v * tall), i.isEven ? .35 : -.35, 1).storage);
      }
    }
    c.drawPath(slits, fill(m[0].up(m.dark ? .1 : .1).at(.9)));

    void bed(double y, int seed, double amp, Color k, Color back, double lift, List<(double, double, int)> plants, double size, int leaves) {
      final p = ground(y, seed, amp), blooms = <(Path, Path, Offset, double, double, Color)>[];
      final rng = Random(seed);
      for (var i = 0; i < leaves; i++) {
        // Spaced out, and clear of the flowers' own leaves: two blades cut from
        // one sheet melt together into odd shapes.
        final x = (i + rnd(rng, .2, .8)) / leaves * (w + 12) - 6;
        final blade = _leaf(rnd(rng, 2.6, 4.4), rnd(rng, 13, 27), rnd(rng, -7, 7));
        if (plants.any((q) => (q.$1 - x).abs() < 13 * size + 3)) continue;
        _add(p, blade, Offset(x, groundY(y, seed, amp, x) + 4), rnd(rng, -.35, .35), size);
      }
      for (final (x, tall, kind) in plants) {
        final o = Offset(x, groundY(y, seed, amp, x) + 4), lean = rnd(rng, -.13, .13), t = tall * size;
        final top = o + Offset(sin(lean) * t, -cos(lean) * t);
        p.addPath(
          Path()
            ..moveTo(o.dx - 1.2, o.dy)
            ..quadraticBezierTo(o.dx - 1 + lean * 12, o.dy - t * .5, top.dx - .8, top.dy)
            ..lineTo(top.dx + .8, top.dy)
            ..quadraticBezierTo(o.dx + 1.2 + lean * 12, o.dy - t * .5, o.dx + 1.4, o.dy)
            ..close(),
          Offset.zero,
        );
        for (final s in [-1.0, 1.0]) {
          _add(p, _leaf(3.4, t * rnd(rng, .5, .74), 7 * s), o, s * rnd(rng, .16, .34), 1);
        }
        final flower = kind == 0 ? (_tulip, _tulipCut) : kind == 1 ? (_pink, _pinkCut) : (_five, Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: 2.2)));
        blooms.add((flower.$1, flower.$2, top, lean, size * (kind == 2 ? 1.05 : .95), kind == 1 ? m[6] : m[5]));
      }
      _sheet(c, f, p, k, m, lift);
      for (final (a, b, o, turn, s, tone) in blooms) {
        final q = Path(), z = Path();
        _add(q, a, o, turn, s);
        _add(z, b, o, turn, s);
        _sheet(c, f, q, mix(tone, k, .06), m, .62, holes: [z], behind: tone.down(.32));
      }
    }

    bed(e0 - low * .5, 4, 26 * g, m[2], m[1], 1.5, f.load == 2
        ? const [(22, 34, 0), (330, 40, 1), (296, 26, 2), (66, 24, 2)]
        : const [(18, 62, 1), (52, 44, 2), (92, 34, 0), (238, 40, 2), (276, 58, 0), (316, 76, 1), (346, 50, 0)], f.load == 2 ? .62 : (.72 + .12 * g) * (f.square ? .84 : 1), 34);
    bed(e0 - low * .30, 7, 22 * g, m[3], m[2], 1.8, f.load == 2
        ? const [(44, 30, 0), (120, 22, 2), (268, 30, 0), (344, 34, 2)]
        : const [(30, 64, 0), (72, 52, 1), (128, 36, 2), (176, 30, 0), (222, 36, 1), (258, 48, 0), (304, 66, 2), (338, 74, 0)], f.load == 2 ? .7 : .86 + .14 * g, 40);
    // The nearest sheet: broad leaves only, dark and close.
    final near = ground(e0 - 34, 11, 12), rng = Random(2);
    for (var i = 0; i < 30; i++) {
      final x = i * 12.6 - 4, e = (x / w - .5).abs() * 2;
      _add(near, _leaf(rnd(rng, 5, 8), rnd(rng, 16, 26) + e * e * 34 * min(1, g), rnd(rng, -10, 10)), Offset(x, groundY(e0 - 34, 11, 12, x) + 6), rnd(rng, -.3, .3) + (x / w - .5) * -.5, f.load == 2 ? .7 : 1);
    }
    _sheet(c, f, near, m[4], m, 2.1);
    if (f.story) {
      // Below the mark: two more sheets, close to us.
      bed(h - 58, 13, 16, m[3], m[4], 2, const [(24, 44, 2), (66, 32, 0), (104, 42, 1), (150, 28, 2), (196, 38, 0), (240, 29, 1), (284, 41, 0), (328, 35, 2)], 1.05, 44);
      final last = ground(h - 20, 17, 14);
      for (var i = 0; i < 30; i++) {
        final x = i * 12.6 - 4;
        _add(last, _leaf(rnd(rng, 6, 9), rnd(rng, 20, 38), rnd(rng, -10, 10)), Offset(x, groundY(h - 20, 17, 14, x) + 6), rnd(rng, -.34, .34), 1);
      }
      _sheet(c, f, last, m[4].down(m.dark ? .2 : .25), m, 2.4);
    }

    // The nearest trees reach over us: two sheets of hanging leaves, deep at
    // the sides and thin above the title, so the words lie in a clearing.
    final z = f.story ? 1.75 : f.load == 2 || f.square ? .62 : f.load == 1 ? .8 : 1.0;
    void canopy(double mid, double side, int n, int seed, Color k, double lift, List<(double, double, int)> hung) {
      final rng = Random(seed);
      double low(double x) => mid * z + (side - mid) * z * pow((x / w - .5).abs() * 2, 3);
      final p = Path()..moveTo(-20, -20);
      for (var x = -20.0; x <= w + 20; x += 8) {
        p.lineTo(x, low(x) - 5 * z);
      }
      p
        ..lineTo(w + 20, -20)
        ..close();
      for (var i = 0; i < n; i++) {
        final x = -6 + (w + 12) * (i + rnd(rng, .2, .8)) / n, e = pow((x / w - .5).abs() * 2, 3);
        _add(p, _leaf(rnd(rng, 4.4, 6.4), rnd(rng, 12, 16) + 15 * e, rnd(rng, -6, 6)), Offset(x, low(x) - 7 * z), pi + rnd(rng, -.4, .4) + (x / w - .5) * .5, z);
      }
      final blooms = <Offset>[];
      for (final (x, drop, _) in hung) {
        // A flower on its thread of paper.
        final o = Offset(x, low(x) + drop * z);
        p.addRect(Rect.fromLTRB(x - .7, low(x) - 6, x + .7, o.dy));
        blooms.add(o);
      }
      _sheet(c, f, p, k, m, lift);
      for (final (i, o) in blooms.indexed) {
        final q = Path(), h = Path(), t = min(1.15, z) * (hung[i].$3 == 0 ? .82 : .64);
        _add(q, _five, o, i * 1.3, t);
        _add(h, Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: 2.2)), o, 0, t);
        _sheet(c, f, q, i.isEven ? m[5] : m[6], m, .7, holes: [h], behind: i.isEven ? m[6] : m[5]);
      }
    }

    canopy(3, 58, 34, 5, m[2], 1.5, const [(9, 34, 0), (352, 26, 0)]);
    canopy(-4, 34, 30, 8, m[3], 2, const [(24, 10, 0), (336, 8, 1)]);
    c.restore();
    Tex.grain(c, r, m.dark ? .12 : .13, scale: .34);
  }

  @override
  void mark(Canvas c, Size s, Palette m) {
    final o = s.center(Offset.zero);
    put(c, o, 0, s.width / 23, () => c.drawPath(_five, fill(m.dark ? m[2].at(.6) : m[1])));
  }

  @override
  void divider(Canvas c, Size s, Palette m) {
    final o = s.center(Offset.zero);
    put(c, o, 0, .52, () => c.drawPath(_five, fill(m.dark ? m[5] : m[5].computeLuminance() > .7 ? m[3] : m[5])));
    for (final k in [-1.0, 1.0]) {
      for (var i = 0; i < 2; i++) {
        put(c, o + Offset(k * (10 + i * 11), 1), k * pi / 2, .5, () => c.drawPath(_leaf(4.4, 19, 0), fill(m.dark ? m[2] : m[2])));
      }
    }
  }
}
