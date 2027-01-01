// Flowers pressed in paper: flat, a little see-through, with their veins.
import 'core.dart';

enum Bloom { daisy, nigella, jasmine, rose, poppy, lavender, mimosa, umbel }

class Flora {
  Flora(this.c, {required this.petal, required this.deep, required this.heart, required this.leaf, this.dark = false});
  final Canvas c;
  final Color petal, deep, heart, leaf;
  final bool dark;

  static Path leafPath(double w, double l) => Path()
    ..moveTo(0, 0)
    ..cubicTo(-w, -l * .3, -w * .9, -l * .7, 0, -l)
    ..cubicTo(w * .9, -l * .7, w, -l * .3, 0, 0)
    ..close();

  /// Stems from one point: (lean, length, flower size).
  void spray(Bloom b, Offset root, double k, List<(double, double, double)> stems) {
    final r = Random(b.index + 7);
    final heads = <(Offset, double, double)>[];
    for (final (i, (a, l, s)) in stems.indexed) {
      final bow = rnd(r, -.5, .5);
      final top = root + Offset(sin(a), -cos(a)) * l;
      final mid = root + Offset(sin(a * .45), -cos(a * .45)) * l * .55 + Offset(bow * 40, 0);
      final p = Path()
        ..moveTo(root.dx, root.dy)
        ..quadraticBezierTo(mid.dx, mid.dy, top.dx, top.dy);
      final wide = 1.5 * k + .3;
      c.drawPath(p.shift(const Offset(.7, 1.1)), stroke(Colors.black.at(.14), wide + .2));
      c.drawPath(p, stroke(leaf.down(.14), wide));
      c.drawPath(p, stroke(leaf.up(.3).at(.7), wide * .35));
      final pts = along(p, 12 * k + 2, from: 18);
      for (var j = 0; j < pts.length - 1; j++) {
        final (o, t) = pts[j];
        green(b, o, t + pi / 2, j.isEven ? 1 : -1, (17 - j * .6).clamp(7, 17) * k, r);
      }
      heads.add((top, s * k, a + rnd(r, -.2, .2)));
      if (i.isEven && l > 60 && b != Bloom.lavender) {
        // a bud on its own short stalk
        final (o, t) = pts[pts.length ~/ 2];
        final e = o + Offset(sin(t + pi / 2 - .7 * (i % 4 == 0 ? 1 : -1)), -cos(t + pi / 2 - .7 * (i % 4 == 0 ? 1 : -1))) * 22 * k;
        c.drawPath(
          Path()
            ..moveTo(o.dx, o.dy)
            ..quadraticBezierTo((o.dx + e.dx) / 2 + 3, (o.dy + e.dy) / 2, e.dx, e.dy),
          stroke(leaf, .8),
        );
        heads.add((e, s * k * .42, t));
      }
    }
    for (final (o, s, a) in heads) {
      bloom(b, o, s, a, r);
    }
  }

  void green(Bloom b, Offset o, double a, int side, double l, Random r) {
    switch (b) {
      case Bloom.daisy || Bloom.nigella || Bloom.umbel:
        // Feathery leaves.
        final q = Path();
        for (var i = 0; i < 5; i++) {
          final t = a + side * (.35 + i * .22), n = l * (1.1 - i * .12);
          q.moveTo(o.dx, o.dy);
          q.quadraticBezierTo(o.dx + sin(t - side * .2) * n * .6, o.dy - cos(t - side * .2) * n * .6, o.dx + sin(t) * n, o.dy - cos(t) * n);
        }
        c.drawPath(q.shift(const Offset(.5, .7)), stroke(Colors.black.at(.08), .8));
        c.drawPath(q, stroke(leaf.at(.92), .75));
      default:
        put(c, o, a + side * .9, 1, () {
          final p = leafPath(l * .3, l * 1.25);
          c.drawPath(p.shift(const Offset(.5, .8)), fill(Colors.black.at(.1)));
          c.drawPath(p, span(Offset(-l * .3, 0), Offset(l * .3, 0), [leaf.up(.18).at(.92), leaf.down(.1).at(.92)]));
          c.drawLine(Offset.zero, Offset(0, -l * 1.15), stroke(leaf.up(.45).at(.6), .4));
        });
    }
  }

  void _petals(int n, double s, double a, Path Function(int i) shape, {double see = .9, int veins = 3, double from = .15, double spread = .1}) {
    for (var i = 0; i < n; i++) {
      c.save();
      c.rotate(a + i * 2 * pi / n);
      final p = shape(i);
      c.drawPath(p.shift(Offset(s * .03, s * .05)), fill(Colors.black.at(dark ? .25 : .09)));
      c.drawPath(p, ball(Offset.zero, s, [deep.at(see), mix(deep, petal, .7).at(see), petal.at(see), petal.up(.2).at(see)], const [0, .35, .8, 1]));
      for (var v = 0; v < veins; v++) {
        final x = (v - (veins - 1) / 2) * spread * s;
        c.drawLine(Offset(x * .4, -s * from), Offset(x, -s * .84), stroke(mix(deep, petal, .25).down(.12).at(.4), s * .014 + .1));
      }
      c.drawPath(p, stroke(mix(deep, petal, .4).down(.08).at(.4), .3));
      c.restore();
    }
  }

  void bloom(Bloom b, Offset o, double s, double a, Random r) {
    c.save();
    c.translate(o.dx, o.dy);
    switch (b) {
      case Bloom.daisy:
        final n = s < 9 ? 9 : 15;
        _petals(n, s, a, (i) => leafPath(s * .13, s * rnd(r, .9, 1.03)), veins: 2, spread: .07, from: .3);
        c.drawCircle(Offset(0, s * .02), s * .33, fill(heart.down(.35).at(.35)));
        c.drawCircle(Offset.zero, s * .31, ball(Offset(-s * .1, -s * .1), s * .5, [heart.up(.35), heart, heart.down(.3)]));
        for (var i = 0; i < 26; i++) {
          final q = polar(Offset.zero, s * .28 * sqrt(i / 26), i * 2.4);
          c.drawCircle(q, s * .028, fill(i % 3 == 0 ? heart.down(.3) : heart.up(.5)));
        }
      case Bloom.nigella:
        // A lace of thin leaves behind five petals.
        for (var i = 0; i < 15; i++) {
          final t = i * 2 * pi / 15 + .1, e = polar(Offset.zero, s * 1.22, t);
          c.drawLine(Offset.zero, e, stroke(leaf.at(.75), .5));
          for (final k in [-.35, .35]) {
            c.drawLine(polar(Offset.zero, s * .85, t), polar(Offset.zero, s * 1.16, t + k * .5), stroke(leaf.at(.65), .4));
          }
        }
        _petals(5, s, a, (i) => leafPath(s * .42, s * .98), veins: 5, spread: .13);
        for (var i = 0; i < 18; i++) {
          final t = i * 2 * pi / 18;
          c.drawLine(Offset.zero, polar(Offset.zero, s * .42, t), stroke(heart.at(.8), .45));
          c.drawCircle(polar(Offset.zero, s * .43, t), s * .032, fill(heart));
        }
        for (var i = 0; i < 5; i++) {
          c.drawLine(Offset.zero, polar(Offset.zero, s * .26, a + i * 2 * pi / 5), stroke(leaf.up(.2), s * .06));
        }
        c.drawCircle(Offset.zero, s * .12, fill(leaf));
      case Bloom.jasmine:
        _petals(5, s, a, (i) => leafPath(s * .3, s * rnd(r, .95, 1.03)), veins: 1, see: .95);
        c.drawCircle(Offset.zero, s * .13, fill(heart));
        c.drawCircle(Offset.zero, s * .06, fill(heart.up(.5)));
      case Bloom.rose:
        Path q(double k) => Path()
          ..moveTo(0, 0)
          ..cubicTo(-s * .62 * k, -s * .3, -s * .68 * k, -s * .95, -s * .12, -s * .98)
          ..quadraticBezierTo(0, -s * .86, s * .12, -s * .98)
          ..cubicTo(s * .68 * k, -s * .95, s * .62 * k, -s * .3, 0, 0);
        _petals(5, s, a, (i) => q(rnd(r, .92, 1.05)), veins: 5, spread: .16, see: .88);
        for (var i = 0; i < 24; i++) {
          final t = i * 2.4, d = s * rnd(r, .16, .34);
          c.drawLine(Offset.zero, polar(Offset.zero, d, t), stroke(heart.down(.1).at(.8), .35));
          c.drawCircle(polar(Offset.zero, d, t), s * .034, fill(heart.down(i.isEven ? .1 : .3)));
        }
        c.drawCircle(Offset.zero, s * .1, fill(heart.up(.2)));
      case Bloom.poppy:
        Path q(double k) => blob([Offset(0, s * .04), Offset(-s * .52 * k, -s * .34), Offset(-s * .6 * k, -s * .82), Offset(-s * .2, -s * 1.0), Offset(s * .1, -s * .93), Offset(s * .52 * k, -s * .9), Offset(s * .56 * k, -s * .36)]);
        _petals(4, s, a, (i) => q(rnd(r, 1, 1.15)), veins: 7, spread: .15, see: .86);
        for (var i = 0; i < 4; i++) {
          soft(c, polar(Offset.zero, s * .26, a + i * pi / 2 - pi / 2), s * .2, s * .2, heart, .8);
        }
        for (var i = 0; i < 28; i++) {
          c.drawCircle(polar(Offset.zero, s * rnd(r, .15, .33), i * 2.4), s * .026, fill(heart));
        }
        c.drawCircle(Offset.zero, s * .12, fill(leaf.down(.1)));
      case Bloom.lavender:
        c.rotate(a);
        for (var j = 0; j < 11; j++) {
          for (final k in [-1.0, 1.0, 0.0]) {
            final y = s * 1.1 - j * s * .3, z = s * .26 * (1.1 - j * .055);
            put(c, Offset(k * z * .5, y), k * .75, 1, () {
              final p = leafPath(z * .42, z * 1.5);
              c.drawPath(p, span(Offset.zero, Offset(0, -z * 1.5), [deep.at(.95), petal.at(.92)]));
              c.drawPath(p, stroke(deep.down(.2).at(.4), .25));
            });
          }
        }
      case Bloom.mimosa:
        for (var j = 0; j < 9; j++) {
          final q = Offset(sin(a) * j * s * .34, -cos(a) * j * s * .34) + Offset(cos(a), sin(a)) * (j.isEven ? 1 : -1) * s * .24 - Offset(sin(a), -cos(a)) * s * 1.2;
          final z = s * .24 * (1.1 - j * .05);
          c.drawCircle(q + Offset(z * .1, z * .16), z, fill(Colors.black.at(.12)));
          c.drawCircle(q, z, ball(q + Offset(-z * .3, -z * .3), z * 1.5, [petal.up(.3), petal, deep]));
          for (var i = 0; i < 12; i++) {
            c.drawCircle(polar(q, z * rnd(r, .3, 1.08), i * 2.4), z * .09, fill(i.isEven ? petal.up(.45) : deep.at(.8)));
          }
        }
      case Bloom.umbel:
        c.rotate(a);
        for (var i = 0; i < 11; i++) {
          final t = (i - 5) * .24, e = Offset(sin(t) * s * 1.25, -cos(t) * s * 1.05 + s * .8);
          c.drawLine(Offset(0, s * .8), e, stroke(leaf.at(.9), .5));
          for (var j = 0; j < 9; j++) {
            final q = e + polar(Offset.zero, s * .17 * sqrt(j / 5), j * 2.4);
            for (var k = 0; k < 5; k++) {
              c.drawCircle(polar(q, s * .045, k * 2 * pi / 5), s * .034, fill(j % 3 == 0 ? petal.up(.3) : petal));
            }
            c.drawCircle(q, s * .02, fill(heart));
          }
        }
    }
    c.restore();
  }

  /// Linen thread that holds the stems.
  void thread(Offset o, Color k) {
    for (var i = 0; i < 4; i++) {
      c.drawLine(o + Offset(-5, i * 1.3 - 6), o + Offset(5, i * 1.3 - 7), stroke(k.up(.3), .8));
    }
  }
}
