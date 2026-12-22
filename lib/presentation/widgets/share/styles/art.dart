import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'kit.dart';
import 'palette.dart';

part 'light.dart';
part 'geometry.dart';
part 'iznik.dart';
part 'crown.dart';
part 'mashrabiya.dart';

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
    this.long = false,
    this.ai = false,
    this.crop = false,
    this.head = 0,
    this.storyRange = false,
    this.pattern = LatticePattern.honeycomb,
  });
  final Design d;
  final Palette m;
  final bool rtl, long, ai, crop, storyRange;
  final double head;
  final LatticePattern pattern;
  @override
  void paint(Canvas c, Size s) {
    if (d == Design.mashrabiya) {
      CastLight.paint(this, c, s);
      return;
    }
    final r = Offset.zero & s;
    c.save();
    c.clipRect(r);
    if (!rtl && d == Design.dome) {
      c.translate(360, 0);
      c.scale(-1, 1);
    }
    if (d != Design.ebru) {
      c.drawRect(r, grad(r, [m.edge, m.base, m.base, m.edge]));
    }
    haze(
      c,
      Offset(180, s.height * .42),
      255,
      s.height * .7,
      m.light,
      m.dark ? 0.035 : .5,
    );
    if (!rtl && d != Design.dome) {
      c.translate(360, 0);
      c.scale(-1, 1);
    }
    switch (d) {
      case Design.sprigs:
      case Design.garland:
        night(c, s);
      case Design.tiles:
      case Design.plaster:
        wall(c, s);
      case Design.ebru:
        paper(c, s);
      case Design.iznik:
        tileFlowers(c, s);
      case Design.dome:
        crown(c);
      case Design.mashrabiya:
        break; // Already painted with its own light and shade.
    }
    c.restore();
  }

  @override
  bool shouldRepaint(Scene old) =>
      old.d != d ||
      old.pattern != pattern ||
      old.m != m ||
      old.rtl != rtl ||
      old.long != long ||
      old.ai != ai ||
      old.crop != crop ||
      old.storyRange != storyRange ||
      old.head != head;
}

class Detail extends CustomPainter {
  Detail(this.d, this.m, {this.divider = false});
  final Design d;
  final Palette m;
  final bool divider;
  @override
  void paint(Canvas c, Size s) {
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
    if (divider && (d == Design.sprigs || d == Design.garland)) {
      rose(c, o, r, 0, m);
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
    }
    if (divider) c.drawCircle(o, 1.65, fill(g));
  }

  @override
  bool shouldRepaint(Detail old) =>
      old.d != d || old.m != m || old.divider != divider;
}
