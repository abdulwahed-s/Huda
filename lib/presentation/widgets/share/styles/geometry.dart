part of 'art.dart';

// Outer envelope of chords joining vertex j to j+k in a regular n-gon.
// Neighbouring chord intersections lie on the angular bisectors.
double ratio(int n, int k) => cos(pi * k / n) / cos(pi * (k - 1) / n);
Path star(Offset o, double r, int n, int k, {double turn = 0}) => poly([
  for (var j = 0; j < 2 * n; j++)
    polar(o, r * (j.isEven ? 1 : ratio(n, k)), turn + j * pi / n - pi / 2),
]);

extension Cutwork on Scene {
  void rosette(Canvas c, Offset o, double r, bool relief) {
    const step = pi / 8;
    final edge = relief ? m.brass : m.light, a = relief ? m.gold : m.glaze;
    final core = star(o, r * .62, 16, 6);
    for (var j = 0; j < 16; j++) {
      final t = j * step;
      Offset p(double f, double u) => polar(o, r * f, t + u * step);
      final cell = poly([p(.62, 0), p(.78, -.5), p(1, 0), p(.78, .5)]);
      c.drawPath(cell, fill((j.isEven ? a : m.gold).at(relief ? 0.24 : .92)));
      c.drawPath(cell, stroke(edge.at(relief ? 0.7 : .85), .44));
    }
    c.drawPath(core, fill(relief ? m.base : m.deep));
    c.drawPath(core, stroke(m.gold, .81));
    c.drawPath(star(o, r * .41, 16, 5), stroke(edge.at(.74), .45));
    c.drawPath(star(o, r * .29, 16, 6), fill(m.gold.at(.8)));
  }

  void wall(Canvas c, Size s) {
    final h = s.height, relief = d == Design.plaster;
    const b = 21.0;
    final field = (Offset.zero & s).deflate(b);
    final glaze = grad(Offset.zero & s, [m.deep, m.glaze, m.deep, m.glaze]);
    if (!relief) c.drawRect(Offset.zero & s, glaze);
    for (var i = 0; i < 4; i++) {
      c.save();
      c.translate([0.0, 360.0, 360.0, 0.0][i], [0.0, 0.0, h, h][i]);
      c.rotate(i * pi / 2);
      final len = i.isEven ? 360.0 : h;
      final width = relief ? 14.0 : b;
      final n = ((len - 2 * width) / (relief ? 18 : 32)).round();
      final pitch = (len - 2 * width) / n;
      final y = width / 2;
      for (var j = 0; j < n; j++) {
        final x = width + j * pitch;
        if (relief) {
          // A staggered sebka, each rhombus sharing tips with its neighbours.
          for (var k = -1; k <= 1; k++) {
            final u = x + (k == 0 ? 0.5 : 0) * pitch;
            final v = y + k * 5.6;
            final p = poly([
              Offset(u - pitch / 2, v),
              Offset(u, v - 5.6),
              Offset(u + pitch / 2, v),
              Offset(u, v + 5.6),
            ]);
            c.drawPath(
              p.shift(const Offset(0, .8)),
              stroke(m.light.at(.57), .85),
            );
            c.drawPath(p, stroke(m.brass.at(.56), .58));
            if (k == 0) {
              c.drawPath(
                poly([
                  Offset(u - 4, v),
                  Offset(u, v - 2.5),
                  Offset(u + 4, v),
                  Offset(u, v + 2.5),
                ]),
                fill(m.gold.at(.47)),
              );
            }
          }
        } else {
          final cell = poly([
            Offset(x, y),
            Offset(x + pitch * .5, .7),
            Offset(x + pitch, y),
            Offset(x + pitch * .5, width - .7),
          ]);
          c.drawPath(cell, fill(j.isEven ? m.deep : m.glaze));
          c.drawPath(cell, stroke(m.light.at(.85), .86));
          for (final sy in [-1, 1]) {
            final p = poly([
              Offset(x + pitch * .21, y),
              Offset(x + pitch * .5, y + sy * y * .54),
              Offset(x + pitch * .79, y),
              Offset(x + pitch * .5, y + sy * y * .19),
            ]);
            c.drawPath(p, fill(j.isEven ? m.blush : m.deep));
          }
          c.drawLine(
            Offset(x, .6),
            Offset(x, width - .6),
            stroke(m.light.at(.7), .5),
          );
          c.drawPath(
            poly([
              Offset(x - 3, y),
              Offset(x, y - 3),
              Offset(x + 3, y),
              Offset(x, y + 3),
            ]),
            fill(m.gold),
          );
        }
      }
      c.restore();
    }
    if (!relief) {
      c.drawRect(field, grad(field, [m.edge, m.base, m.base, m.base, m.edge]));
      haze(
        c,
        Offset(190, h * .45),
        212,
        h * .61,
        m.light,
        m.dark ? 0.028 : .57,
      );
    }
    if (!relief && storyRange) {
      // Story reserves 250/400 output pixels for viewer controls. Carry
      // the Andalusian tile border into those margins, clear of the type.
      for (final bottom in [false, true]) {
        c.save();
        if (bottom) {
          c.translate(0, h);
          c.scale(1, -1);
        }
        final depth = bottom ? 100.0 : 65.0;
        c.clipRect(Rect.fromLTWH(b, b, 360 - 2 * b, depth));
        for (var row = 0; row <= 3; row++) {
          for (var i = -1; i <= 10; i++) {
            final o = Offset(20 + 32.0 * i + (row.isOdd ? 16 : 0), b + 16.0 * row);
            final cell = star(o, 15, 8, 3);
            c.drawPath(cell, fill(m.glaze.at(.17 - .04 * row)));
            c.drawPath(cell, stroke(m.brass.at(.54 - .12 * row), .7));
          }
          if (!bottom && row == 2) break;
        }
        c.restore();
      }
    }
    for (final x in [0.0, 3.0]) {
      c.drawRect(
        field.deflate(x),
        stroke(x == 0 ? m.gold : m.brass, x == 0 ? 1.2 : .42),
      );
    }
    for (var i = 0; i < 4; i++) {
      c.save();
      c.translate([0.0, 360.0, 360.0, 0.0][i], [0.0, 0.0, h, h][i]);
      c.rotate(i * pi / 2);
      final radius = relief ? 29.0 : 24.0;
      final o = Offset(radius + 3, radius + 3);
      final panel = poly([
        Offset.zero,
        Offset(o.dx * 2 + 9, 0),
        Offset(o.dx * 2 + 9, b + 3),
        Offset(b + 3, o.dy * 2 + 9),
        Offset(0, o.dy * 2 + 9),
      ]);
      c.drawPath(panel, fill(relief ? m.edge : m.deep));
      c.drawPath(panel, stroke(m.gold, .86));
      rosette(c, o, relief ? 21 : radius * .91, relief);
      c.restore();
    }
    if (relief) {
      final x = long ? 68.0 : 92.0;
      final cart = poly([
        Offset(x - 11, head),
        Offset(x + 7, head - 18),
        Offset(353 - x, head - 18),
        Offset(371 - x, head),
        Offset(353 - x, head + 18),
        Offset(x + 7, head + 18),
      ]);
      c.drawPath(
        cart,
        grad(cart.getBounds(), [m.deep, mix(m.glaze, m.deep, .55), m.deep]),
      );
      c.drawPath(cart, stroke(m.gold, 1.4));
      for (final u in [x + 4, 356 - x]) {
        c.drawPath(star(Offset(u, head), 5, 16, 5), fill(m.gold));
      }
    }
  }
}
