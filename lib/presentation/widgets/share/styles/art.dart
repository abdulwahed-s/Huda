import 'dart:math';
import 'package:material_ui/material_ui.dart';
import 'blossom.dart';
import 'fit.dart';
import 'kit.dart';
import 'lanterns.dart';
import 'marble.dart';
import 'palette.dart';
import 'garden.dart';
import 'relief.dart';
import 'screen.dart';
import 'vault.dart';
import 'zellige.dart';

// Outer envelope of chords joining vertex j to j+k in a regular n-gon.
// Neighbouring chord intersections lie on the angular bisectors.
double ratio(int n, int k) => cos(pi * k / n) / cos(pi * (k - 1) / n);
Path star(Offset o, double r, int n, int k, {double turn = 0}) => poly([
  for (var j = 0; j < 2 * n; j++)
    polar(o, r * (j.isEven ? 1 : ratio(n, k)), turn + j * pi / n - pi / 2),
]);

Color mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;

extension Tint on Color {
  Color at(double a) => withValues(alpha: a.clamp(0, 1));
}

Path poly(List<Offset> v) => Path()..addPolygon(v, true);
Paint grad(
  Rect r,
  List<Color> colors, {
  Alignment from = Alignment.topLeft,
  Alignment to = Alignment.bottomRight,
}) => Paint()
  ..shader = LinearGradient(
    colors: colors,
    begin: from,
    end: to,
  ).createShader(r);
void haze(Canvas c, Offset o, double w, double h, Color color, double a) {
  c.save();
  c.translate(o.dx, o.dy);
  c.scale(1, h / w);
  glow(c, Offset.zero, w, color, a);
  c.restore();
}

void motif(
  Canvas c,
  Offset pos,
  double angle,
  double scale,
  void Function() draw,
) {
  c.save();
  c.translate(pos.dx, pos.dy);
  c.rotate(angle);
  c.scale(scale);
  draw();
  c.restore();
}

class Scene extends CustomPainter {
  Scene(
    this.d,
    this.m,
    this.rtl, {
    this.pattern = LatticePattern.honeycomb,
    this.fit = const Fit(),
  });
  final Fit fit;
  final Design d;
  final Palette m;
  final bool rtl;
  final LatticePattern pattern;
  @override
  void paint(Canvas c, Size s) {
    c.save();
    c.clipRect(Offset.zero & s);
    // The picture follows the reading side; the lit side of a carving does not.
    final turn = !rtl && (d == Design.sprigs || d == Design.iznik) || rtl == false && d == Design.mashrabiya;
    if (turn) {
      c.translate(s.width, 0);
      c.scale(-1, 1);
    }
    switch (d) {
      case Design.sprigs:
        Blossom(c, s, m, fit).paint();
      case Design.garland:
        Lanterns(c, s, m, fit).paint();
      case Design.tiles:
        Zellige(c, s, m, fit).paint();
      case Design.plaster:
        Relief(c, s, m, fit).paint();
      case Design.ebru:
        Marble(c, s, m, fit).paint();
      case Design.iznik:
        Garden(c, s, m, fit).paint();
      case Design.dome:
        Vault(c, s, m, fit).paint();
      case Design.mashrabiya:
        Screen(c, s, m, fit, pattern).paint();
      case Design.letter || Design.sadu || Design.paper || Design.asiri || Design.khayamiya:
        throw StateError('A craft paints its own page');
    }
    c.restore();
  }

  @override
  bool shouldRepaint(Scene old) =>
      old.d != d ||
      old.pattern != pattern ||
      old.m != m ||
      old.rtl != rtl ||
      old.fit.art != fit.art ||
      old.fit.tight != fit.tight;
}

class Detail extends CustomPainter {
  Detail(this.d, this.m, {this.divider = false});
  final Design d;
  final Palette m;
  final bool divider;
  @override
  void paint(Canvas c, Size s) {
    if (d.craft case final craft?) {
      divider ? craft.divider(c, s, m) : craft.mark(c, s, m);
      return;
    }
    final o = s.center(Offset.zero), r = s.shortestSide * .48;
    final g = m.gold;
    if (divider) {
      for (final sign in [-1, 1]) {
        c.drawLine(
          o + Offset(sign * 12, 0),
          o + Offset(sign * 40, 0),
          stroke(g.at(.66), .6),
        );
      }
    }
    if (divider && d == Design.garland) {
      final cup = [o + Offset(-r * .62, -r * .2), o + Offset(r * .62, -r * .2), o + Offset(r * .34, r * .55), o + Offset(0, r * .9), o + Offset(-r * .34, r * .55)];
      glow(c, o, r * 2, m.mat[4], .4);
      c.drawPath(poly(cup), fill(m.mat[4]));
      c.drawPath(poly(cup), stroke(m.mat[1], .7));
      c.drawPath(poly([o + Offset(0, -r * 1.0), o + Offset(r * .24, -r * .3), o + Offset(0, r * .05), o + Offset(-r * .24, -r * .3)]), fill(m.dark ? m.light : m.mat[3]));
      return;
    }
    if (divider && d == Design.sprigs) {
      for (var i = 0; i < 5; i++) {
        final p = polar(o, r * .56, i * 2 * pi / 5 - pi / 2);
        c.drawCircle(p, r * .44, fill(m.mat[2]));
        c.drawCircle(p, r * .44, stroke(m.mat[1].at(.8), .4));
      }
      c.drawCircle(o, r * .24, fill(m.mat[6]));
      return;
    }
    switch (d) {
      case Design.mashrabiya:
        for (final a in [0.0, 2.0]) {
          c.drawPath(
            poly([for (var i = 0; i < 4; i++) polar(o, r - a, pi * i / 2)]),
            stroke(g, a == 0 ? .9 : .45),
          );
        }
      case Design.tiles:
      case Design.plaster:
      case Design.dome:
        final dome = d == Design.dome;
        c.drawPath(star(o, r, dome ? 9 : 16, dome ? 2 : 5), stroke(g, .85));
        c.drawCircle(o, r * .65, stroke(g.at(.7), .45));
      case Design.ebru:
        for (var i = 0; i < 3; i++) {
          c.drawOval(
            Rect.fromCenter(
              center: o + Offset(i * .35, -i * .25),
              width: r * (1.78 + i * .09),
              height: r * (1.96 - i * .12),
            ),
            stroke(i == 1 ? m.glaze : g, .52),
          );
        }
      case Design.iznik:
        c.drawCircle(o, r * .8, stroke(m.glaze, 1.1));
        c.drawCircle(o, r * .68, stroke(g, .5));
        for (var i = 0; i < 5; i++) {
          c.drawCircle(
            polar(o, r * .92, i * pi * 2 / 5 - pi / 2),
            r * .083,
            fill(m.blush),
          );
        }
      case Design.sprigs:
      case Design.garland:
        glow(c, o, r * 1.25, g, .2);
        c.drawCircle(o, r * .79, stroke(g, .75));
        for (var i = 0; i < 5; i++) {
          final a = i * pi * 2 / 5 - pi / 2;
          if (d == Design.sprigs) {
            c.drawCircle(polar(o, r * .95, a), r * .058, fill(g));
          } else {
            c.drawArc(
              Rect.fromCircle(center: o, radius: r * .91),
              a - .42,
              .84,
              false,
              stroke(g, .7),
            );
          }
        }
      default:
        break;
    }
    if (divider) c.drawCircle(o, 1.65, fill(g));
  }

  @override
  bool shouldRepaint(Detail old) =>
      old.d != d || old.m != m || old.divider != divider;
}
