import 'dart:math';
import 'package:material_ui/material_ui.dart';
import 'craft.dart';
import 'fit.dart';
import 'palette.dart';

/// Looking up into a dome: a ring of lit windows at its foot, and over them
/// tier upon tier of small hollow cells closing on the open eye, where the
/// day comes in.
///
/// mat: cell in light, half light, shade, rib, glow, sky.
class Vault {
  Vault(this.c, this.s, this.m, this.fit);
  final Canvas c;
  final Size s;
  final Palette m;
  final Fit fit;
  double get w => s.width;
  double get h => s.height;
  late final Color lit = m.mat[0], half = m.mat[1], dim = m.mat[2], rib = m.mat[3], glow = m.mat[4], sky = m.mat[5];

  late final double r = fit.story ? 186 : fit.tight ? 176 : min(178, fit.art + 12);
  late final Offset o = Offset(w / 2, fit.art - r);
  late final Color night = lerp(dim, Colors.black, .38), ray = m.dark ? lerp(glow, lit, .62) : glow;
  static const _n = 20, _tiers = 6, _eye = .165, _foot = .815;

  Offset at(double ring, double a) => pol(o, r * ring, a);

  void paint() {
    _room();
    _drum();
    _cells();
    _light();
    grain(c, s, Colors.black, Colors.white, a: .05, per: .012);
  }

  void _room() {
    final wide = !fit.tight || fit.story;
    c.drawRect(Offset.zero & s, ramp(Offset.zero, Offset(0, h), [m.edge, m.base, m.base, lerp(m.base, m.edge, wide ? .95 : .55)], [0, min(.5, fit.art * 1.2 / h), wide ? .52 : .72, 1]));
    void shed(Offset p, double k, double x, double y, Color v, double a, double b) {
      c.save();
      c.translate(p.dx, p.dy);
      c.scale(x, y);
      c.drawCircle(Offset.zero, k, pool(Offset.zero, k, [v.withValues(alpha: a), v.withValues(alpha: a * .82), v.withValues(alpha: b), v.withValues(alpha: b * .28), v.withValues(alpha: 0)], const [0, .22, .52, .78, 1]));
      c.restore();
    }
    // Day falling from the dome onto the wall below it.
    shed(Offset(w / 2, fit.art * .80), max(170.0, h * .56), .92, 1.15, ray, m.dark ? .20 : .85, m.dark ? .10 : .34);
    if (!wide) return;
    // The windows' light runs together lower down into one wide soft pool.
    final field = h - fit.art, from = lerp(ray, sky, m.dark ? .0 : .2);
    shed(Offset(w / 2, fit.art + field * .50), field * .62, max(.8, min(1.15, w * .62 / (field * .62))), .80, m.dark ? from : lerp(from, Colors.white, .75), m.dark ? .17 : .95, m.dark ? .085 : .55);
  }

  bool _seen(double a, double ring) => at(ring, a).dy > -r * .16;

  void _drum() {
    // The cornice hangs clear of the wall and throws its shadow down.
    c.drawCircle(o + const Offset(0, 6), r, soft(night, m.dark ? .60 : .36, 9));
    c.drawCircle(o, r, pool(o, r, [rib, rib, lerp(rib, Colors.white, .55), rib, lerp(rib, dim, .55)], const [0, .955, .972, .985, 1]));
    c.drawCircle(o, r * .955, fillOf(night));
    c.drawCircle(o, r * .945, pool(o, r * .945, [half, lerp(half, lit, .35), half, lerp(half, dim, .5)], const [0, .87, .93, 1]));
    // Windows, each with a bright sky in it and a light on its sill.
    final frames = <Pts>[], panes = <Pts>[], sills = Mesh();
    const count = _n + 8;
    for (var i = 0; i < count; i++) {
      final a = (i + .5) * 2 * pi / count - pi / 2, half_ = pi / count;
      if (!_seen(a, 1)) continue;
      Pts arch(double k, double foot, double spring, double tip) => [
        at(foot, a - half_ * k), at(spring, a - half_ * k),
        for (var q = 1; q <= 4; q++) Offset.lerp(Offset.lerp(at(spring, a - half_ * k), at(lerpD(spring, tip, .72), a - half_ * k), q / 4)!, Offset.lerp(at(lerpD(spring, tip, .72), a - half_ * k), at(tip, a), q / 4)!, q / 4)!,
        for (var q = 3; q >= 0; q--) Offset.lerp(Offset.lerp(at(spring, a + half_ * k), at(lerpD(spring, tip, .72), a + half_ * k), q / 4)!, Offset.lerp(at(lerpD(spring, tip, .72), a + half_ * k), at(tip, a), q / 4)!, q / 4)!,
        at(foot, a + half_ * k),
      ];
      frames.add(arch(.72, .930, .868, .826));
      panes.add(arch(.52, .924, .872, .840));
      // Light coming through onto the cornice.
      final p = at(.934, a), u = pol(Offset.zero, 1, a), v = Offset(-u.dy, u.dx) * (r * half_ * .55);
      sills.quad(p - v, p + v, at(.966, a) + v * 1.5, at(.966, a) - v * 1.5, argb(glow, .85), argb(glow, .85), argb(glow, 0), argb(glow, 0));
    }
    c.drawPath(outlines(frames).shift(const Offset(0, 1.1)), fillOf(night, .55));
    c.drawPath(outlines(frames), fillOf(rib));
    (Mesh()..let2((e) => frames.forEach((p) => e.bevel(p, r * .008, Colors.white, dim, from: const Offset(0, -1), power: .7)))).draw(c);
    c.drawPath(outlines(panes), pool(o, r, [glow, lerp(sky, Colors.white, .7), sky], const [0, .86, 1]));
    c.drawPath(outlines(panes), lineOf(lerp(dim, rib, .3), .6, .8));
    sills.draw(c);
  }

  static double lerpD(double a, double b, double t) => a + (b - a) * t;

  void _cells() {
    c.drawCircle(o, r * _foot, fillOf(night));
    final rings = [for (var i = 0; i <= _tiers; i++) (_eye * pow(_foot / _eye, i / _tiers) + lerpD(_eye, _foot, i / _tiers)) / 2];
    final mesh = Mesh(), ribs = <Offset>[], drops = <Pts>[];
    // The lowest tier is nearest the eye of whoever looks up, so it is drawn
    // last and its arches stand in front of the tier above.
    for (var i = 0; i < _tiers; i++) {
      final a0 = rings[i], a1 = rings[i + 1], tall = a1 - a0, turn = (i.isOdd ? .5 : 0) * 2 * pi / _n - pi / 2;
      const step = pi / _n;
      final up = 1 - i / _tiers; // 1 near the eye
      for (var j = 0; j < _n; j++) {
        final a = turn + j * 2 * pi / _n;
        if (!_seen(a, a1)) continue;
        Offset p(double t, double u) => at(a0 + tall * t, a + step * u);
        final left = p(.10, -1), right = p(.10, 1), fl = p(1.02, -1), fr = p(1.02, 1), foot = p(1.10, 0), head = p(-.62, 0), groove = p(.30, 0);
        Pts arch(double u) => [for (var q = 0; q <= 6; q++) Offset.lerp(Offset.lerp(p(.10, u), p(-.30, u * .98), q / 6)!, Offset.lerp(p(-.30, u * .98), head, q / 6)!, q / 6)!];
        final l = arch(-1), t = arch(1);
        // Each hollow has two walls. Day from the eye reaches both; the
        // wall turned to the page's own light is the brighter.
        final toLight = -sin(a) * .5 + .5, v = ((j * 7 + i * 3) % 5 - 2) * .022;
        Color wall(double k) => k > .5 ? lerp(half, lit, (k - .5) * 2) : lerp(dim, half, k * 2);
        final lk = .50 + .30 * up + .22 * (1 - toLight) + v, rk = .26 + .30 * up + .30 * toLight + v;
        int tone(double k) => argb(wall(k.clamp(0.0, 1.0)));
        mesh
          ..tri(left, fl, groove, tone(lk - .06), tone(lk + .24), tone(lk - .16))
          ..tri(fl, foot, groove, tone(lk + .24), tone(lk + .10), tone(lk - .16))
          ..tri(right, fr, groove, tone(rk - .06), tone(rk + .24), tone(rk - .20))
          ..tri(fr, foot, groove, tone(rk + .24), tone(rk + .06), tone(rk - .20));
        for (var q = 0; q < 6; q++) {
          mesh
            ..tri(l[q], l[q + 1], groove, tone(lk - .10 - .05 * q), tone(lk - .15 - .05 * q), tone(lk - .16))
            ..tri(t[q], t[q + 1], groove, tone(rk - .10 - .05 * q), tone(rk - .15 - .05 * q), tone(rk - .20));
        }
        for (var q = 0; q < 6; q++) {
          ribs..add(l[q])..add(l[q + 1])..add(t[q])..add(t[q + 1]);
        }
        // The little hanging foot between two hollows.
        drops.add([at(a0 - tall * .02, a - step), at(a0 + tall * .16, a - step * 1.17), at(a0 + tall * .52, a - step), at(a0 + tall * .16, a - step * .83)]);
      }
      mesh.draw(c);
      final k = (r * a0 * step * .16).clamp(.5, 2.1);
      lines(c, [for (final q in ribs) q + pol(Offset.zero, .5 * k, (q - o).direction)], lineOf(night, k * 1.4, .55));
      lines(c, ribs, lineOf(rib, k));
      if (i > 0) lines(c, [for (final q in ribs) q - pol(Offset.zero, .28 * k, (q - o).direction)], lineOf(Colors.white, k * .3, .6));
      for (final d in drops) {
        final mid = centre(d), f = argb(lerp(rib, Colors.white, .75)), g = argb(lerp(rib, dim, .45));
        mesh
          ..tri(d[0], d[1], mid, argb(rib), g, f)..tri(d[1], d[2], mid, g, g, f)
          ..tri(d[2], d[3], mid, g, argb(rib), f)..tri(d[3], d[0], mid, argb(rib), argb(rib), f);
      }
      mesh.draw(c);
      ribs.clear();
      drops.clear();
    }
    final eye = [for (var i = 0; i < 2 * _n; i++) pol(o, r * (_eye - .012) * (i.isEven ? 1 : .93), i * pi / _n - pi / 2)];
    c.drawPath(outline(eye), pool(o, r * _eye, [Colors.white, Colors.white, lerp(sky, Colors.white, .5)], const [0, .55, 1]));
    c.drawPath(outline(eye), lineOf(lerp(rib, Colors.white, .4), 1.4));
  }

  void _light() {
    final k = r * .80;
    c.drawCircle(o, k, pool(o, k, [glow.withValues(alpha: .92), glow.withValues(alpha: m.dark ? .52 : .55), glow.withValues(alpha: .14), glow.withValues(alpha: 0)], const [0, .24, .56, 1]));
    // Two broad shafts leave the eye towards the words.
    c.save();
    c.clipRect(Rect.fromLTRB(0, 0, w, h));
    for (final (a, wide, p) in const [(1.15, .13, .13), (1.62, .20, .16), (2.10, .11, .11)]) {
      final far = h * .72, q = [pol(o, r * .10, a - 1.2), pol(o, r * .10, a + 1.2), pol(o, far, a + wide), pol(o, far, a - wide)];
      c.drawPath(outline(q), pool(o, far, [ray.withValues(alpha: p * (m.dark ? (fit.tight || fit.mid ? .45 : .9) : 2.2)), ray.withValues(alpha: p * (m.dark ? .4 : .5)), ray.withValues(alpha: 0)], const [0, .5, 1])..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
    }
    c.restore();
  }
}

extension on Mesh {
  void let2(void Function(Mesh) f) => f(this);
}
