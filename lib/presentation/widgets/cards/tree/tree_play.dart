import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:huda/data/models/cards/card_shelves.dart';
import 'package:huda/data/models/cards/sent_cards.dart';

import 'tree_painter.dart' show TreeArt;
import 'tree_shape.dart';
import 'tree_sky.dart';

/// Where things stand in a scene. Two of these blend as the header opens
/// into the tree's own page.
@immutable
class TreePlace {
  const TreePlace({
    required this.base,
    required this.height,
    required this.horizon,
    required this.sun,
    required this.moon,
    this.foot = 0,
    this.seal,
  });

  /// How far a full crown stands above the foot, over [height].
  static const crown = 1.07;

  /// How wide it is, over [height].
  static const span = 1.52;

  /// The tree's foot, its height, and the far edge of the water.
  final Offset base, sun, moon;
  final double height, horizon;

  /// How far the scene's gilt curve lifts above its bottom edge.
  final double foot;

  /// The envelope's seal, where a sent card's light sets out from.
  final Offset? seal;

  static TreePlace lerp(TreePlace a, TreePlace b, double k) => TreePlace(
    base: Offset.lerp(a.base, b.base, k)!,
    sun: Offset.lerp(a.sun, b.sun, k)!,
    moon: Offset.lerp(a.moon, b.moon, k)!,
    height: lerpDouble(a.height, b.height, k)!,
    horizon: lerpDouble(a.horizon, b.horizon, k)!,
    foot: lerpDouble(a.foot, b.foot, k)!,
    seal: k < .5 ? a.seal : b.seal,
  );

  /// The ground the tree stands on, across the scene.
  double ground(double x) {
    final d = (x - base.dx) / (height * 1.15);
    return base.dy +
        height * .13 * (1 - math.exp(-d * d * 1.5)) +
        1.4 * math.sin(x * .05);
  }

  @override
  bool operator ==(Object other) =>
      other is TreePlace &&
      other.base == base &&
      other.height == height &&
      other.horizon == horizon &&
      other.sun == sun &&
      other.moon == moon &&
      other.foot == foot &&
      other.seal == seal;
  @override
  int get hashCode => Object.hash(base, height, horizon, sun, moon, foot, seal);
}

/// A petal shaken loose. Places are in tree heights from the tree's foot,
/// so they stay where they fell as the scene grows.
class FallenPetal {
  FallenPetal(this.x, this.y, this.vx, this.vy, this.shelf, math.Random r)
    : turn = r.nextDouble() * 6.28,
      spin = (r.nextDouble() - .5) * 5,
      phase = r.nextDouble() * 6.28,
      size = .8 + r.nextDouble() * .5,
      depth = r.nextDouble();
  double x, y, vx, vy, turn, age = 0;
  final double spin, phase, size, depth;
  final CardShelf shelf;

  /// 0 falling, 1 on the grass, 2 on the water.
  int lies = 0;
}

class WaterRing {
  WaterRing(this.x, this.y, this.strength, this.size);
  final double x, y, strength, size;
  double age = 0;
}

class HungLantern {
  HungLantern(this.limb);
  final int limb;
  double turn = 0, swing = 0, lit = 0;

  /// Where it was last drawn, in tree heights.
  double x = 0, y = 0;
}

/// What a finger landed on.
enum TreeGrip { sky, crown, trunk, water, grass }

/// The living scene: the tree's springs, the wind, the petals a hand
/// shakes loose, and the hours it can turn. Painted by `TreePainter`; the
/// header and the tree's page share one, so nothing starts over between
/// them.
class TreePlay extends ChangeNotifier {
  TreePlay({required List<CardShelf> sent, required double count, required this.home, this.still = false})
    : _sent = sent,
      _count = count,
      hour = home;

  final pose = TreePose(TreeShape());

  /// What the painter keeps between frames.
  final art = TreeArt();
  final _random = math.Random();

  /// With reduced motion nothing sways or falls; the sky still follows a
  /// finger, and everything else goes straight to its place.
  bool still;

  late TreePlace place;
  Size size = Size.zero;

  List<CardShelf> _sent;
  double _count;

  /// The occasion of every card sent, oldest first.
  List<CardShelf> get sent => _sent;

  /// How many are in flower. A fraction is a blossom opening.
  double get count => _count;

  /// The hour the sky keeps, and the hour it shows now.
  double home, hour;

  /// 0 to 1 while a hand turns the hours; the sun and moon cross the sky.
  double turning = 0;
  double _held = 0;

  double time = 0, gust = 0;
  double get wind => still ? 0 : .35 * (1 - treeEase(treePart(_quiet, restful - 8, restful))) + math.min(1.6, gust.abs());

  /// A minute with nobody near and the breeze dies down, to spare the
  /// battery. Any touch, or coming back, brings it again.
  static const restful = 60.0;
  double _quiet = 0;
  bool get asleep => _quiet >= restful;
  void wake() => _quiet = 0;

  /// The thread of light on its way to a twig, and the blossom it lights.
  int? thread, lit;
  double threadAt = 0, litAt = 0;

  final petals = <FallenPetal>[];
  final rings = <WaterRing>[];
  var lanterns = <HungLantern>[];
  bool ramadan = false;

  @override
  void dispose() {
    art.forget();
    super.dispose();
  }

  TreeGrip? grip;
  bool _moving = true;

  /// Whether anything moves faster than a breeze.
  bool get busy =>
      grip != null ||
      _moving ||
      thread != null ||
      turning > 0 ||
      hour != home ||
      gust.abs() > .02 ||
      rings.isNotEmpty ||
      petals.any((p) => p.lies == 0);

  void show(List<CardShelf> sent, double count) {
    _sent = sent;
    _count = count;
    wake();
    notifyListeners();
  }

  void light({int? thread, double threadAt = 0, int? lit, double litAt = 0}) {
    this.thread = thread;
    this.threadAt = threadAt;
    this.lit = lit;
    this.litAt = litAt;
    wake();
    notifyListeners();
  }

  void breeze(double by) {
    if (!still) gust = math.max(gust, by);
  }

  static const _whole = 5.0;

  /// The nearest way round from the hour shown to the hour kept.
  double get _behind {
    final d = ((home - hour + _whole / 2) % _whole + _whole) % _whole;
    return d - _whole / 2;
  }

  void tick(double dt) {
    if (!still) time += dt;
    busy ? wake() : _quiet += dt;
    if (grip == TreeGrip.sky && _turned) {
      turning = math.min(1, turning + dt * 3);
    } else if (_held > 0) {
      _held -= dt;
    } else if (turning > 0 || hour != home) {
      final d = _behind;
      if (d.abs() < .02 || still) {
        hour = home;
      } else {
        hour += d * math.min(1, dt * 2.2);
      }
      turning = still ? 0 : math.max(0, turning - dt * .9);
    }
    gust *= math.exp(-dt * 1.6);
    if (gust.abs() < .001) gust = 0;
    _moving = pose.settle(dt);
    _fall(dt);
    for (final r in rings) {
      r.age += dt;
    }
    rings.removeWhere((r) => r.age > ringLife);
    if (ramadan && !still) {
      for (final l in lanterns) {
        l.swing += (-26 * l.turn - 1.1 * l.swing + gust * 2) * dt;
        l.turn += l.swing * dt;
        l.lit *= math.exp(-dt * .7);
      }
    }
    notifyListeners();
  }

  static const ringLife = 2.6, petalLife = 34.0;

  double _groundAt(double u) =>
      (place.ground(place.base.dx + u * place.height) - place.base.dy) /
      place.height;

  void _fall(double dt) {
    final h = place.height, water = (place.horizon - place.base.dy) / h;
    for (final p in petals) {
      p.age += dt;
      if (p.lies == 2) p.x += dt * 4 / h;
      if (p.lies != 0) continue;
      p.vx += (math.sin(time * 2.2 + p.phase) * .087 + gust * .167 - p.vx) * dt * 1.3;
      p.vy += (.113 - p.vy) * dt * 1.6;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.turn += p.spin * dt;
      final g = _groundAt(p.x);
      final wet = g - water > 16 / h && p.x.abs() > .75 && p.depth > .35;
      final land = wet
          ? lerpDouble(water + 12 / h, g - 4 / h, p.depth)!
          : g + p.depth * .20;
      if (p.y >= land && p.vy > 0) {
        p.lies = wet ? 2 : 1;
        p.y = land;
        if (wet) rings.add(WaterRing(p.x, p.y, .6, .35));
      }
    }
    petals.removeWhere((p) => p.age > petalLife || p.y > 2);
  }

  Offset _unit(Offset at) => (at - place.base) / place.height;

  void _shed(int k, double vx, double vy) {
    if (petals.length >= 130) petals.removeAt(0);
    final (x, y, _) = pose.blossom(k);
    petals.add(FallenPetal(
      x,
      y,
      vx * .10 / place.height + (_random.nextDouble() - .5) * .1,
      math.min(.066, vy * .04 / place.height) - .047,
      _sent[k],
      _random,
    ));
  }

  /// The blossoms still on the tree: past its last twig the oldest go.
  int get oldest => math.max(0, _sent.length - SentCards.twigs);

  /// A hand moving through the crown, [by] a step of [dt] seconds, pushes
  /// the limbs it touches; a quick one shakes petals loose.
  void _brush(Offset at, Offset by, double dt, double reach, [double hand = 1]) {
    if (still || dt <= 0) return;
    final v = by / dt * hand, speed = v.distance, beats = math.min(2.0, dt * 60);
    final h = place.height, u = _unit(at), r = reach / h;
    for (var i = 1; i < pose.n; i++) {
      if (pose.g[i] <= 0) continue;
      final dx = pose.bx[i] - u.dx, dy = pose.by[i] - u.dy;
      final near = dx * dx + dy * dy;
      if (near > r * r) continue;
      final d = pose.shape.limbs[i].depth, f = pose.facing(i, 1);
      final across = math.cos(f) * v.dy - math.sin(f) * v.dx;
      pose.push(i, (across * .0062).clamp(-5.0, 5.0) * beats * (1 - math.sqrt(near) / r) * (.25 + .17 * d));
    }
    if (speed > 110) {
      final chance = .10 * math.min(2.4, speed / 380) * beats;
      for (var k = oldest; k < _sent.length && k < _count; k++) {
        if (_random.nextDouble() >= chance) continue;
        final (x, y, _) = pose.blossom(k);
        if ((Offset(x, y) - u).distance < r * .55) _shed(k, v.dx, v.dy);
      }
    }
    gust += (v.dx * .00022).clamp(-.10, .10) * beats;
    _moving = true;
  }

  /// Someone knocks on the trunk.
  void shake() {
    if (still) return;
    for (var i = 1; i < pose.n; i++) {
      if (pose.g[i] > 0) {
        pose.push(i, (_random.nextDouble() - .5) * (1 + pose.shape.limbs[i].depth * 1.5));
      }
    }
    final here = _sent.length - oldest;
    for (var i = 0; i < math.min(26, here * 2); i++) {
      _shed(oldest + _random.nextInt(here), 0, 0);
    }
    gust += .8;
    _moving = true;
  }

  bool _onTree(Offset at, [double reach = 26]) {
    final u = _unit(at), s = pose.size;
    if (Offset(u.dx / (.62 * s), (u.dy + .60 * s) / (.46 * s)).distance > 1.25) {
      return false;
    }
    final r = reach / place.height;
    for (var i = 0; i < pose.n; i++) {
      if (pose.shape.limbs[i].depth < 2 || pose.g[i] <= .3) continue;
      final dx = pose.bx[i] - u.dx, dy = pose.by[i] - u.dy;
      if (dx * dx + dy * dy < r * r) return true;
    }
    return false;
  }

  bool _onLight(Offset at) {
    final now = SkyInk.light(hour);
    return now.day > .3 && (at - place.sun).distance < 34 ||
        now.night > .3 && (at - place.moon).distance < 34;
  }

  /// Whether [at] is on the tree as the eye sees it, gaps between its
  /// branches included.
  bool over(Offset at) {
    final s = pose.size * place.height;
    final d = at - place.base + Offset(0, .62 * s);
    return math.pow(d.dx / (.68 * s), 2) + math.pow(d.dy / (.48 * s), 2) < 1 ||
        gripAt(at) == TreeGrip.trunk;
  }

  TreeGrip gripAt(Offset at) {
    final b = place.base, s = pose.size * place.height;
    if (_onLight(at)) return TreeGrip.sky;
    if ((at.dx - b.dx).abs() < math.max(24, s * .09) && at.dy > b.dy - s * .36 && at.dy < b.dy + 16) {
      return TreeGrip.trunk;
    }
    if (_onTree(at)) return TreeGrip.crown;
    if (at.dy < place.horizon) return TreeGrip.sky;
    return at.dy < place.ground(at.dx) - 2 ? TreeGrip.water : TreeGrip.grass;
  }

  double _run = 0;
  bool _turned = false;

  void down(Offset at) {
    wake();
    grip = gripAt(at);
    _run = 0;
    _turned = false;
    if (grip == TreeGrip.water) _ring(at, 1, 1);
  }

  void _ring(Offset at, double strength, double size) {
    if (still || rings.length > 24) return;
    final u = _unit(at);
    rings.add(WaterRing(u.dx, u.dy, strength, size));
  }

  /// The finger moved. Turning the sky waits for [turn], so a finger that
  /// is only scrolling the page never moves the sun.
  void move(Offset at, Offset by, double dt) {
    _run += by.distance;
    final h = place.height;
    switch (grip) {
      case TreeGrip.crown:
        _brush(at, by, dt, math.max(56, h * .24));
      case TreeGrip.sky when _onTree(at, 20):
        _brush(at, by, dt, 40, .5);
      case TreeGrip.trunk when _run > 12:
        _brush(at - Offset(0, h * .5 * pose.size), by, dt, h * .6);
      case TreeGrip.water when _run > 26:
        _ring(Offset(at.dx, at.dy.clamp(place.horizon + 10, math.max(place.horizon + 10, place.ground(at.dx) - 3))), .8, .6);
        _run = 0;
      default:
    }
  }

  /// A mouse brushes the leaves just by passing.
  void hover(Offset at, Offset by, double dt) {
    wake();
    if (_onTree(at)) _brush(at, by, dt, math.max(46, place.height * .18), .55);
  }

  void turn(double dx) {
    if (grip != TreeGrip.sky || size.width <= 0) return;
    _turned = true;
    hour = SkyInk.wrap(hour + dx / (size.width * .34));
    if (still) notifyListeners();
  }

  void up() {
    final turned = grip == TreeGrip.sky && _turned;
    grip = null;
    _turned = false;
    if (!turned) return;
    _held = 2.2;
    if (still) {
      hour = home;
      notifyListeners();
    }
  }

  /// Whether a tap set a lantern swinging.
  bool nudge(Offset at) {
    if (!ramadan) return false;
    final u = _unit(at), r = 26 / place.height;
    for (final l in lanterns) {
      if ((Offset(l.x, l.y) - u).distance > r) continue;
      l
        ..swing += 2.4
        ..lit = 1;
      return true;
    }
    return false;
  }

  /// The blossom under a tap; [sent]'s length is the bud that waits.
  int? blossomAt(Offset at, [double reach = 36]) {
    final u = _unit(at);
    var near = reach / place.height;
    int? hit;
    for (var k = oldest; k <= _sent.length; k++) {
      final (x, y, _) = pose.blossom(k);
      final d = (Offset(x, y) - u).distance;
      if (d < near) (near, hit) = (d, k);
    }
    return hit;
  }

  /// Lanterns hang from the lowest boughs, clear of the flowers, and keep
  /// to their boughs while the tree moves.
  int _hungFor = -1;
  void hang() {
    if (!ramadan) {
      lanterns = const [];
      _hungFor = -1;
      return;
    }
    final age = (pose.age * 40).round();
    if (age == _hungFor) return;
    _hungFor = age;
    final low = [
      for (var i = 0; i < pose.n; i++)
        if (pose.shape.limbs[i].depth == 2 && pose.g[i] > .9) i,
    ]..sort((a, b) => pose.y(b, .7).compareTo(pose.y(a, .7)));
    final hung = <int>[];
    for (final i in low) {
      final at = Offset(pose.x(i, .7), pose.y(i, .7));
      if (hung.length < 4 &&
          at.dx.abs() > .09 * pose.size &&
          hung.every((o) => (Offset(pose.x(o, .7), pose.y(o, .7)) - at).distance > .13 * pose.size)) {
        hung.add(i);
      }
    }
    lanterns = [
      for (final i in hung)
        lanterns.where((l) => l.limb == i).firstOrNull ?? HungLantern(i),
    ];
  }
}
