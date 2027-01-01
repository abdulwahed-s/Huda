// A letter: handmade paper that was folded and opened, with a garden flower
// pressed into the pulp and a drop of wax. Each paper keeps its own flower.
import '../palette.dart' show pressed;
import 'core.dart';
import 'flora.dart';

class Letter extends Art {
  const Letter();
  @override
  bool get start => true;


  @override
  bool get hushesItself => true;
  @override
  bool get footOnField => true;
  @override
  double calm(Palette m) => m.dark ? .4 : .38;
  @override
  Color field(Palette m) => m.dark ? m[1].down(.2) : m[1].up(.35);

  static const kinds = [Bloom.poppy, Bloom.nigella, Bloom.daisy, Bloom.jasmine, Bloom.rose, Bloom.lavender, Bloom.mimosa, Bloom.rose];

  // The spray: how far each stem leans, how long it is, how wide its flower.
  static const _stems = [(-1.22, 176.0, 21.0), (-.92, 136.0, 30.0), (-.58, 178.0, 25.0), (-.2, 136.0, 33.0), (.18, 178.0, 24.0), (.40, 98.0, 21.0), (-1.42, 104.0, 17.0), (-.62, 88.0, 21.0)];
  double _grown(Frame f) => switch (f.load) { 0 => f.square ? .5 : f.story ? 1.1 : .84, 1 => f.square ? .36 : f.story ? .85 : .52, _ => .6 };
  double _wide(Frame f) => .62 + .38 * min(1, _grown(f));
  bool _sprig(Frame f) => f.load == 2 && !f.story;
  double _root(Frame f) => f.h - (f.story ? 44 : 46);

  @override
  Room room(Frame f) {
    final top = f.story ? 100.0 : f.square || f.load == 2 ? 24.0 : 30.0;
    final side = f.load == 2 ? 34.0 : 40.0;
    final tip = _sprig(f) ? f.h - 60 : _root(f) - 175 * _grown(f) - 27 * _wide(f) - 6;
    // In a story the source stands over the flowers; elsewhere under them.
    final foot = f.story ? tip - 4 : f.h - 20.0, far = _sprig(f) ? 126.0 : 106.0;
    return Room(
      title: Rect.fromLTWH(side, top, 360 - side * 2, 28),
      text: Rect.fromLTRB(side, top + 31, 360 - side, f.story ? foot - 30 : tip),
      foot: Rect.fromLTRB(f.rtl && !f.story ? far : side, foot - 22, f.rtl || f.story ? 360 - side : 360 - far, foot),
      sit: f.load == 0 ? -.4 : 0,
    );
  }

  static final _n = Noise(12);

  @override
  void paint(Canvas c, Frame f, Palette m) {
    final r = Offset.zero & f.s, w = f.w, h = f.h;
    c.drawRect(r, line(r, [m[0].up(.12), m[0], m[0].down(.2)], from: Alignment.topLeft, to: Alignment.bottomRight));
    Tex.cloth(c, r, .16, scale: .5);
    // A deckle edge: thin, soft, uneven, never a zigzag.
    const inset = 11.0;
    final box = Rect.fromLTRB(inset, inset, w - inset, h - inset);
    double wob(double t) => (_n.one(t * .06) - .5) * 4.2 + (_n.one(t * .28 + 90) - .5) * 1.8 + (_n.one(t * .9 + 300) - .5) * .7;
    final edge = <Offset>[
      for (var x = box.left; x < box.right; x += 2) Offset(x, box.top + wob(x)),
      for (var y = box.top; y < box.bottom; y += 2) Offset(box.right + wob(y + 400), y),
      for (var x = box.right; x > box.left; x -= 2) Offset(x, box.bottom + wob(x + 900)),
      for (var y = box.bottom; y > box.top; y -= 2) Offset(box.left + wob(y + 1400), y),
    ];
    final paper = Path()..addPolygon(edge, true);
    for (var k = 6; k > 0; k--) {
      c.drawPath(paper.shift(Offset(k * .6, k * 1.2)), stroke(Colors.black.at(.042), k * 2.6));
    }
    c.drawPath(paper.shift(const Offset(.8, 1.8)), fill(Colors.black.at(.34)));
    c.drawPath(paper, line(box, [m[1].up(m.dark ? .05 : .28), m[1], mix(m[1], m[2], .34)], from: Alignment.topLeft, to: Alignment.bottomRight));
    c.save();
    c.clipPath(paper);
    // Pulp is never even: soft clouds, thicker at the rim.
    sheet(c, box, 60, (h / 6).round(), (x, y) {
      final v = _n.fbm(x * .03, y * .03, 4) - .5;
      return argb(v > 0 ? (m.dark ? m[2] : Colors.white) : m[2], v.abs() * (m.dark ? .8 : .9));
    });
    c.drawPath(paper, stroke(m[2].at(.28), 9));
    c.drawPath(paper, stroke(m[2].at(.34), 4));
    c.drawPath(paper, stroke(m[1].up(m.dark ? .26 : .8).at(.55), 1.2));
    Tex.grain(c, box, m.dark ? .5 : .42);
    // Fibres, and crumbs of petal and leaf caught in the pulp, away from the words.
    final words = room(f), clear = [words.title.inflate(4), words.text.inflate(6), words.foot.inflate(8)];
    bool free(Offset o) => clear.every((q) => !q.contains(o));
    final rng = Random(21);
    for (var i = 0; i < 64; i++) {
      final o = Offset(rnd(rng, 14, w - 14), rnd(rng, 14, h - 14)), a = rnd(rng, 0, pi), l = rnd(rng, 5, 16);
      final d = Offset(cos(a), sin(a)) * l, e = Offset(-d.dy, d.dx) * rnd(rng, -.5, .5);
      if (!free(o) || !free(o + d)) continue;
      c.drawPath(
        Path()
          ..moveTo(o.dx, o.dy)
          ..quadraticBezierTo(o.dx + d.dx / 2 + e.dx, o.dy + d.dy / 2 + e.dy, o.dx + d.dx, o.dy + d.dy),
        stroke((i % 3 == 0 ? m[2].down(.25) : i % 3 == 1 ? m[1].up(.5) : m[6]).at(m.dark ? .15 : .26), rnd(rng, .25, .55)),
      );
    }
    for (var i = 0; i < 26; i++) {
      final o = Offset(rnd(rng, 14, w - 14), h * (1 - .8 * pow(rng.nextDouble(), 1.6)));
      final turn = rnd(rng, 0, 6), size = rnd(rng, 1.4, 3.4);
      if (!free(o)) continue;
      put(c, o, turn, size, () => c.drawPath(Flora.leafPath(.4, 1.2), fill((i.isEven ? m[3] : m[6]).at(m.dark ? .3 : .34))));
    }
    // Where it was folded.
    for (final y in [h * .335, h * .668]) {
      final q = Rect.fromLTWH(0, y - 26, w, 52);
      c.drawRect(q, line(q, [m[2].down(.25).at(0), m[2].down(.25).at(m.dark ? .3 : .16), m[1].up(m.dark ? .2 : .9).at(m.dark ? .2 : .5), m[1].at(0)], stops: const [0, .492, .508, 1]));
    }
    c.restore();

    hush(c, this, f, m);
    // The flowers sweep up from the far corner.
    final kind = kinds[pressed.indexOf(m)];
    final flora = Flora(c, petal: m[3], deep: m[4], heart: m[5], leaf: m[6], dark: m.dark);
    c.save();
    if (f.rtl) {
      c.translate(w, 0);
      c.scale(-1, 1);
    }
    final thin = kind == Bloom.lavender || kind == Bloom.mimosa;
    if (_sprig(f)) {
      flora.spray(kind, Offset(w - 26, h - 22), .5, const [(-1.42, 72, 22), (-1.0, 32, 15), (-1.2, 54, 17)]);
    } else {
      final k = _grown(f), z = _wide(f) * (thin ? .8 : 1), root = Offset(w - 84, _root(f));
      flora.spray(kind, root, z, [
        // No flower hangs lower than the root: the source line is there.
        for (final (a, l, r) in _stems) (max(a, -acos(min(.95, (r * z + 1) / (l * k + 5)))), (l * k + 5) * (thin ? .86 : 1), r),
        if (thin) (-.02, 156 * k, 22),
      ]);
      seal(c, root + const Offset(1, 1), 14.5, m[7]);
    }
    c.restore();
    shade(c, f.s, Colors.black, m.dark ? .16 : .11, light: Offset(w * .35, h * .25), reach: .95);
  }

  /// Wax pressed with a five-petalled flower.
  static void seal(Canvas c, Offset o, double r, Color k) {
    final p = blob([for (var i = 0; i < 14; i++) polar(o, r * (1.02 + .05 * sin(i * 2.6) + .035 * cos(i * 4.7)), i * 2 * pi / 14)]);
    soft(c, o + const Offset(1.5, 3), r * 1.5, r * 1.45, Colors.black, .38, .45);
    c.drawPath(p, ball(o + Offset(-r * .4, -r * .5), r * 1.9, [k.up(.4), k, k.down(.38)], const [0, .5, 1]));
    c.drawPath(p, stroke(k.up(.4).at(.4), .6));
    c.drawArc(Rect.fromCircle(center: o, radius: r * .92), pi * 1.05, pi * .5, false, stroke(k.up(.7).at(.6), 1.1));
    c.drawCircle(o, r * .72, ball(o + Offset(r * .2, r * .3), r, [k.up(.08), k.down(.24)]));
    c.drawCircle(o + const Offset(.4, .5), r * .72, stroke(k.up(.42).at(.55), .5));
    for (var i = 0; i < 5; i++) {
      put(c, o, i * 2 * pi / 5, r * .56, () {
        final q = Path()
          ..moveTo(0, -.1)
          ..cubicTo(-.55, -.4, -.4, -1, 0, -.98)
          ..cubicTo(.4, -1, .55, -.4, 0, -.1);
        c.drawPath(q.shift(const Offset(.05, .1)), fill(k.down(.45).at(.6)));
        c.drawPath(q, span(const Offset(-.4, -.8), const Offset(.4, 0), [k.up(.4), k]));
      });
    }
  }

  @override
  void mark(Canvas c, Size s, Palette m) {
    final o = s.center(Offset.zero);
    c.drawCircle(o, s.width * .47, fill(m[7].at(m.dark ? .2 : .14)));
    c.drawCircle(o, s.width * .47, stroke(m.brass.at(.7), .6));
  }

  @override
  void divider(Canvas c, Size s, Palette m) {
    final y = s.height / 2;
    final p = Path()
      ..moveTo(0, y + 2)
      ..quadraticBezierTo(26, y - 4, 50, y);
    c.drawPath(p, stroke(m[6], .9));
    for (final (o, a) in along(p, 7, from: 5)) {
      for (final k in [-1, 1]) {
        put(c, o, a + pi / 2 + k * .8, 1, () => c.drawPath(Flora.leafPath(1.6, 6), fill(m[6])));
      }
    }
  }
}
