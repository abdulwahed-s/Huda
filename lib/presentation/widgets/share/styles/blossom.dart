import 'dart:math';
import 'package:material_ui/material_ui.dart';
import 'craft.dart';
import 'fit.dart';
import 'palette.dart';

/// An almond bough in flower, the moon (or the early sun) behind it.
///
/// mat: bark, petal at its heart, petal, petal's tip, leaf, young leaf,
/// anthers, the disc in the sky.
class Blossom {
  Blossom(this.c, this.s, this.m, this.fit);
  final Canvas c;
  final Size s;
  final Palette m;
  final Fit fit;
  late final Color bark = m.mat[0], heart = m.mat[1], petal = m.mat[2], tip = m.mat[3], leaf = m.mat[4], young = m.mat[5], anther = m.mat[6], disc = m.mat[7];
  double get w => s.width;
  double get h => s.height;

  void paint() {
    _sky();
    final z = fit.art;
    c.save();
    if (fit.story) c.translate(0, 14);
    c.scale(z);
    _bough();
    c.restore();
    c.save();
    c.translate(w, h);
    c.rotate(pi);
    c.scale(z * (fit.story ? 1.05 : fit.tight ? .92 : .78));
    _spray();
    c.restore();
    // A few petals let go.
    final r = Random(12);
    for (final (x, y, k) in fit.tight ? const [(.965, .30, .5), (.03, .60, .45)] : fit.story ? const [(.90, .16, .9), (.07, .30, .7), (.95, .44, .6), (.07, .56, .8), (.30, .87, 1.0), (.14, .76, .8)] : const [(.93, .20, .8), (.055, .50, .7), (.95, .47, .55), (.15, .83, .85), (.045, .69, .5)]) {
      final turn = r.nextDouble() * 6;
      if (fit.free(Offset(w * x, h * y), s)) _loose(Offset(w * x, h * y), 8.5 * k, turn);
    }
    grain(c, s, Colors.black, Colors.white, a: .045, per: .012);
  }

  void _sky() {
    c.drawRect(Offset.zero & s, ramp(Offset(w * .1, 0), Offset(w * .75, h), [m.edge, lerp(m.edge, m.base, .7), m.base, lerp(m.base, m.glaze, m.dark ? .22 : .16)], const [0, .3, .62, 1]));
    final z = fit.art, o = Offset(74 * z, 74 * z + (fit.story ? 14 : 0)), r = 33.0 * z;
    c.drawCircle(o, r * 5.2, pool(o, r * 5.2, [disc.withValues(alpha: m.dark ? .34 : .75), disc.withValues(alpha: m.dark ? .10 : .28), disc.withValues(alpha: 0)], const [0, .36, 1]));
    c.drawCircle(o, r, pool(o + Offset(-r * .3, -r * .35), r * 1.5, [lerp(disc, Colors.white, .75), disc, lerp(disc, m.edge, m.dark ? .22 : .10)]));
    if (m.dark) {
      final q = Random(3);
      for (var i = 0; i < 5; i++) {
        final p = pol(o, r * .62 * q.nextDouble(), q.nextDouble() * 6.3), k = r * (.10 + .16 * q.nextDouble());
        c.drawOval(Rect.fromCenter(center: p, width: k * 2.4, height: k * 1.7), pool(p, k * 1.2, [lerp(disc, m.edge, .3).withValues(alpha: .4), disc.withValues(alpha: 0)]));
      }
      for (var i = 0; i < 70; i++) {
        final p = Offset(q.nextDouble() * w, q.nextDouble() * h);
        if (!fit.free(p, s)) continue;
        c.drawCircle(p, .25 + .5 * q.nextDouble(), fillOf(m.light, .2 + .4 * q.nextDouble()));
      }
    }
    // Flowers further off, out of focus.
    final q = Random(8);
    for (var i = 0; i < 16; i++) {
      final far = i < 11, p = far ? Offset(z * 220 * pow(q.nextDouble(), 1.2), z * 96 * pow(q.nextDouble(), 1.5)) : Offset(w - z * 90 * q.nextDouble(), h - z * 60 * q.nextDouble()), k = z * (9 + 10 * q.nextDouble());
      c.drawCircle(p, k, pool(p, k, [petal.withValues(alpha: m.dark ? .26 : .42), petal.withValues(alpha: m.dark ? .16 : .26), petal.withValues(alpha: 0)], const [0, .55, 1]));
    }
  }

  /// A living branch: thick to thin, its lit side towards the light.
  void _branch(Pts spine, double from, double to) {
    final n = spine.length, a = <Offset>[], b = <Offset>[], lit = <Offset>[];
    for (var i = 0; i < n; i++) {
      final v = spine[min(n - 1, i + 1)] - spine[max(0, i - 1)], u = Offset(v.dy, -v.dx) / max(1e-6, v.distance), t = i / (n - 1);
      final k = (from + (to - from) * pow(t, .8)) / 2 * (1 + .10 * sin(i * 1.9) + .06 * sin(i * 4.3));
      a.add(spine[i] + u * k);
      b.add(spine[i] - u * k);
      lit.add(spine[i] + u * k * .45);
    }
    final body = outline([...a, ...b.reversed]);
    c.drawPath(body, fillOf(bark));
    c.drawPath(outline([...a, ...lit.reversed]), fillOf(lerp(bark, m.dark ? disc : m.light, m.dark ? .34 : .42)));
    for (var i = 3; i < n - 2; i += 4) {
      c.drawLine(b[i], Offset.lerp(b[i], a[i], .5)!, lineOf(lerp(bark, Colors.black, .4), .5, .7));
    }
  }

  void _twig(Offset a, Offset k, Offset b, double from, double to) => _branch((Pen(a.dx, a.dy)..q(k.dx, k.dy, b.dx, b.dy, 12)).pts, from, to);

  static final _petal = (Pen(0, 0)..c(-.10, -.14, -.50, -.44, -.44, -.80)..c(-.40, -1.04, -.17, -1.08, -.03, -.97)..q(.01, -.95, .05, -.98)..c(.20, -1.08, .42, -1.00, .45, -.76)..c(.49, -.42, .12, -.12, 0, 0)).pts;
  static final _wide = (Pen(0, 0)..c(-.14, -.12, -.56, -.40, -.50, -.74)..c(-.46, -.98, -.20, -1.04, -.06, -.95)..q(-.01, -.91, .06, -.94)..c(.24, -1.00, .50, -.94, .50, -.70)..c(.52, -.38, .14, -.10, 0, 0)).pts;
  static final _narrow = (Pen(0, 0)..c(-.12, -.10, -.40, -.45, -.34, -.80)..c(-.28, -1.02, -.10, -1.05, 0, -.94)..c(.12, -1.04, .32, -.98, .36, -.76)..c(.40, -.42, .12, -.10, 0, 0)).pts;

  /// One open flower at [o]. [lean] tips it away along [to].
  void _flower(Offset o, double r, double turn, {double lean = 0, double to = 0, double shade = 0}) {
    // Some have just opened and are deep in colour, some are nearly spent.
    final age = (sin(o.dx * 1.7 + o.dy * .9) * .5 + .5), petal = lerp(lerp(this.petal, heart, .16), lerp(this.petal, this.tip, .62), age), tip = lerp(this.tip, this.petal, .34 * (1 - age));
    c.save();
    c.translate(o.dx, o.dy);
    c.rotate(to);
    c.scale(1 - lean, 1);
    c.rotate(turn - to);
    c.scale(r);
    c.drawPath(outlines([for (var i = 0; i < 5; i++) move(_wide, Offset.zero, turn: i * 2 * pi / 5)]).shift(const Offset(.07, .13)), fillOf(m.dark ? Colors.black : lerp(heart, bark, .6), m.dark ? .30 : .20));
    final deep = lerp(heart, bark, .18);
    for (final i in const [0, 2, 4, 1, 3]) {
      c.save();
      c.rotate(i * 2 * pi / 5 + .09 * sin(i * 7.0 + turn * 3));
      final size = 1 + .07 * sin(i * 5.0 + turn * 5);
      c.scale(size * (i == 1 ? -1 : 1), size);
      final p = outline((i + (turn * 10).round()).isEven ? _petal : _wide), k = shade + (i == 2 || i == 3 ? .10 : 0);
      c.drawPath(p, pool(Offset.zero, 1.06, [lerp(heart, bark, k), lerp(heart, petal, .62), lerp(petal, bark, k), lerp(tip, bark, k * .7)], const [0, .30, .62, 1]));
      // One half in the petal's own shade, and its veins.
      c.drawPath(outline((Pen(0, -.02)..c(.16, -.10, .60, -.40, .53, -.76)..c(.48, -1.02, .20, -1.06, .06, -.95)..q(.10, -.5, 0, -.02)).pts), fillOf(deep, .13));
      for (final v in const [-.26, -.09, .10, .27]) {
        c.drawPath((Path()..moveTo(v * .2, -.22)..quadraticBezierTo(v * .9, -.5, v * 1.15, -.78)), lineOf(deep, .018, .36));
      }
      c.drawPath(p, lineOf(lerp(tip, Colors.white, .5), .028, .75));
      c.restore();
    }
    c.drawCircle(Offset.zero, .27, pool(Offset.zero, .27, [heart, heart.withValues(alpha: 0)]));
    for (var i = 0; i < 13; i++) {
      final a = i * 2 * pi / 13 + .2, k = .30 + .13 * ((i * 5) % 4) / 3, p = pol(Offset.zero, k, a);
      c.drawLine(pol(Offset.zero, .06, a), p, lineOf(lerp(tip, heart, .25), .022));
      c.drawCircle(p + const Offset(.012, .018), .047, fillOf(lerp(anther, bark, .55)));
      c.drawCircle(p, .042, fillOf(anther));
    }
    c.drawCircle(Offset.zero, .075, fillOf(young));
    c.drawCircle(const Offset(-.02, -.02), .035, fillOf(lerp(young, Colors.white, .6)));
    c.restore();
  }

  /// A flower seen from the side, or a bud when [open] is small.
  void _bud(Offset o, double r, double a, double open) {
    c.save();
    c.translate(o.dx, o.dy);
    c.rotate(a + pi / 2);
    c.scale(r);
    for (final i in open > .5 ? const [-2, 2, -1, 1, 0] : const [-1, 1, 0]) {
      c.save();
      c.translate(0, -.16);
      c.rotate(i * .36 * open);
      final p = outline(_narrow);
      c.drawPath(p, ramp(const Offset(0, 0), const Offset(0, -1), [heart, lerp(heart, petal, .7), i.isEven ? tip : petal]));
      c.drawPath(p, lineOf(lerp(tip, Colors.white, .4), .03, .6));
      c.restore();
    }
    for (final i in const [-1.0, 1.0, 0.0]) {
      c.drawPath(outline(move((Pen(0, .12)..c(-.24, .0, -.20, -.26, 0, -.46)..c(.20, -.26, .24, .0, 0, .12)).pts, Offset(i * .13, 0), turn: i * .5)), fillOf(i == 0 ? lerp(leaf, heart, .35) : lerp(leaf, bark, .35)));
    }
    c.restore();
  }

  void _leaf(Offset o, double r, double a, [double fold = 1]) {
    c.save();
    c.translate(o.dx, o.dy);
    c.rotate(a);
    c.scale(r, r * fold);
    final top = outline((Pen(0, 0)..c(.18, -.26, .62, -.30, 1, -.04)..c(.68, -.05, .3, -.02, 0, 0)).pts);
    final low = outline((Pen(0, 0)..c(.3, -.02, .68, -.05, 1, -.04)..c(.66, .26, .24, .24, 0, 0)).pts);
    c.drawPath(low, ramp(Offset.zero, const Offset(1, 0), [lerp(leaf, bark, .3), leaf]));
    c.drawPath(top, ramp(Offset.zero, const Offset(1, 0), [leaf, young]));
    c.drawPath((Path()..moveTo(-.12, .02)..quadraticBezierTo(.5, -.03, .97, -.04)), lineOf(lerp(young, Colors.white, .45), .035, .8));
    c.restore();
  }

  void _loose(Offset o, double r, double a) {
    c.save();
    c.translate(o.dx, o.dy);
    c.rotate(a);
    c.scale(r, r * .62);
    final p = outline(_petal);
    c.drawPath(p.shift(const Offset(.10, .22)), fillOf(Colors.black, .10));
    c.drawPath(p, ramp(Offset.zero, const Offset(0, -1), [lerp(heart, petal, .4), petal, tip]));
    c.drawPath(p, lineOf(lerp(tip, Colors.white, .4), .04, .6));
    c.restore();
  }

  void _bough() {
    // Behind: small twigs and leaves.
    _twig(const Offset(4, 122), const Offset(26, 126), const Offset(17, 156), 2.6, .9);
    _twig(const Offset(150, 26), const Offset(186, 20), const Offset(214, 34), 2.2, .8);
    _branch((Pen(-12, 142)..c(14, 110, 30, 82, 66, 60, 14)..c(86, 48, 96, 44, 120, 38, 8)..c(158, 28, 190, 20, 236, 9, 16)).pts, 9.5, 1.6);
    _branch((Pen(-12, 60)..c(14, 52, 34, 40, 58, 18, 12)..l(70, -10)).pts, 6, 2);
    _twig(const Offset(58, 66), const Offset(40, 40), const Offset(52, 6), 3, 1.2);
    for (final (x, y, r, a, f) in const [
      (17.0, 150.0, 15.0, 1.9, .9), (22.0, 134.0, 13.0, .7, .8), (92.0, 80.0, 14.0, 1.2, .9), (110.0, 46.0, 15.0, .9, .9),
      (206.0, 32.0, 15.0, .5, .9), (178.0, 22.0, 14.0, .9, .8), (228.0, 10.0, 16.0, .1, .9), (146.0, 26.0, 15.0, 1.0, .9), (66.0, 80.0, 14.0, .9, .8), (4.0, 96.0, 17.0, -.7, 1.0), (92.0, 26.0, 15.0, -.9, .9), (132.0, 30.0, 13.0, -1.2, .8), (70.0, 34.0, 14.0, -.4, .9),
    ]) {
      _leaf(Offset(x, y), r, a, f);
    }
    // Buds at the ends.
    for (final (x, y, r, a, o) in const [
      (17.0, 160.0, 10.0, 1.7, .8), (27.0, 142.0, 8.0, .9, .2), (90.0, 92.0, 10.5, 1.7, .8), (217.0, 37.0, 10.0, .6, .8), (240.0, 8.0, 9.5, -.1, .2), (190.0, 33.0, 8.5, 1.2, .2), (104.0, 72.0, 8.0, .7, .2),
    ]) {
      _bud(Offset(x, y), r, a, o);
    }
    // The open flowers: those turned away first, then the open faces.
    for (final (x, y, r, a, k, t, sh) in const [
      (10.0, 22.0, 15.5, .5, .24, .8, .24), (92.0, 13.0, 14.0, 1.3, .28, 1.2, .22), (22.0, 108.0, 13.5, .2, .34, 2.2, .22), (134.0, 12.0, 12.5, .9, .30, 1.4, .18), (166.0, 34.0, 11.5, .1, .36, .8, .16), (68.0, 82.0, 12.5, .5, .34, 1.8, .20), (34.0, 14.0, 12.0, 1.1, .30, .2, .2),
      (54.0, 34.0, 18.5, .2, .10, .4, .06), (4.0, 82.0, 19.5, .9, .14, .2, .06), (200.0, 14.0, 13.5, .4, .22, .9, .06), (106.0, 40.0, 16.5, .65, .12, 1.2, .04), (150.0, 21.0, 14.0, 1.5, .14, .5, .0), (38.0, 72.0, 22.0, 1.15, .04, .5, .0), (20.0, 50.0, 15.5, .3, .20, .9, .03),
    ]) {
      _flower(Offset(x, y), r, a, lean: k, to: t, shade: sh);
    }
  }

  void _spray() {
    _branch((Pen(-10, 84)..c(16, 66, 26, 40, 62, 24, 14)..c(84, 15, 104, 12, 132, 14, 12)).pts, 6, 1.3);
    _twig(const Offset(26, 48), const Offset(44, 66), const Offset(38, 94), 2.4, .9);
    for (final (x, y, r, a, f) in const [(38.0, 86.0, 15.0, 1.3, .9), (48.0, 62.0, 14.0, .4, .9), (108.0, 14.0, 15.0, .5, .9), (122.0, 14.0, 14.0, -.4, .8), (70.0, 22.0, 14.0, 1.1, .9), (4.0, 74.0, 15.0, 1.9, .9), (52.0, 26.0, 13.0, -1.0, .8)]) {
      _leaf(Offset(x, y), r, a, f);
    }
    for (final (x, y, r, a, o) in const [(38.0, 98.0, 10.0, 1.6, .8), (136.0, 14.0, 9.5, 0.0, .25), (96.0, 22.0, 9.0, .9, .8)]) {
      _bud(Offset(x, y), r, a, o);
    }
    for (final (x, y, r, a, k, t, sh) in const [(76.0, 12.0, 13.0, .6, .2, 1.2, .16), (10.0, 44.0, 14.0, .1, .22, .6, .16), (54.0, 36.0, 16.0, 1.0, .10, .8, .04), (22.0, 18.0, 19.0, .4, .06, .4, .0), (30.0, 62.0, 14.0, 1.4, .14, 1.8, .04)]) {
      _flower(Offset(x, y), r, a, lean: k, to: t, shade: sh);
    }
  }
}
