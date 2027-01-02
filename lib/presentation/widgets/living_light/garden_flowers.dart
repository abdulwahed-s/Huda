import 'dart:math' as math;
import 'dart:typed_data';

import 'garden_mesh.dart';

enum FlowerColor { main, cream, near, gold, far, blush }

/// Every colour of the garden, from the app's colour and light or dark.
class GardenPalette {
  GardenPalette({
    required this.hue,
    required double saturation,
    required this.dark,
    required this.page,
  }) {
    final h = hue;
    final s = math.max(.5, math.min(.86, saturation * 1.1));
    final sa = math.max(.58, math.min(.80, s * 1.15));
    final z = math.min(.94, sa * 1.18);
    final hues = {
      FlowerColor.main: h,
      FlowerColor.near: h + 30,
      FlowerColor.far: h - 34,
      FlowerColor.gold: 38.0,
      FlowerColor.blush: h > 60 && h < 290 ? 344.0 : h + 22,
      FlowerColor.cream: 42.0,
    };
    for (final MapEntry(key: name, value: q) in hues.entries) {
      final c = name == FlowerColor.cream, g = name == FlowerColor.gold;
      final w = g || c;
      // The heart is a paler, slightly warmer neighbour, never through grey.
      final warmer = (((48 - q) % 360 + 540) % 360 - 180).clamp(-34, 34);
      final core = q + (w ? 6 : warmer * .7);
      tones[name] = dark
          ? PetalTone(
              foot: hsl(q - 16, w ? .74 : z, c ? .50 : (g ? .42 : .34)),
              mid: hsl(q, c ? .60 : z, c ? .78 : (g ? .60 : .55)),
              tip: hsl(q + 14, c ? .80 : .95, c ? .92 : .80),
              left: hsl(q - (w ? 20 : 42), c ? .6 : z, c ? .80 : .62),
              right: hsl(q + (w ? 12 : 48), c ? .7 : z, c ? .88 : .74),
              core: hsl(core, .95, .78),
              halo: hsl(q, z, .52),
              aFoot: .98,
              aMid: .97,
              aTip: .95,
              melt: .85,
            )
          : PetalTone(
              foot: hsl(q - 14, w ? .90 : z, c ? .72 : (g ? .60 : .48)),
              mid: hsl(q + (g ? 3 : 0), w ? .96 : z, c ? .80 : (g ? .68 : .63)),
              tip: hsl(q + 12, .92, c ? .90 : .85),
              left: hsl(q - (w ? 18 : 40), c ? .90 : z, c ? .78 : .66),
              right: hsl(q + (w ? 12 : 46), c ? .90 : z, c ? .87 : .77),
              core: hsl(core, .95, .82),
              halo: hsl(q, .80, .95),
              aFoot: .98,
              aMid: .97,
              aTip: .95,
              melt: .85,
            );
    }
    final lh = mix(136, h > 230 ? h - 150 : h, .30);
    final lMid = dark ? hsl(lh, .46, .30) : hsl(lh, .42, .46);
    final lTip = dark ? hsl(lh - 14, .52, .50) : hsl(lh - 14, .50, .62);
    leaf = PetalTone(
      foot: dark ? hsl(lh + 12, .50, .15) : hsl(lh + 12, .44, .30),
      mid: lMid,
      tip: lTip,
      left: lMid,
      right: lTip,
      aFoot: dark ? .35 : .5,
    );
  }

  final double hue;
  final bool dark;
  final Rgb page;
  final Map<FlowerColor, PetalTone> tones = {};
  late final PetalTone leaf;

  Rgb get dead => dark ? const (.56, .43, .34) : const (.55, .42, .33);
  Rgb get spark => dark ? hsl(42, .90, .74) : hsl(41, .95, .74);
  PetalLight get light => dark
      ? const PetalLight(.84, .26, .20, 0, .68)
      : const PetalLight(.91, .16, .12, -.05, .86);

  PetalTone wan(PetalTone t, double k) => t.paler(
    dark ? const (.62, .74, .86) : const (.60, .70, .80),
    k * (dark ? .60 : .55),
  );
}

class _Ring {
  const _Ring(
    this.n,
    this.open,
    this.curl,
    this.length,
    this.width,
    this.cup,
    this.ruffle,
  );
  final int n;
  final double open, curl, length, width, cup, ruffle;
}

/// The kinds of flower. Rings of petals go from the outside in; [spire] is
/// the tall one, whose bells open from the bottom up.
enum Flower {
  peony(
    82,
    GardenCell.peony,
    47,
    6,
    leaf: GardenCell.lobed,
    leaves: 7,
    leafFrom: .07,
    leafTo: .74,
    leafLength: 84,
    leafWidth: .66,
    leafOpen: 46,
    calyx: 5,
    heart: GardenCell.heartGold,
    heartSize: .26,
    up: .22,
    core: 1,
    rings: [
      _Ring(8, 94, .20, 1, .90, .08, .05),
      _Ring(8, 78, -.06, .94, .86, .12, .06),
      _Ring(7, 60, -.36, .82, .80, .18, .07),
      _Ring(6, 42, -.62, .68, .72, .24, .08),
      _Ring(5, 24, -.80, .54, .62, .30, .08),
      _Ring(3, 11, -.8, .40, .52, .34, .06),
    ],
  ),
  poppy(
    76,
    GardenCell.poppy,
    54,
    7,
    cols: 7,
    leaf: GardenCell.fern,
    leaves: 5,
    leafFrom: .05,
    leafTo: .42,
    leafLength: 92,
    leafWidth: .46,
    leafOpen: 42,
    calyx: 2,
    heart: GardenCell.heartPoppy,
    heartSize: .36,
    up: .06,
    core: .55,
    rings: [
      _Ring(3, 80, -.08, 1, 1.52, .15, .06),
      _Ring(3, 60, -.20, .88, 1.36, .20, .07),
    ],
  ),
  rose(
    36,
    GardenCell.rose,
    52,
    4,
    leaf: GardenCell.lance,
    leaves: 4,
    leafFrom: .20,
    leafTo: .66,
    leafLength: 40,
    leafWidth: .46,
    leafOpen: 48,
    calyx: 5,
    heart: GardenCell.heartGold,
    heartSize: .40,
    up: .05,
    core: .5,
    rings: [_Ring(5, 78, .06, 1, 1.12, .12, .03)],
  ),
  anemone(
    39,
    GardenCell.anemone,
    52,
    4,
    leaf: GardenCell.fern,
    leaves: 4,
    leafFrom: .16,
    leafTo: .58,
    leafLength: 46,
    leafWidth: .74,
    leafOpen: 50,
    heart: GardenCell.heartInk,
    heartSize: .33,
    up: .05,
    core: .25,
    rings: [
      _Ring(5, 84, -.05, 1, .92, .13, .02),
      _Ring(4, 68, -.18, .88, .86, .17, .02),
    ],
  ),
  daisy(
    38,
    GardenCell.ray,
    50,
    3,
    leaf: GardenCell.fern,
    leaves: 4,
    leafFrom: .05,
    leafTo: .40,
    leafLength: 44,
    leafWidth: .40,
    leafOpen: 44,
    calyx: 5,
    heart: GardenCell.heartDome,
    heartSize: .25,
    up: .07,
    core: .2,
    rings: [
      _Ring(13, 90, .14, 1, .32, .07, 0),
      _Ring(11, 78, .06, .90, .30, .09, 0),
    ],
  ),
  tulip(
    58,
    GardenCell.tulip,
    15,
    6,
    leaf: GardenCell.strap,
    leaves: 3,
    leafFrom: .02,
    leafTo: .10,
    leafLength: 116,
    leafWidth: .17,
    leafOpen: 15,
    core: .25,
    rings: [
      _Ring(3, 27, -.52, 1.04, .84, .28, 0),
      _Ring(3, 19, -.46, 1.06, .86, .28, 0),
    ],
  ),
  ranunculus(
    40,
    GardenCell.ranunculus,
    48,
    4,
    leaf: GardenCell.fern,
    leaves: 4,
    leafFrom: .10,
    leafTo: .56,
    leafLength: 42,
    leafWidth: .64,
    leafOpen: 46,
    calyx: 5,
    core: .75,
    rings: [
      _Ring(7, 92, .02, 1, .96, .12, .02),
      _Ring(7, 74, -.28, .88, .88, .18, .02),
      _Ring(6, 56, -.55, .73, .78, .24, 0),
      _Ring(5, 38, -.75, .57, .66, .30, 0),
      _Ring(4, 20, -.85, .41, .54, .34, 0),
    ],
  ),
  spire(
    6,
    GardenCell.bell,
    0,
    0,
    leaf: GardenCell.lobed,
    leaves: 4,
    leafFrom: .06,
    leafTo: .28,
    leafLength: 74,
    leafWidth: .80,
    leafOpen: 52,
    rings: [],
  );

  const Flower(
    this.radius,
    this.cell,
    this.face,
    this.rows, {
    this.cols = 5,
    required this.leaf,
    required this.leaves,
    required this.leafFrom,
    required this.leafTo,
    required this.leafLength,
    required this.leafWidth,
    required this.leafOpen,
    this.calyx = 0,
    this.heart,
    this.heartSize = 0,
    this.up,
    this.core = 0,
    required List<_Ring> rings,
  }) : _rings = rings;

  final double radius, face, leafFrom, leafTo, leafLength, leafWidth, leafOpen;
  final double heartSize, core;
  final double? up;
  final GardenCell cell, leaf;
  final GardenCell? heart;
  final int rows, cols, leaves, calyx;
  final List<_Ring> _rings;
}

class _Leaf {
  _Leaf(
    this.at,
    this.side,
    this.length,
    this.width,
    this.open,
    this.bend,
    this.roll,
  );
  final double at, length, width, open, bend, roll;
  final int side;
}

/// One petal of the flower being drawn; the objects are reused every frame.
class _Petal {
  late GardenCell cell;
  late PetalTone tone;
  double ph = 0, th = 0, curl = 0, length = 0, width = 0, cup = 0, ruffle = 0;
  double alpha = 0, inner = 0;
  int rows = 0, cols = 0, seed = 0;
  double inside = 0, outside = 0;
}

const _deg = math.pi / 180;

/// The mock-up's own dice, so the garden stands where it was approved.
double Function() gardenDice(int seed) {
  var s = seed & 0xFFFFFFFF;
  int times(int a, int b) =>
      (((a >> 16) * b & 0xFFFF) << 16) + (a & 0xFFFF) * b & 0xFFFFFFFF;
  return () {
    s = (s + 0x6D2B79F5) & 0xFFFFFFFF;
    var t = times(s ^ s >> 15, 1 | s);
    t = (t + times(t ^ t >> 7, 61 | t)) & 0xFFFFFFFF ^ t;
    return ((t ^ t >> 14) & 0xFFFFFFFF) / 4294967296;
  };
}

double _hash(double n) {
  final s = math.sin(n * 12.9898) * 43758.5453;
  return s - s.floorToDouble();
}

/// A value that follows its target softly at both ends.
class _Soft {
  _Soft(this.up, this.down);
  final double up, down;
  double value = 0, _mid = 0;
  double target = 0;
  void step(double dt) {
    final k = target > value ? up : down;
    _mid = ease(_mid, target, k, dt);
    value = ease(value, _mid, k, dt);
  }
}

/// One living plant: a springy stem whose flower grows, nods, folds, withers
/// and recovers.
class GardenPlant {
  GardenPlant({
    required this.id,
    required this.flower,
    required this.color,
    this.x = 0,
    this.y = 0,
    this.height = 160,
    this.scale = 1,
    this.lean = 0,
    this.big = false,
    this.rate = 1,
    this.wantGrown = 0,
    double? phase,
    double? twist,
  }) : z = big ? 30 : y,
       _phase = phase ?? _loose.nextDouble() * 7,
       _twist = twist ?? _loose.nextDouble() * 6 {
    final r = gardenDice(id * 77 + 5), n = flower.leaves;
    final tulip = flower == Flower.tulip;
    _leaves = [
      for (var i = 0; i < n; i++)
        () {
          final at = mix(
            flower.leafFrom,
            flower.leafTo,
            (i + .15 + r() * .5) / n,
          );
          final length = tulip
              ? math.max(70.0, height * mix(.5, .72, r()))
              : flower.leafLength * mix(.82, 1.14, r()) * (1 - .30 * i / n);
          final open = (flower.leafOpen + (r() - .5) * 20) * _deg;
          final bend = mix(.35, .95, r());
          return _Leaf(
            at,
            (i + (id & 1)).isOdd ? 1 : -1,
            length,
            flower.leafWidth,
            open,
            bend,
            (r() - .5) * 1.1,
          );
        }(),
    ];
  }

  static final _loose = math.Random();

  final int id;
  final Flower flower;
  final FlowerColor color;
  final bool big;
  final double z, _phase, _twist;
  late final List<_Leaf> _leaves;

  double x, y, height, scale, lean, rate, wantGrown;
  double grown = 0, delay = 0, extra = 0, breathe = 0, fill = 0, clock = 0;
  double alpha = 1, wantAlpha = 1;

  /// Light climbing the stem; under 0 there is none.
  double sap = -1;

  /// Petals that have fallen.
  int lost = 0;
  double _lost = 0;

  final _droop = _Soft(2.6, 3.0), _dry = _Soft(2.0, 2.6);
  final _shut = _Soft(3.4, 3.4), _wan = _Soft(2.6, 2.6);
  double get droop => _droop.value;
  double get dry => _dry.value;
  double get shut => _shut.value;
  double get wan => _wan.value;
  set wantDroop(double v) => _droop.target = v;
  set wantDry(double v) => _dry.target = v;
  set wantShut(double v) => _shut.target = v;
  double get wantShut => _shut.target;
  set wantWan(double v) => _wan.target = v;

  double _bend = 0, _speed = 0, _nod = 0, _nodSpeed = 0, _growth = 0;
  final _xs = Float64List(19), _ys = Float64List(19), _qs = Float64List(19);
  static final _sx = Float64List(7), _sy = Float64List(7);

  /// The end of the stem, and the middle of the flower with its size.
  double headX = 0, headY = 0, _headQ = 0;
  double centerX = 0, centerY = 0, reach = 0;
  bool placed = false;

  double get length => big
      ? .15 + .85 * (1 - math.pow(1 - clamp01(grown / .88), 1.6))
      : 1 - math.pow(1 - clamp01(grown / .78), 2.6).toDouble();

  double get bloom {
    final b = big
        ? math.pow(clamp01((grown - .16) / .84), 1.12) * .84 + extra * .16
        : smooth(.30, 1, grown);
    return clamp01(b * (1 - shut) * (1 - droop * .42));
  }

  void nudge(double nod, double bend) {
    _nodSpeed += nod;
    _speed += bend;
  }

  void step(double dt, double wind, double push) {
    if (delay > 0) {
      delay -= dt;
      return;
    }
    final d = wantGrown - grown, was = _growth;
    final v = (d * 5).clamp(-rate * 1.8, rate).toDouble();
    _growth = was * d < 0 && v * was < 0 ? v : ease(was, v, 7, dt);
    grown = clamp01(grown + _growth * dt);
    if ((wantGrown - grown).abs() < .0015 && _growth.abs() < .02) {
      grown = wantGrown;
      _growth = 0;
    }
    _droop.step(dt);
    _dry.step(dt);
    _shut.step(dt);
    _wan.step(dt);
    _lost = ease(_lost, lost.toDouble(), 2.4, dt);
    alpha = ease(alpha, wantAlpha, 4, dt);
    final st = mix(30, 15, clamp01(height / 320));
    _speed +=
        ((wind * (1 - droop * .7) - _bend) * st - _speed * 3.4 + push) * dt;
    _bend = (_bend + _speed * dt).clamp(-1.1, 1.1);
    _nodSpeed += (-_nod * 42 - _nodSpeed * 5.4 - _speed * 5) * dt;
    _nod = (_nod + _nodSpeed * dt).clamp(-.7, .7);
    if (sap >= 0) {
      sap += dt * .55;
      if (sap > 1.2) sap = -1;
    }
  }

  void _path() {
    const n = 19;
    final len = height * length / (n - 1), side = lean >= 0 ? 1 : -1;
    var px = x, py = y;
    for (var i = 0; i < n; i++) {
      final s = i / (n - 1);
      final q =
          lean * (.4 + s * .8) +
          _bend * math.pow(s, 1.25) * 1.25 +
          .10 * math.sin(s * 4 + _phase) +
          (droop < .001
              ? 0
              : droop * side * 2.45 * math.pow(smooth(.36, 1.06, s), 1.25) +
                    droop * side * .20 * s);
      _xs[i] = px;
      _ys[i] = py;
      _qs[i] = q;
      px += math.sin(q) * len;
      py -= math.cos(q) * len;
    }
    headX = _xs[n - 1];
    headY = _ys[n - 1];
    _headQ = _qs[n - 1] + _nod;
    placed = true;
  }

  double _dryAt(double s) => clamp01(dry * 1.6 - (1 - s) * .6);

  (double, double, double) _at(double f) {
    final i = math.min(17, f.toInt()), t = f - i;
    return (
      mix(_xs[i], _xs[i + 1], t),
      mix(_ys[i], _ys[i + 1], t),
      mix(_qs[i], _qs[i + 1], t),
    );
  }

  /// [fine] uses more triangles, for when the garden is open.
  void draw(GardenMesh to, GardenPalette p, {required bool fine}) {
    if (grown <= .004 || alpha <= .004) return;
    _path();
    final m = p.wan(p.tones[color]!, wan), f = p.wan(p.leaf, wan);
    final a = alpha * smooth(0, big ? .05 : .20, grown);
    final w0 = (big ? 7.4 : 4.3) * scale * mix(.45, 1, length);
    final up = sap >= 0 ? sap * 1.3 - .24 : -9.0;
    _drawLeaves(to, p, f, a, fine, 0);
    final full = fine || big;
    if (!full) {
      for (var i = 0; i < 7; i++) {
        _sx[i] = _xs[i * 3];
        _sy[i] = _ys[i * 3];
      }
    }
    final dead = p.dead, spark = p.spark;
    to.ribbon(
      GardenCell.stem,
      full ? _xs : _sx,
      full ? _ys : _sy,
      full ? 19 : 7,
      w0,
      w0 * .62,
      a,
      (q) {
        var c = mix3(f.foot, f.tip, .25 + .55 * q);
        c = mix3(c, m.mid, smooth(.6, 1, q) * .32);
        c = mix3(c, dead, _dryAt(q) * .9);
        if (up > -1) {
          c = mix3(c, spark, math.exp(-(q - up) * (q - up) * 60) * .85);
        }
        return (c, smooth(-.03, .14, q));
      },
    );
    _drawLeaves(to, p, f, a, fine, 1);
    if (flower == Flower.spire) {
      _drawSpire(to, p, m, f, a);
    } else if (grown > .02) {
      _drawHead(to, p, m, f, a, fine);
    }
    if (up > 0 && up < 1) {
      final (sx, sy, _) = _at(up * 18);
      to.quad(
        GardenCell.glow,
        sx,
        sy,
        62 * scale,
        62 * scale,
        0,
        spark,
        .62 * math.sin(up * math.pi) * a,
      );
    }
  }

  void _drawLeaves(
    GardenMesh to,
    GardenPalette p,
    PetalTone f,
    double a,
    bool fine,
    int odd,
  ) {
    for (var i = odd; i < _leaves.length; i += 2) {
      final l = _leaves[i];
      final born = big
          ? smooth(l.at * .62 - .10, l.at * .62 + .20, grown)
          : smooth(l.at * .55, l.at * .55 + .42, grown);
      if (born < .01) continue;
      final (lx, ly, q) = _at(l.at * 18);
      final d = _dryAt(l.at);
      to.leaf(
        flower.leaf,
        lx,
        ly,
        q +
            l.side * mix(.10, l.open, born) +
            .045 * math.sin(_phase + i * 2.1 + clock * 1.2) +
            _speed * .08 * l.side +
            droop * l.side * .5,
        l.length * scale * mix(.12, 1, born),
        l.length * scale * l.width * mix(.30, 1, born) * (1 - d * .35),
        l.side * (l.bend * born + droop * .9),
        l.roll + d * .5,
        f,
        l.side,
        a * smooth(.01, .10, born),
        d,
        p.dead,
        fine ? 5 : 3,
      );
    }
  }

  static final _pool = <_Petal>[];
  static final _axes = Axes();

  static _Petal _next(int i) {
    if (i == _pool.length) _pool.add(_Petal());
    return _pool[i];
  }

  void _drawHead(
    GardenMesh to,
    GardenPalette p,
    PetalTone m,
    PetalTone f,
    double a,
    bool fine,
  ) {
    final bl = bloom, dr = _dryAt(1), on = (1 - dr) * a, dead = p.dead;
    final size = big
        ? mix(.10, .74, smooth(.03, .62, grown)) + smooth(.3, 1, bl) * .26
        : mix(.06, 1, smooth(.06, .88, grown));
    final r =
        flower.radius *
        scale *
        size *
        (1 - .12 * droop) *
        (1 + extra * (big ? .16 : 0));
    final px = r * to.k;
    if (px < .6) return;
    final ax = _axes
      ..face(
        _headQ,
        (mix(7, flower.face, smooth(0, .8, bl)) + breathe * 3) *
            _deg *
            (1 - droop * .75),
      );
    final x = headX - ax.ax * r * .055, y = headY - ax.ay * r * .055;
    final glow = mix(.3, 1, bl) * on * (1 - wan * .5) * (1 - shut * .3);
    if (glow > .01 && (big || px > 12)) {
      to.quad(
        GardenCell.glow,
        x + ax.ax * r * .3,
        y + ax.ay * r * .3,
        r * 4.6,
        r * 4.6,
        0,
        m.halo,
        (p.dark ? .34 : .62) * glow * (big ? 1 : .5 * smooth(12, 24, px)),
      );
    }
    final lift = mix(flower.up ?? .06, .46, smooth(.1, .75, shut));
    centerX = x + ax.ax * r * lift;
    centerY = y + ax.ay * r * lift;
    reach = r;

    // Gather: the calyx that hugs the bud, then the rings.
    final rings = flower._rings;
    var used = 0;
    final small = math.max(smooth(12, 18, px), 1 - smooth(.3, .7, bl));
    if (small > .01) {
      final n = flower.calyx, two = n < 4, o = smooth(0, .42, bl);
      for (var i = 0; i < n; i++) {
        _next(used++)
          ..cell = GardenCell.lance
          ..ph = i * math.pi * 2 / n + _twist + .3
          ..th = mix(26, 124, o) * _deg + dr * .3
          ..curl = mix(-.95, .5, o)
          ..length = r * mix(.80, .60, o)
          ..width = r * mix(two ? .84 : .56, .34, o)
          ..cup = .14
          ..ruffle = 0
          ..tone = f
          ..rows = 3
          ..cols = 3
          ..alpha = (two ? 1 - smooth(.25, .7, o) : 1) * small
          ..seed = 0
          ..inner = -1;
      }
    }
    var total = 0, j = 0;
    for (final g in rings) {
      total += g.n;
    }
    final hot = 1 + .015 * math.sin(clock * 1.7 + _phase) + breathe * .03;
    final cols = big ? flower.cols : 3;
    final rows = big ? flower.rows : (fine ? math.min(4, flower.rows) : 3);
    final lag = big ? .36 : .16;
    for (var ri = 0; ri < rings.length; ri++) {
      final g = rings[ri];
      final deep = ri < 3 ? 1.0 : smooth(12, 19, px);
      if (deep < .01) {
        j += g.n;
        continue;
      }
      final inn = rings.length > 1 ? ri / (rings.length - 1) : 0.0;
      final tone = m.nearHeart(inn * flower.core);
      for (var i = 0; i < g.n; i++, j++) {
        final gone = clamp01(_lost - j);
        if (gone > .98) continue;
        final h1 = _hash(_twist * 9 + j), h2 = _hash(_twist * 5 + j * 3 + 7);
        final u = j / total, o = smooth(u * lag, u * lag + 1 - lag, bl);
        final ph = i * math.pi * 2 / g.n + ri * 1.02 + _twist + (h1 - .5) * .20;
        _next(used++)
          ..cell = flower.cell
          ..ph = ph
          ..th =
              mix(mix(25, 7, inn), g.open + (h2 - .5) * 10, o) * _deg +
              .026 *
                  (1 + .6 * inn) *
                  math.sin(clock * 1.25 + j * 1.7 + _phase) *
                  bl +
              breathe * .12 * o * (1 - inn * .5) +
              _speed * .05 * math.cos(ph) +
              dr * (.42 + .40 * math.sin(j * 5)) * o
          ..curl =
              mix(mix(-.98, -.42, inn), g.curl, o) +
              dr * (.8 * math.sin(j * 3.3) - .5)
          ..length =
              r *
              mix(mix(1.02, .92, inn), g.length, o) *
              hot *
              (1 - dr * .16) *
              (.95 + .10 * h2)
          ..width = r * mix(math.min(g.width, .98), g.width, o) * (1 - dr * .34)
          ..cup = g.cup + dr * .18
          ..ruffle = big ? g.ruffle * o + dr * .05 : 0
          ..tone = tone
          ..rows = rows
          ..cols = cols
          ..alpha = (1 - gone) * deep
          ..seed = j
          ..inner = inn;
      }
    }

    // Seen from inside: outer to inner. Then the heart. Seen from outside:
    // inner to outer. A petal changes sides only while it is edge-on, faded
    // across, so nothing can jump in front of anything.
    for (var i = 0; i < used; i++) {
      final q = _pool[i], t = q.th + q.curl * .5;
      final rz = ax.uz * math.cos(q.ph) + ax.vz * math.sin(q.ph);
      final nz = -math.cos(t) * rz + math.sin(t) * ax.az;
      final s = math.max(clamp01((nz + .16) / .32), smooth(1.30, 1.62, q.th));
      q
        ..inside = s > .001 ? math.min(1, s * 2) * q.alpha : 0
        ..outside = s < .999 ? math.min(1, (1 - s) * 2) * q.alpha : 0;
    }
    final light = p.light;
    void put(_Petal q, double al) => to.petal(
      q.cell,
      x,
      y,
      ax,
      q.ph,
      q.th,
      q.curl,
      q.length,
      q.width,
      q.cup,
      q.ruffle,
      q.tone,
      light,
      q.rows,
      q.cols,
      r * .03,
      a * al,
      dr,
      dead,
      q.seed,
      q.inner,
    );
    var plug = bl > .3 && px > 9;
    for (var i = 0; i < used; i++) {
      final q = _pool[i];
      if (q.inside <= 0) continue;
      if (plug && q.seed >= rings[0].n) {
        plug = false;
        to.disc(
          GardenCell.glow,
          x + ax.ax * r * .1,
          y + ax.ay * r * .1,
          ax.ux,
          ax.uy,
          ax.vx,
          ax.vy,
          r * .30,
          mix3(m.foot, dead, dr * .8),
          a * smooth(.3, .6, bl),
        );
      }
      put(q, q.inside);
    }
    final hz = smooth(.34, .72, bl), hu = flower.up;
    if (hz > .01 && hu != null) {
      final cx = x + ax.ax * r * hu, cy = y + ax.ay * r * hu;
      to.quad(
        GardenCell.glow,
        cx,
        cy,
        r * 1.25,
        r * 1.25,
        0,
        p.spark,
        .30 * hz * on,
      );
      final t = p.dark ? .94 : 1.0;
      to.disc(
        flower.heart!,
        cx,
        cy,
        ax.ux,
        ax.uy,
        ax.vx,
        ax.vy,
        r * flower.heartSize * mix(.4, 1, hz),
        mix3((t, t, t * .97), dead, dr * .8),
        a * smooth(0, .25, hz),
      );
    }
    for (var i = used - 1; i >= 0; i--) {
      if (_pool[i].outside > 0) put(_pool[i], _pool[i].outside);
    }
  }

  static const _bells = 27;
  late final List<int> _bellOrder = () {
    double depth(int j) => math.cos(j * 2.399 + _twist);
    return [for (var j = 0; j < _bells; j++) j]
      ..sort((a, b) => depth(a).compareTo(depth(b)));
  }();

  void _drawSpire(
    GardenMesh to,
    GardenPalette p,
    PetalTone m,
    PetalTone f,
    double a,
  ) {
    final s = scale, dead = p.dead;
    if (fill > .01) {
      final i = math.min(18, (mix(.30, 1, fill * .5) * 18).toInt());
      to.quad(
        GardenCell.glow,
        _xs[i],
        _ys[i],
        190 * s,
        mix(130, 330, fill) * s * length,
        _qs[i],
        m.halo,
        .30 * (1 - dry) * a * smooth(0, .1, fill),
      );
      centerX = _xs[i];
      centerY = _ys[i];
    } else {
      centerX = headX;
      centerY = headY;
    }
    reach = 40 * s;
    final grownUp = smooth(.04, .5, grown);
    for (final j in _bellOrder) {
      final u = j / (_bells - 1), ph = j * 2.399 + _twist, z = math.cos(ph);
      final (sx, sy, q) = _at(mix(.27, .995, math.pow(u, .92).toDouble()) * 18);
      final r = mix(23, 3, u) * s, si = math.sin(ph), cq = math.cos(q);
      final sq = math.sin(q);
      final o = smooth(0, 1, clamp01((fill * (_bells + 2) - j) / 2.2));
      final d = _dryAt(.25 + u * .75);
      final px = sx + cq * si * r * grownUp;
      final py = sy + sq * si * r * grownUp + d * 9 * s;
      final b = mix(17.5, 7, u) * s * grownUp;
      final lit = .80 + .24 * (z * .5 + .5) - .07 * si;
      var c = u < .5
          ? mix3(m.right, m.mid, u * 2)
          : mix3(m.mid, m.left, u * 2 - 1);
      c = mix3(mix3(c, m.tip, .22), dead, d * .9);
      c = (c.$1 * lit, c.$2 * lit, c.$3 * lit);
      if (o < .99) {
        to.quad(
          GardenCell.bud,
          px,
          py - b * .1,
          b * mix(.75, 1.05, o),
          b * mix(1.25, 1.35, o),
          q + si * mix(1.25, .5, u) + d * si * .8,
          mix3(mix3(f.tip, c, .15 + .75 * o), dead, d * .9),
          a * grownUp * (1 - smooth(.55, 1, o)),
        );
      }
      if (o > .02) {
        final w = b * 2.75 * mix(.25, 1, o) * (1 - d * .35);
        final fz = mix(.42, 1, math.max(0, z * .55 + .45));
        to.disc(
          GardenCell.bell,
          px,
          py + b * .1,
          cq * fz,
          sq * fz,
          -sq * .92 + si * .10,
          cq * .92,
          w * .5,
          c,
          a * math.min(1, o * 1.8),
          ph * .4 + math.sin(clock * 1.3 + j) * .03,
        );
      }
    }
  }
}
