part of 'art.dart';

void rose(Canvas c, Offset o, double r, double a, Palette m) {
  final petal = m.dark ? mix(m.blush, m.light, .5) : mix(m.blush, m.light, .24);
  glow(c, o, r * 2.35, m.dark ? m.blush : m.gold, .27);
  for (var i = 0; i < 5; i++) {
    motif(c, o, a + i * 2 * pi / 5, r, () {
      final path = Path()
        ..moveTo(0, .06)
        ..cubicTo(-.17, -.1, -.68, -.71, -.28, -.94)
        ..quadraticBezierTo(-.12, -1.05, 0, -.96)
        ..cubicTo(.48, -1.1, .64, -.56, 0, .06);
      final p = grad(const Rect.fromLTRB(-.38, -1, .38, 0), [
        m.light.at(.94),
        petal.at(.88),
        m.blush.at(.86),
        m.gold.at(.75),
      ]);
      c.drawPath(path, p);
      c.drawPath(path, stroke(m.light.at(.44), .023));
      c.drawPath(
        Path()
          ..moveTo(0, 0)
          ..quadraticBezierTo(.14, -.4, .12, -.74),
        stroke(m.light.at(.54), .034),
      );
    });
  }
  glow(c, o, r * .49, m.light, .9);
  c.drawCircle(o, r * .135, fill(m.gold));
  for (var i = 0; i < 9; i++) {
    c.drawCircle(polar(o, r * .2, i * 2 * pi / 9), r * .035, fill(m.light));
  }
  c.drawCircle(o, r * .07, fill(m.light));
}

void spray(Canvas c, Palette m, Path path, int count, double radius, int seed) {
  final metric = path.computeMetrics().first;
  final rng = Random(seed);
  final stem = m.dark ? mix(m.gold, m.glaze, .44) : m.glaze;
  c.drawPath(path, stroke(stem.at(.72), .72));
  for (var i = 1; i < 32; i++) {
    final t = metric.getTangentForOffset(i * metric.length / 33)!;
    motif(
      c,
      t.position,
      -t.angle + (i.isEven ? 1 : -1) * (.5 + rng.nextDouble() * .77),
      radius * (.34 + rng.nextDouble() * .78),
      () {
        final p = Path()
          ..moveTo(0, 0)
          ..quadraticBezierTo(.4, -.41, 1, -.13)
          ..quadraticBezierTo(.58, .24, 0, 0);
        c.drawPath(
          p,
          grad(p.getBounds(), [stem.at(.78), m.glaze.at(.7), m.light.at(.63)]),
        );
        c.drawLine(
          Offset.zero,
          const Offset(.83, -.115),
          stroke(m.gold.at(.62), .034),
        );
      },
    );
  }
  for (var i = 0; i < count; i++) {
    final f = (i + .32) / (count - .36);
    final t = metric.getTangentForOffset(f * metric.length)!;
    final k = sin(f * pi);
    final v = polar(
      t.position,
      radius * (i.isEven ? 0.55 : .33),
      -t.angle + (i.isEven ? 1 : -1) * pi / 2,
    );
    c.drawLine(t.position, v, stroke(stem, .55));
    final r = radius * (.33 + .69 * k) * (i.isEven ? 1 : .66);
    rose(c, v, r, i * 2.37, m);
    if (i.isEven) {
      rose(
        c,
        polar(t.position, r * 1.08, -t.angle - 1.16),
        r * .36,
        i.toDouble(),
        m,
      );
    }
  }
}

extension LanternArt on Scene {
  void night(Canvas c, Size s) {
    final h = s.height, garland = d == Design.garland;
    final rect = Offset.zero & s;
    c.drawRect(
      rect,
      grad(
        rect,
        [m.edge, m.base, m.base, m.edge],
        from: Alignment.topCenter,
        to: Alignment.bottomCenter,
      ),
    );
    haze(
      c,
      Offset(331, h * .83),
      270,
      h * .56,
      m.dark ? m.deep : m.glaze,
      m.dark ? 0.72 : .17,
    );
    haze(c, Offset(10, h * .21), 223, h * .42, m.blush, m.dark ? 0.24 : .26);
    final lamp = Offset(
      garland
          ? 180
          : ai
          ? 210
          : 68,
      garland ? h * .51 : -8,
    );
    haze(
      c,
      lamp,
      garland ? 234 : 320,
      h * .72,
      m.dark ? m.blush : m.light,
      m.dark ? (garland ? 0.21 : .38) : .8,
    );
    if (garland) {
      for (final y in [h * .21, h * .79]) {
        haze(
          c,
          Offset(180, y),
          155,
          73,
          m.dark ? m.gold : m.light,
          m.dark ? 0.16 : .83,
        );
      }
    } else {
      glow(c, lamp, 148, m.gold, .42);
      glow(c, lamp, 77, m.light, ai ? .76 : .82);
    }
    final rng = Random(150);
    if (m.dark) {
      for (var i = 0; i < (ai ? 305 : 170); i++) {
        final p = Offset(rng.nextDouble() * 360, rng.nextDouble() * h);
        if (p.dx > 16 && p.dx < 344 && p.dy > 16 && p.dy < h - 15) continue;
        final r = .23 + rng.nextDouble() * .54;
        c.drawCircle(p, r, fill(m.light.at(.64)));
        if (i % 4 == 0) glow(c, p, 5, m.gold, .47);
      }
    }
    if (ai) {
      for (final top in [true, false]) {
        c.save();
        c.translate(top ? 360 : 0, top ? 0 : h);
        c.scale(top ? -1 : 1, top ? 1 : -1);
        final branch = Path()
          ..moveTo(-3, 144)
          ..cubicTo(17, 86, -21, 2, 54, 4)
          ..quadraticBezierTo(104, 3, 163, -1);
        spray(c, m, branch, 11, 10, top ? 4 : 19);
        spray(
          c,
          m,
          Path()
            ..moveTo(-5, 44)
            ..quadraticBezierTo(7, 16, 51, -4),
          5,
          8,
          9,
        );
        rose(c, const Offset(15, 15), 11.5, .3, m);
        c.restore();
      }
      return;
    }
    if (garland) {
      for (var i = 0; i < 2; i++) {
        c.save();
        if (i == 1) {
          c.translate(360, h);
          c.rotate(pi);
        }
        final y = h == 640
            ? 84.0
            : long
            ? 16.0
            : h == 360
            ? 15.0
            : 32.0;
        final x = long ? 11.0 : 22.0;
        final p = Path()
          ..moveTo(long ? 60 : 95, y)
          ..cubicTo(x, y + 6, x - 3, h * .24, x, h * .5)
          ..cubicTo(x + 2, h * .76, x, h - y - 12, long ? 60 : 95, h - y);
        spray(c, m, p, long ? 13 : 15, long ? 6.1 : 10, 8 + i);
        if (!long) {
          for (final dy in [y]) {
            glow(c, Offset(180, dy), 34, m.gold, .28);
            rose(c, Offset(180, dy), 7, 0, m);
          }
        }
        c.restore();
      }
    } else {
      for (var i = 0; i < 2; i++) {
        c.save();
        if (i == 1) {
          c.translate(360, h);
          c.rotate(pi);
          c.scale(.84);
        }
        if (long) c.scale(.52);
        if (crop) c.scale(.83);
        spray(
          c,
          m,
          Path()
            ..moveTo(-6, 142)
            ..cubicTo(33, 95, 4, 14, 149, 8),
          8,
          18,
          i + 9,
        );
        spray(
          c,
          m,
          Path()
            ..moveTo(-5, 46)
            ..quadraticBezierTo(39, 40, 71, -6),
          4,
          9,
          5 + i,
        );
        c.restore();
      }
    }
  }

  void paper(Canvas c, Size s) {
    final p = (Offset.zero & s).deflate(22);
    c.drawRect(p, fill(m.base));
    c.drawRect(p, grad(p, [m.edge.at(.73), m.base, m.base, m.edge.at(.65)]));
    c.drawRect(p, stroke(m.gold, 1.3));
    c.drawRect(p.deflate(3), stroke(m.gold, .54));
  }
}
