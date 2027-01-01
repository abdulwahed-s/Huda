import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

// The tree without its colours: limbs that are born, lengthen and thicken
// as cards are sent, the twigs their blossoms ride, and the spring in every
// limb that lets a hand move it.

double treeEase(double t) => t * t * (3 - 2 * t);
double treePart(double t, double a, double b) =>
    ((t - a) / (b - a)).clamp(0.0, 1.0);

class Limb {
  Limb(this.parent, this.at, this.turn, this.len, this.bend, this.depth, this.birth, this.phase);
  final int parent, depth;

  /// Where on its parent it leaves, the angle it leaves at, its length, how
  /// much it curves, when it is born and its own rhythm in the wind.
  final double at, turn, len, bend, birth, phase;
  /// Where along it, which side, the angle, the size and the shade.
  final leaves = <(double u, double side, double turn, double size, double tone)>[];
}

Offset _dir(double a) => Offset(math.cos(a), math.sin(a));
Offset _quad(Offset a, Offset b, Offset c, double u) => a * ((1 - u) * (1 - u)) + b * (2 * u * (1 - u)) + c * (u * u);

class TreeShape {
  TreeShape._(this.limbs, this.slots);
  final List<Limb> limbs;

  /// Twigs in the order blossoms take them: each as far as it can be from
  /// those before it, so the crown fills evenly from the first card on.
  final List<int> slots;
  static final _made = <int, TreeShape>{};
  factory TreeShape([int seed = 14]) => _made[seed] ??= _grow(seed);

  static const lengths = [.31, .27, .20, .145, .105, .075];
  static const births = [-.75, -.42, -.17, .08, .34, .60];

  static TreeShape _grow(int seed) {
    final r = math.Random(seed);
    final limbs = <Limb>[];
    final tips = <List<Offset>>[for (var i = 0; i < 6; i++) []];
    double rnd(double a, double b) => a + r.nextDouble() * (b - a);

    void add(int parent, double at, Offset from, double facing, double angle, int depth) {
      final len = lengths[depth] * rnd(.86, 1.14);
      final bend = depth == 0 ? .16 : rnd(-.22, .22);
      final limb = Limb(parent, at, angle - facing, len, bend, depth, births[depth] + rnd(0, .13), rnd(0, 6.28));
      final me = limbs.length;
      limbs.add(limb);
      final mid = from + _dir(angle + bend) * (len * .5);
      final tip = mid + _dir(angle - bend * 1.5) * (len * .5);
      tips[depth].add(tip);
      final end = (tip - mid).direction;
      final n = depth == 0 ? 2 : depth < 3 ? 4 : 5;
      for (var i = 0; i < n; i++) {
        limb.leaves.add((
          depth == 0 ? rnd(.72, .95) : (i + rnd(.3, 1)) / n,
          i.isEven ? 1 : -1,
          rnd(.45, 1.25),
          rnd(.78, 1.2),
          r.nextDouble(),
        ));
      }
      if (depth >= 5) return;

      /// The child that leaves the crown fullest.
      void child(double u, double lo, double hi) {
        final p = _quad(from, mid, tip, u);
        final along = u >= 1 ? end : (tip - from).direction;
        var best = 0.0, score = -1e9;
        for (var k = 0; k < 14; k++) {
          final off = rnd(lo, hi);
          var a = along + off;
          // Young wood looks for the light; the outermost hangs a little.
          final up = -math.pi / 2;
          a += (up - a) * (depth < 3 ? .10 : .03);
          final q = p + _dir(a) * (lengths[depth + 1] * 1.25);
          var near = .5;
          for (final o in tips[depth + 1]) {
            near = math.min(near, (o - q).distance);
          }
          var v = near;
          if (q.dy > -.36) v -= (q.dy + .36) * 4;
          final e = Offset(q.dx / .50, (q.dy + .62) / .40).distance;
          if (e > 1) v -= (e - 1) * 1.1;
          if (v > score) (score, best) = (v, a);
        }
        add(me, u, p, along, best, depth + 1);
      }

      if (depth == 0) {
        for (final (u, lo, hi) in [(1.0, -.95, -.62), (1.0, .55, .92), (1.0, -.18, .22), (.80, -1.18, -.98), (.88, .98, 1.2)]) {
          child(u, lo, hi);
        }
      } else {
        child(1, -.62, -.12);
        child(1, .12, .62);
        child(rnd(.5, .7), r.nextBool() ? -1.05 : .55, r.nextBool() ? -.5 : 1.05);
        if (depth == 1) child(rnd(.3, .45), -1.1, 1.1);
      }
    }

    add(-1, 0, Offset.zero, 0, -math.pi / 2 - .06, 0);

    final last = <(int, Offset)>[];
    var i = 0;
    for (var k = 0; k < limbs.length; k++) {
      if (limbs[k].depth == 5) last.add((k, tips[5][i++]));
    }
    final slots = <int>[];
    final gap = List.filled(last.length, 9.0);
    var next = 0;
    for (var k = 0; k < last.length; k++) {
      final d = (last[k].$2 - const Offset(-.16, -.62)).distance;
      if (d < (last[next].$2 - const Offset(-.16, -.62)).distance) next = k;
    }
    while (slots.length < last.length) {
      slots.add(last[next].$1);
      final at = last[next].$2;
      gap[next] = -1;
      for (var k = 0; k < last.length; k++) {
        if (gap[k] >= 0) gap[k] = math.min(gap[k], (last[k].$2 - at).distance);
      }
      for (var k = 0; k < last.length; k++) {
        if (gap[k] > gap[next]) next = k;
      }
    }
    return TreeShape._(limbs, slots);
  }

  /// How old a tree of [cards] is, 0 to 1. The first ones show the most.
  static double age(double cards) => 1 - math.exp(-(cards + 3) / 42);
}

/// The tree at one moment, its foot at the origin and one unit tall. One
/// pose is kept and set again every frame.
class TreePose {
  TreePose(this.shape)
    : n = shape.limbs.length,
      _off = Float64List(shape.limbs.length),
      _vel = Float64List(shape.limbs.length),
      ax = Float64List(shape.limbs.length),
      ay = Float64List(shape.limbs.length),
      mx = Float64List(shape.limbs.length),
      my = Float64List(shape.limbs.length),
      bx = Float64List(shape.limbs.length),
      by = Float64List(shape.limbs.length),
      g = Float64List(shape.limbs.length),
      w0 = Float64List(shape.limbs.length),
      w1 = Float64List(shape.limbs.length),
      lines = [
        for (final slot in shape.slots) _lineOf(shape, slot),
      ];

  final TreeShape shape;
  final int n;

  /// Every limb is a quadratic curve a–m–b, grown to [g] of its length,
  /// [w0] wide where it leaves its parent and [w1] at its tip.
  final Float64List ax, ay, mx, my, bx, by, g, w0, w1;

  /// How far each limb is bent from its rest, and how fast it swings.
  final Float64List _off, _vel;

  /// The limbs from the trunk out to each twig.
  final List<List<int>> lines;

  double age = 0, size = 1;

  static List<int> _lineOf(TreeShape shape, int limb) {
    final out = <int>[];
    for (var i = limb; i >= 0; i = shape.limbs[i].parent) {
      out.add(i);
    }
    return out.reversed.toList(growable: false);
  }

  static const _wood = [.064, .036, .0195, .0108, .0062, .0040, .0026];

  double x(int i, double u) {
    final q = 1 - u;
    return ax[i] * q * q + mx[i] * 2 * u * q + bx[i] * u * u;
  }

  double y(int i, double u) {
    final q = 1 - u;
    return ay[i] * q * q + my[i] * 2 * u * q + by[i] * u * u;
  }

  double facing(int i, double u) => u >= 1
      ? math.atan2(by[i] - my[i], bx[i] - mx[i])
      // Where a quadratic is heading at u.
      : math.atan2(
          (1 - u) * (my[i] - ay[i]) + u * (by[i] - my[i]),
          (1 - u) * (mx[i] - ax[i]) + u * (bx[i] - mx[i]),
        );

  double bend(int i) => _off[i];
  double swing(int i) => _vel[i];
  void push(int i, double by) => _vel[i] += by;

  void set(double age, {double wind = 0, double time = 0}) {
    this.age = age;
    final s = size = .50 + .50 * treeEase(age);
    final thick = .42 + .58 * age;
    for (var i = 0; i < n; i++) {
      final l = shape.limbs[i];
      final p = l.parent;
      final grown = treeEase(((age - l.birth) / .30).clamp(0.0, 1.0));
      final at = g[i] = p < 0 || g[p] > .6 ? grown : 0;
      if (at <= 0) continue;
      final fx = ax[i] = p < 0 ? 0 : x(p, l.at);
      final fy = ay[i] = p < 0 ? 0 : y(p, l.at);
      final sway =
          wind * (.004 + .013 * l.depth) *
              math.sin(time * 1.9 + l.phase * .35 + fx * 5) +
          wind * .006 * l.depth;
      final facing =
          (p < 0
              ? 0.0
              : l.at >= 1
              ? this.facing(p, 1)
              : math.atan2(by[p] - ay[p], bx[p] - ax[p])) +
          l.turn +
          sway +
          _off[i];
      final half = l.len * at * s * .5;
      final x1 = mx[i] = fx + math.cos(facing + l.bend) * half;
      final y1 = my[i] = fy + math.sin(facing + l.bend) * half;
      bx[i] = x1 + math.cos(facing - l.bend * 1.5) * half;
      by[i] = y1 + math.sin(facing - l.bend * 1.5) * half;
      final k = thick * s * (.35 + .65 * at);
      w0[i] = _wood[l.depth] * k;
      w1[i] = _wood[l.depth + 1] * 1.18 * k;
    }
  }

  /// Lets every bent limb swing back: thick wood barely moves and settles
  /// soon. Returns whether anything still moves.
  bool settle(double dt) {
    final steps = (dt * 120).ceil().clamp(1, 6), h = dt / steps;
    var moving = false;
    for (var i = 0; i < n; i++) {
      var off = _off[i], vel = _vel[i];
      if (off == 0 && vel == 0) continue;
      final d = shape.limbs[i].depth;
      final k = 150.0 - d * 16, c = 5.2 - d * .35, most = .05 + .09 * d;
      for (var j = 0; j < steps; j++) {
        vel += (-k * off - c * vel) * h;
        off += vel * h;
        if (off > most || off < -most) {
          off = off > 0 ? most : -most;
          vel *= -.2;
        }
      }
      if (off.abs() < 2e-4 && vel.abs() < 2e-3) {
        off = vel = 0;
      } else {
        moving = true;
      }
      _off[i] = off;
      _vel[i] = vel;
    }
    return moving;
  }

  /// Where the blossom on [slot] sits and the way its twig faces: out at
  /// the end of its own line of growth, carried on as the twig lengthens.
  (double, double, double) blossom(int slot) {
    final k = slot % lines.length, line = lines[k];
    final u = .74 + .26 * ((k * .618) % 1);
    var px = bx[line[0]], py = by[line[0]], face = -math.pi / 2;
    for (var j = 1; j < line.length; j++) {
      final i = line[j];
      if (g[i] <= 0) break;
      final t = treeEase((g[i] * 2.2).clamp(0.0, 1.0));
      px += (x(i, u) - px) * t;
      py += (y(i, u) - py) * t;
      face = facing(i, u);
    }
    return (px, py, face);
  }

  /// The way light takes from the root to the blossom on [slot].
  List<Offset> way(int slot) {
    final line = lines[slot % lines.length];
    final out = [Offset.zero];
    for (var j = 0; j < line.length; j++) {
      final i = line[j];
      if (g[i] <= 0) break;
      final next = j + 1 < line.length && g[line[j + 1]] > 0
          ? shape.limbs[line[j + 1]].at
          : .9;
      for (var q = 1; q <= 7; q++) {
        out.add(Offset(x(i, next * q / 7), y(i, next * q / 7)));
      }
    }
    final (bx, by, _) = blossom(slot);
    return out..add(Offset(bx, by));
  }
}
