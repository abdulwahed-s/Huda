import 'dart:math';
import 'package:material_ui/material_ui.dart';
import 'craft.dart';
import 'fit.dart';
import 'palette.dart';

/// A turned wooden screen in the wall, the sun behind it, and its pattern
/// thrown across the plaster towards the words.
///
/// mat: wood in light, wood, wood in shade, behind (near the sun), behind
/// (far), the light on the wall.
class Screen {
  Screen(this.c, this.s, this.m, this.fit, this.pattern);
  final Canvas c;
  final Size s;
  final Palette m;
  final Fit fit;
  final LatticePattern pattern;
  double get w => s.width;
  double get h => s.height;
  late final Color lit = m.mat[0], wood = m.mat[1], shade = m.mat[2], near = m.mat[3], far = m.mat[4], ray = m.mat[5];

  void paint() {
    _wall();
    _cast();
    _window();
    grain(c, s, shade, Colors.white, a: m.dark ? .06 : .08, per: .014);
  }

  void _wall() {
    c.drawRect(Offset.zero & s, ramp(Offset(w * .2, 0), Offset(w, h * .8), [lerp(m.base, ray, m.dark ? .16 : .35), m.base, lerp(m.base, m.edge, .85)], const [0, .5, 1]));
    final r = Random(14);
    for (var i = 0; i < 9; i++) {
      final p = Offset(r.nextDouble() * w, r.nextDouble() * h), k = 50 + 70 * r.nextDouble();
      c.drawCircle(p, k, pool(p, k, [m.edge.withValues(alpha: .20), m.edge.withValues(alpha: 0)]));
    }
  }

  double get edge => fit.art; // where the screen's frame ends
  double get rail => fit.tight ? 2.6 : 5.0;

  // Bays between the rails, top to bottom.
  late final List<Rect> bays = () {
    final n = fit.tight ? (h / 230).round() : fit.story ? 4 : h < 400 ? 2 : 3, gap = fit.tight ? 3.0 : 7.0;
    final top = rail + 1, tall = (h - 2 * top - (n - 1) * gap) / n;
    return [for (var i = 0; i < n; i++) Rect.fromLTRB(-3, top + i * (tall + gap), edge - rail - 1.5, top + i * (tall + gap) + tall)];
  }();

  late final double pitch = fit.tight ? 11.5 : 22.0;

  /// The places where the light comes through, as outlines, over [r].
  List<Pts> _holes(Rect r) {
    final out = <Pts>[], k = pitch;
    void add(Pts p) => out.add(p);
    switch (pattern) {
      case LatticePattern.honeycomb:
        final a = k * .62;
        for (var i = -1; i * a * 1.5 < r.width + a * 2; i++) {
          for (var j = -1; j * a * 1.732 < r.height + a * 2; j++) {
            add([for (var q = 0; q < 6; q++) pol(r.topLeft + Offset(i * a * 1.5, (j + (i.isOdd ? .5 : 0)) * a * 1.732), a * .74, q * pi / 3)]);
          }
        }
      case LatticePattern.sahrawi:
        // Set on the diagonal, so that the bars make diamonds.
        final g = k * .74;
        for (var j = -1; j * g < r.height + g; j++) {
          for (var i = 0; (2 * i - 1) * g < r.width + g; i++) {
            final o = r.topLeft + Offset((2 * i + (j.isOdd ? 1 : 0)) * g, (j + 1) * g);
            add([for (var q = 0; q < 4; q++) ...[pol(o, g * .78, q * pi / 2), pol(o, g * .60, q * pi / 2 + .42), pol(o, g * .50, q * pi / 2 + pi / 4), pol(o, g * .60, q * pi / 2 + pi / 2 - .42)]]);
          }
        }
      case LatticePattern.quatrefoil:
        final a = k * 1.18;
        for (var i = -1; i * a < r.width + a; i++) {
          for (var j = -1; j * a * .5 < r.height + a; j++) {
            final o = r.topLeft + Offset((i + (j.isOdd ? .5 : 0)) * a, j * a * .5);
            add([for (var q = 0; q < 4; q++) for (var t = -4; t <= 4; t++) pol(o + pol(Offset.zero, a * .165, q * pi / 2 + pi / 4), a * .175, q * pi / 2 + pi / 4 + t * .30)]);
          }
        }
      case LatticePattern.basra:
        final a = k * .92, tall = k * 2.5;
        for (var i = 0; i * a < r.width + a; i++) {
          for (var j = 0; j * tall < r.height + tall; j++) {
            final o = r.topLeft + Offset(i * a, j * tall), x = a * .36;
            add([o + Offset(-x, tall * .40), o + Offset(-x, -tall * .14), for (var t = 0; t <= 6; t++) o + Offset(-x * cos(t * pi / 6), -tall * .14 - tall * .24 * pow(sin(t * pi / 6), .8)), o + Offset(x, -tall * .14), o + Offset(x, tall * .40)]);
          }
        }
    }
    return out;
  }

  /// The sun is low and to the side: the pattern lies long on the wall,
  /// sharp by the frame and softer with every step away.
  void _cast() {
    final all = <Pts>[], long = fit.tight ? 1.05 : fit.story ? 1.35 : 1.12;
    for (final bay in bays) {
      for (final p in _holes(bay)) {
        final q = [for (final z in p) if (z.dx > bay.left - 2) Offset(edge + 3 + (bay.right - z.dx).clamp(0, 900) * long, z.dy.clamp(bay.top, bay.bottom) + (bay.right - z.dx) * .55 + (fit.tight ? 6 : 14))];
        if (q.length > 3) all.add(q);
      }
    }
    final reach = bays.first.width * long, near_ = <Pts>[], far_ = <Pts>[];
    for (final p in all) {
      (centre(p).dx < edge + reach * .36 ? near_ : far_).add(p);
    }
    Paint light(double a, double blur) => ramp(Offset(edge, 0), Offset(edge + reach, 0), [ray.withValues(alpha: a), ray.withValues(alpha: a * .8), ray.withValues(alpha: 0)], const [0, .55, 1])..maskFilter = MaskFilter.blur(BlurStyle.normal, blur);
    // Only the tall Story has bare wall above and below the words.
    final words = Rect.fromLTRB(fit.end, fit.story ? fit.top : -40, w + 40, fit.story ? h - fit.bottom : h + 40), soften = (fit.end - edge) * .13;
    c.saveLayer(Rect.fromLTRB(edge, 0, min(w, edge + reach + 12), h), Paint());
    // The shade the wood itself throws, then the light between.
    c.drawRect(Rect.fromLTRB(edge, 0, edge + reach, h), ramp(Offset(edge, 0), Offset(edge + reach, 0), [shade.withValues(alpha: m.dark ? .46 : .30), shade.withValues(alpha: m.dark ? .16 : .11), shade.withValues(alpha: 0)], const [0, .5, 1]));
    c.drawPath(outlines(near_), light(m.dark ? .78 : 1, fit.tight ? .6 : 1.0));
    c.drawPath(outlines(far_), light(m.dark ? .70 : 1, fit.tight ? 1.0 : 1.9));
    // Strongest across from the sun, weaker towards the floor.
    c.drawRect(Rect.fromLTRB(edge, 0, w, h), ramp(Offset.zero, Offset(0, h), [for (final a in const [.55, 1.0, .88, .42]) Colors.black.withValues(alpha: a)], const [0, .34, .62, 1])..blendMode = BlendMode.dstIn);
    // It has died away before it comes to the words: a soft edge first,
    // then nothing at all inside their box.
    c.drawRect(words.inflate(fit.tight ? 11 : soften * 2.4), fillOf(Colors.black)..blendMode = BlendMode.dstOut..maskFilter = MaskFilter.blur(BlurStyle.normal, soften));
    c.drawRect(words, fillOf(Colors.black)..blendMode = BlendMode.dstOut);
    c.restore();
  }


  void _window() {
    final box = Rect.fromLTRB(0, 0, edge, h);
    // What is behind: the sun, close and out of focus.
    c.drawRect(box, ramp(Offset(0, 0), Offset(edge * .4, h), [near, lerp(near, far, .45), far], const [0, .42, 1]));
    final sun = Offset(edge * .30, h * .27);
    final glow = min(110.0, edge * 1.18);
    c.drawCircle(sun, glow, pool(sun, glow, [lerp(near, Colors.white, .85), near.withValues(alpha: .7), near.withValues(alpha: 0)], const [0, .3, 1]));
    for (final bay in bays) {
      c.save();
      c.clipRect(bay);
      _turnings(bay);
      c.restore();
    }
    _frame(box);
  }

  void _bar(Rect r, {bool down = false}) {
    c.drawRect(r.shift(Offset(down ? 1.6 : .4, down ? .3 : 1.6)), soft(shade, .45, 1.3));
    c.drawRect(r, down
        ? ramp(r.topLeft, r.topRight, [lerp(wood, shade, .35), lit, wood, lerp(wood, shade, .65)], const [0, .28, .6, 1])
        : ramp(r.topLeft, r.bottomLeft, [lerp(lit, Colors.white, .25), wood, lerp(wood, shade, .65)], const [0, .45, 1]));
  }

  void _frame(Rect box) {
    // The wall is cut deep; the frame stands in it.
    c.drawRect(Rect.fromLTRB(edge, 0, edge + (fit.tight ? 3 : 6), h), ramp(Offset(edge, 0), Offset(edge + (fit.tight ? 3 : 6), 0), [lerp(m.edge, shade, .55), lerp(m.edge, shade, .10).withValues(alpha: .0)]));
    for (var i = 0; i + 1 < bays.length; i++) {
      final a = bays[i].bottom, b = bays[i + 1].top;
      _bar(Rect.fromLTRB(0, a, edge - rail, b));
      if (!fit.tight) {
        for (var x = 9.0; x < edge - rail - 4; x += 15) {
          c.drawCircle(Offset(x + .4, (a + b) / 2 + .6), 1.7, fillOf(shade, .8));
          c.drawCircle(Offset(x, (a + b) / 2), 1.5, fillOf(lit));
        }
      }
    }
    _bar(Rect.fromLTRB(0, 0, edge - rail, rail));
    _bar(Rect.fromLTRB(0, h - rail, edge - rail, h));
    _bar(Rect.fromLTRB(edge - rail - 1.5, 0, edge, h), down: true);
    c.drawLine(Offset(edge - .5, 0), Offset(edge - .5, h), lineOf(shade, .8, .7));
  }

  /// One turned piece between two joints, shaded round its axis.
  void _spindle(Mesh mesh, Offset a, Offset b, double k, List<(double, double)> profile) {
    final v = b - a, d = v.distance, u = v / d, n = Offset(-u.dy, u.dx);
    // Which side of the turning the light grazes. The sun is behind, so its
    // edges burn and its middle is dark; the room's light finds one side.
    final sgn = (n.dx * -.5 + n.dy * -.85) >= 0 ? 1.0 : -1.0;
    const across = [-1.0, -.55, 0.0, .5, 1.0];
    final tone = [argb(lerp(wood, shade, .85)), argb(lerp(wood, shade, .45)), argb(wood), argb(lit), argb(lerp(wood, shade, .15))];
    Pts row(double t, double r) => [for (final x in across) a + v * t + n * (sgn * x * r * k)];
    for (var i = 0; i + 1 < profile.length; i++) {
      final (t0, r0) = profile[i];
      final (t1, r1) = profile[i + 1];
      if (t1 - t0 < 1e-6) continue;
      mesh.band(row(t0, r0), row(t1, r1), (q) => tone[q], (q) => tone[q], close: false);
    }
  }

  void _ball(Mesh mesh, Offset o, double r) {
    final rim = [for (var i = 0; i < 12; i++) pol(o, r, i * pi / 6)];
    mesh.shade(rim, (p) {
      final d = (p - o) / r, k = d.dx * -.5 + d.dy * -.85;
      return argb(d.distance < .1 ? lerp(wood, lit, .45) : k > 0 ? lerp(wood, lit, k) : lerp(wood, shade, -k * .95));
    }, o);
    mesh.fan([for (var i = 0; i < 6; i++) pol(o + Offset(-r * .28, -r * .36), r * .24, i * pi / 3)], argb(Colors.white, .75), argb(lit, .0));
  }

  static const _bead = [(0.0, .50), (.10, .50), (.10, .68), (.17, .68), (.17, .38), (.27, .36), (.36, .78), (.44, 1.0), (.56, 1.0), (.64, .78), (.73, .36), (.83, .38), (.83, .68), (.90, .68), (.90, .50), (1.0, .50)];
  static const _plain = [(0.0, .52), (.12, .52), (.12, .74), (.20, .74), (.20, .44), (.5, .62), (.80, .44), (.80, .74), (.88, .74), (.88, .52), (1.0, .52)];
  static const _long = [(0.0, .6), (.05, .6), (.05, .95), (.09, .95), (.09, .45), (.16, .42), (.24, .86), (.30, .95), (.36, .86), (.43, .44), (.47, .44), (.47, .86), (.53, .86), (.53, .44), (.57, .44), (.64, .86), (.70, .95), (.76, .86), (.84, .42), (.91, .45), (.91, .95), (.95, .95), (.95, .6), (1.0, .6)];

  void _turnings(Rect r) {
    final mesh = Mesh(), k = pitch;
    switch (pattern) {
      case LatticePattern.honeycomb:
        final a = k * .62, joints = <Offset>[];
        for (var i = -1; i * a * 1.5 < r.width + a * 2; i++) {
          for (var j = -1; j * a * 1.732 < r.height + a * 2; j++) {
            final o = r.topLeft + Offset(i * a * 1.5, (j + (i.isOdd ? .5 : 0)) * a * 1.732);
            for (var q = 0; q < 3; q++) {
              final p = pol(o, a, q * pi / 3);
              _spindle(mesh, p, pol(o, a, (q + 1) * pi / 3), k * .125, _bead);
              if (q < 2) joints.add(p);
            }
          }
        }
        for (final p in joints) {
          _ball(mesh, p, k * .165);
        }
      case LatticePattern.sahrawi:
        final g = k * .74;
        for (var pass = 0; pass < 2; pass++) {
          for (var j = -1; j * g < r.height + g; j++) {
            for (var i = -1; (2 * i - 1) * g < r.width + g; i++) {
              final o = r.topLeft + Offset((2 * i + (j.isOdd ? 1 : 0)) * g, j * g), big = j.isEven;
              if (pass == 0) {
                for (final e in [1.0, -1.0]) {
                  _spindle(mesh, o, o + Offset(e * g, g), k * (big ? .15 : .085), big ? _bead : _plain);
                }
              } else {
                _ball(mesh, o, k * (big ? .20 : .15));
              }
            }
          }
        }
      case LatticePattern.quatrefoil:
        _board(r);
        return;
      case LatticePattern.basra:
        final a = k * .92, tall = k * 2.5;
        for (var j = 0; j * tall < r.height + tall; j++) {
          final y = r.top + (j + .5) * tall;
          for (var i = 0; (i - .5) * a < r.width + a; i++) {
            final x = r.left + (i - .5) * a;
            _spindle(mesh, Offset(x, y - tall), Offset(x, y), k * .15, _long);
            // The little arches between the uprights.
            if (!fit.tight || i.isEven) {
              for (final sgn in [-1.0, 1.0]) {
                final p = (Pen(x, y - tall * .62)..q(x + sgn * a * .10, y - tall * .86, x + sgn * a * .5, y - tall * .93, 4)..l(x + sgn * a * .5, y - tall)..l(x, y - tall)).pts;
                mesh.fan(p, argb(lerp(wood, shade, .30)), argb(sgn < 0 ? lerp(wood, shade, .5) : lerp(wood, lit, .4)), Offset(x + sgn * a * .12, y - tall * .95));
              }
            }
          }
        }
        mesh.draw(c);
        for (var j = 0; j * tall < r.height + tall; j++) {
          final y = r.top + (j + .5) * tall;
          _bar(Rect.fromLTRB(r.left, y - tall - k * .10, r.right, y - tall + k * .08));
        }
        return;
    }
    mesh.draw(c);
  }

  /// A board pierced with four-lobed lights, their edges cut at a slant.
  void _board(Rect r) {
    final holes = _holes(r), cut = Path()..fillType = PathFillType.evenOdd..addRect(r.inflate(3));
    for (final p in holes) {
      cut.addPolygon(p, true);
    }
    c.drawPath(cut, ramp(r.topLeft, r.bottomRight, [lerp(wood, lit, .55), wood, lerp(wood, shade, .30)]));
    final mesh = Mesh();
    for (final p in holes) {
      final wide = inset(p, -k_);
      mesh.band(p, wide, (i) {
        final v = p[(i + 1) % p.length] - p[(i + p.length - 1) % p.length], q = (v.dy * -.5 - v.dx * -.85) / max(1e-6, v.distance);
        return argb(q > 0 ? lerp(wood, shade, .35 + .6 * q) : lerp(wood, lit, -q));
      }, (i) => argb(lerp(wood, lit, .30)));
    }
    mesh.draw(c);
    for (final p in holes) {
      c.drawPath(outline(p), lineOf(shade, .5, .5));
    }
    // Small studs where the bands cross.
    final a = pitch * 1.18;
    if (fit.tight) return;
    for (var i = -1; i * a < r.width + a; i++) {
      for (var j = -1; j * a * .5 < r.height + a; j++) {
        final o = r.topLeft + Offset((i + (j.isOdd ? .5 : 0)) * a + a / 2, j * a * .5);
        _ball(mesh, o, a * .065);
      }
    }
    mesh.draw(c);
  }

  double get k_ => pitch * .075;
}

/// A small piece of one pattern, for the chooser.
class LatticeTile extends CustomPainter {
  const LatticeTile(this.pattern, this.mood);
  final LatticePattern pattern;
  final Palette mood;
  @override
  void paint(Canvas c, Size s) {
    final v = Screen(c, const Size(360, 450), mood, const Fit(art: 92), pattern);
    c.save();
    c.clipRect(Offset.zero & s);
    c.drawRect(Offset.zero & s, ramp(Offset.zero, Offset(s.width, s.height), [lerp(v.near, Colors.white, .5), v.near, v.far]));
    c.scale(s.width / 58);
    v._turnings(const Rect.fromLTWH(-4, -4, 66, 66));
    c.restore();
  }

  @override
  bool shouldRepaint(LatticeTile old) => old.pattern != pattern || old.mood != mood;
}
