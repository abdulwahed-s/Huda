import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'garden_flowers.dart';
import 'garden_mesh.dart';
import 'light_item.dart';

/// Where the words stand while the garden is open, so no flower covers them.
@immutable
class GardenBlock {
  const GardenBlock(this.height, this.start, this.end);
  final double height, start, end;
}

/// How a kind of work looks: its flower, and its size alone in the garden.
class _Role {
  const _Role(
    this.flower,
    this.color,
    this.height,
    this.scale,
    this.lean,
    this.id,
  );
  final Flower flower;
  final FlowerColor color;
  final double height, scale, lean;
  final int id;
}

const _roles = {
  LightKind.video: _Role(Flower.peony, FlowerColor.main, 244, 1.02, .05, 5),
  LightKind.download: _Role(Flower.spire, FlowerColor.far, 292, 1.10, -.03, 6),
  LightKind.recitation: _Role(
    Flower.poppy,
    FlowerColor.gold,
    222,
    1.12,
    .06,
    7,
  ),
};

/// One of the small flowers round the work. They have fixed places, so
/// nothing ever changes its order.
class _Wild {
  _Wild(
    this.plant,
    this.home,
    this.height,
    this.turn, {
    this.fore = false,
    this.odd = false,
  });
  final GardenPlant plant;
  final double home, height;
  final int turn;
  final bool fore, odd;
  bool wanted = false;
  double? cap;
}

class _Blade {
  _Blade(
    this.x,
    this.y,
    this.height,
    this.lean,
    this.tint, {
    this.fore = false,
  });
  final double x, y, height, lean, tint;
  final bool fore;
}

/// The big flower of one [LightItem].
class GardenJob {
  GardenJob(this.item, this.plant, this.born);
  LightItem item;
  final GardenPlant plant;
  double born;
  double wait = .25, since = 0, beat = 0, seed = 0, again = 0;
  bool leaving = false, placed = false;
  double? spot;

  // The light's own slow values: red, gold, cold, low and how far along.
  double flush = 0;
  double red = 0, gold = 0, cold = 0, low = 0, far = 0, seen = double.nan;

  bool get failed => item.state == LightState.failed && !item.trying;
  bool get done => item.state == LightState.done;
}

enum _BitKind { seed, drop, wet }

class _Bit {
  _Bit(
    this.kind,
    this.x,
    this.y, {
    this.vx = 0,
    this.vy = 0,
    this.size = 1,
    this.job,
  });
  final _BitKind kind;
  final double size;
  final GardenJob? job;
  double x, y, vx, vy, t = 0, left = 99;
  final double phase = math.Random().nextDouble() * 7;
  bool dead = false;
}

class _Fallen {
  _Fallen(
    this.x,
    this.y,
    this.vx,
    this.vy,
    this.size,
    this.cell,
    this.color,
    this.dry,
    this.ground,
    math.Random r,
  ) : turn = r.nextDouble() * 7,
      spin = (r.nextDouble() - .5) * 2.4,
      tilt = r.nextDouble() * 7,
      tumble = 1.1 + r.nextDouble() * 1.6,
      life = 6 + r.nextDouble() * 3;
  double x, y, vx, vy, turn, spin, tilt, tumble, t = 0, lying = 0;
  final double size, dry, ground, life;
  final GardenCell cell;
  final FlowerColor color;
}

class _Finger {
  _Finger(this.x, this.y, this.vx, this.vy, this.down, this.t);
  final double x, y, vx, vy, t;
  final bool down;
}

/// The living garden: what is going on, how it moves and how it is drawn.
///
/// Closed, it is flowers and a curtain of light along the foot of the page.
/// [open] slides the garden up over the page. Everything in front is one call to
/// `drawVertices` with normal blending; nothing here is a picture layer.
class GardenScene {
  GardenScene();

  static const double _base = 62;

  /// The slim band on a reading page.
  static const double strip = 42;

  final GardenMesh _mesh = GardenMesh();
  final math.Random _dice = math.Random();

  /// Each frame that changed the picture.
  final frame = _Signal();

  /// Only when the page moves (opening, closing, dragging).
  final lifted = ValueNotifier<double>(0);

  double _w = 0, _h = 0, _round = 0;
  bool wide = false, quiet = false, rtl = false, _calm = false;
  GardenPalette? _colors;
  GardenBlock? _block;
  double _openTo = 436;

  double _t = 0, _vt = 0, _busy = 0;
  double _lift = 0, _v2 = 0, _speed = 0, _goal = 0, _foot = 0;
  double? _drag;
  double _pull = 0, _pullX = 0, _pullTo = 0, _show = 0, _drift = 0;
  double _air = 0,
      _gust = 0,
      _live = .8,
      _touch = 0,
      _tx = 0,
      _ty = 0,
      _any = 0;
  double _o = 0;
  bool _dirty = true;
  _Finger? _finger;
  final _trail = <(double, double, double)>[];

  final jobs = <GardenJob>[];
  final _gone = <GardenJob>[];
  final _sown = <_Wild>[];

  /// Gold blooms beside the main flower: finished ones not yet seen.
  late final _blooms = [
    for (var i = 0; i < 3; i++)
      GardenPlant(
        id: 400 + i,
        flower: Flower.ranunculus,
        color: FlowerColor.gold,
        y: -8.0 + i * 5,
        scale: 1.25 - i * .08,
        height: const [128.0, 104.0, 84.0][i],
        lean: const [.14, -.16, .24][i],
        rate: .8,
      ),
  ];
  int _readyWas = 0;
  final _wilds = <_Wild>[], _tall = <_Wild>[];
  final _blades = <_Blade>[];
  final _bits = <_Bit>[];
  final _fallen = <_Fallen>[];
  int _seeds = 0, _nextId = 5000;

  ui.Picture? _ghost;
  double _ghostA = 0;

  double get lift => _lift;
  double get openTo => _openTo;
  bool get isOpen => _goal > 0;
  bool get calm => _calm;
  GardenPalette? get colors => _colors;
  int get points => _mesh.points;
  double get _kr => wide ? .34 : .31;

  /// How far open, from 0 to 1.
  double get openness => smooth(0, 300, _lift);

  /// Nothing left to draw and nothing on its way.
  bool get asleep =>
      jobs.isEmpty && _gone.isEmpty && _lift <= 0 && _foot < .5 && _any < .01;

  double get _foreK => _mesh.k > 0 ? _mesh.k : _kr;

  void dispose() {
    _ghost?.dispose();
    lifted.dispose();
    frame.dispose();
  }

  // ------------------------------------------------------------- the place

  void place({
    required Size size,
    required bool wide,
    required bool quiet,
    required bool rtl,
    required bool calm,
    required double round,
    required GardenPalette colors,
  }) {
    final resized = size.width != _w || size.height != _h || this.wide != wide;
    final other = this.quiet != quiet;
    if (!resized &&
        !other &&
        this.rtl == rtl &&
        _calm == calm &&
        identical(_colors, colors)) {
      return;
    }
    if (_calm && !resized) _keepGhost();
    if (resized && size.width != _w || _wilds.isEmpty) {
      _w = size.width;
      _pullX = _w / 2;
      _sow();
    }
    _h = size.height;
    this.wide = wide;
    this.rtl = rtl;
    _round = round;
    _colors = colors;
    if (other) {
      this.quiet = quiet;
      _goal = _lift = _v2 = 0;
      _foot = quiet && jobs.isNotEmpty ? strip : 0;
      for (final w in [..._wilds, ..._sown]) {
        w.cap = null;
      }
    }
    _calm = calm;
    if (other || resized) {
      for (final j in jobs) {
        j.placed = false;
        j.spot = null;
      }
      settle();
    }
    stir();
  }

  /// The words were laid out: how high to open, and what to keep clear.
  void setWords(double openTo, GardenBlock? block) {
    if (_openTo == openTo &&
        _block?.height == block?.height &&
        _block?.end == block?.end) {
      return;
    }
    _openTo = openTo;
    _block = block;
    if (_goal > 0) _goal = openTo;
    stir();
    if (_calm) settle();
  }

  void _sow() {
    _wilds.clear();
    _tall.clear();
    _blades.clear();
    final r = gardenDice(33), w = _w;
    final n = math.min(74, (26 * math.pow(w / 402, .82)).round());
    const kinds = [
      Flower.rose,
      Flower.anemone,
      Flower.tulip,
      Flower.ranunculus,
      Flower.daisy,
      Flower.rose,
      Flower.tulip,
      Flower.anemone,
      Flower.daisy,
      Flower.ranunculus,
    ];
    const tones = [0, 4, 2, 5, 0, 1, 2, 3, 4, 0, 1, 2, 5, 0, 4, 3, 2];
    const colors = [
      FlowerColor.main,
      FlowerColor.cream,
      FlowerColor.near,
      FlowerColor.gold,
      FlowerColor.far,
      FlowerColor.blush,
    ];
    for (var i = 0; i < n; i++) {
      final x = (i + .5 + (r() - .5) * .8) / n * (w + 30) - 15;
      final e = math.min(1.0, (x - w / 2).abs() / (w * .47)), z = r();
      final scale = mix(.82, 1.12, z);
      final h = mix(54, 96, r()) + e * e * mix(30, 150, r());
      final lean = (r() - .5) * .26 + (x - w / 2) / w * .20;
      _wilds.add(
        _Wild(
          GardenPlant(
            id: 100 + i,
            flower: kinds[(i * 7 + 3) % kinds.length],
            color: colors[tones[(i * 5) % tones.length]],
            x: x,
            y: mix(-46, 22, z),
            scale: scale,
            height: h,
            lean: lean,
            rate: .95,
          ),
          x,
          h,
          (e * 14 + r() * 6).round(),
          odd: i.isOdd,
        ),
      );
    }
    final front = [
      (-2.0, 50.0, 66.0, 1.3, Flower.anemone, FlowerColor.blush),
      (46.0, 64.0, 34.0, 1.05, Flower.ranunculus, FlowerColor.gold),
      (w - 36, 62.0, 42.0, 1.1, Flower.rose, FlowerColor.main),
      (w + 4, 48.0, 76.0, 1.35, Flower.daisy, FlowerColor.cream),
    ];
    for (var i = 0; i < 4; i++) {
      final (x, y, h, s, kind, color) = front[i];
      _wilds.add(
        _Wild(
          GardenPlant(
            id: 200 + i,
            flower: kind,
            color: color,
            x: x,
            y: y,
            height: h,
            scale: s,
            lean: x < 100 ? .10 : -.10,
            rate: .95,
          ),
          x,
          h,
          14 + i * 3,
          fore: true,
          odd: (n + i).isOdd,
        ),
      );
    }
    const back = [
      (-.02, 268.0, .16, FlowerColor.main),
      (.07, 214.0, .08, FlowerColor.gold),
      (.975, 190.0, -.02, FlowerColor.blush),
      (1.03, 262.0, -.14, FlowerColor.near),
    ];
    for (var i = 0; i < 4; i++) {
      final (u, h, lean, color) = back[i];
      _tall.add(
        _Wild(
          GardenPlant(
            id: 300 + i,
            flower: i.isOdd ? Flower.tulip : Flower.rose,
            color: color,
            x: w * u,
            y: -58,
            scale: 1.3,
            height: h,
            lean: lean,
            rate: .6,
          ),
          w * u,
          h,
          0,
        ),
      );
    }
    final g = math.min(w, 1500.0) / 402;
    for (var i = 0; i < (110 * g).round(); i++) {
      _blades.add(
        _Blade(
          r() * (w + 40) - 20,
          mix(-46, 26, r()),
          mix(18, 50, r()),
          (r() - .5) * .8,
          r(),
        ),
      );
    }
    for (var i = 0; i < (84 * g).round(); i++) {
      final x = r() * (w + 30) - 15;
      final e = (x - w / 2).abs() / (w / 2);
      _blades.add(
        _Blade(
          x,
          62,
          mix(30, 62, r()) + 22 * e * e * e * r(),
          (r() - .5) * .7,
          r(),
          fore: true,
        ),
      );
    }
    _blades.sort((a, b) => a.y.compareTo(b.y));
  }

  // ------------------------------------------------------------- the work

  /// Draw at full speed for a while: something changed.
  void stir([double seconds = 2.5]) {
    _busy = math.max(_busy, _t + seconds);
    _dirty = true;
  }

  void sync(List<LightItem> items) {
    var changed = false;
    for (final j in [...jobs]) {
      if (items.any((i) => i.kind == j.item.kind && i.id == j.item.id)) {
        continue;
      }
      if (!changed) _keepGhost();
      changed = true;
      _drop(j);
    }
    for (final item in items) {
      final i = jobs.indexWhere((j) => j.item.kind == item.kind);
      if (i < 0) {
        if (!changed) _keepGhost();
        changed = true;
        _add(item);
        continue;
      }
      final j = jobs[i], old = j.item;
      if (old.state == item.state && old.trying == item.trying) {
        if (old.percent != item.percent) _dirty = true;
        j.item = item;
        if (_calm && old.percent != item.percent) settle();
        continue;
      }
      if (!changed) _keepGhost();
      changed = true;
      j.item = item;
      j.since = _t;
      if (j.done) j.plant.sap = 0;
      if (j.failed) j.plant.lost = 0;
      if (item.trying) {
        j.again = 1.5;
        if (!_calm) {
          _bits.add(_Bit(_BitKind.drop, j.plant.x + 4, -_openTo + 40, job: j));
        }
      } else if (old.state == LightState.failed) {
        j.plant.sap = 0;
      }
    }
    final ready = items.fold(0, (n, i) => n + i.ready);
    if (ready != _readyWas) {
      // One more is finished: the light turns gold for a moment.
      if (ready > _readyWas) {
        for (final j in jobs) {
          if (j.item.ready > 0 && !_calm) j.flush = 1.8;
        }
      }
      _readyWas = ready;
      _dirty = true;
      stir(3);
      if (_calm) settle();
    }
    if (!changed) return;
    jobs.sort((a, b) => a.item.kind.index - b.item.kind.index);
    if (jobs.isEmpty) close();
    stir(5);
    if (_calm) settle();
  }

  void _add(LightItem item) {
    final r = _roles[item.kind]!;
    jobs.add(
      GardenJob(
        item,
        GardenPlant(
          id: r.id,
          flower: r.flower,
          color: r.color,
          y: -4,
          height: r.height,
          scale: r.scale,
          lean: r.lean * (rtl ? -1 : 1),
          big: true,
          rate: .9,
          twist: .6,
          phase: 2,
        ),
        _t,
      )..since = _t,
    );
  }

  /// Its flower and its light wait until what falls has [land]ed.
  void holdBack(LightKind kind) {
    for (final j in jobs) {
      if (j.item.kind == kind) {
        j
          ..wait = 1e9
          ..born = 1e9;
      }
    }
  }

  void land(LightKind kind) {
    for (final j in jobs) {
      if (j.item.kind == kind && j.wait > 1e6) {
        j
          ..wait = .02
          ..born = _t
          ..since = _t;
        stir();
      }
    }
  }

  bool awaits(LightKind kind) =>
      jobs.any((j) => j.item.kind == kind && j.wait > 1e6);

  /// Where the flower of [kind] stands on the ground of the closed light.
  double? groundOf(LightKind kind) {
    for (final j in jobs) {
      if (j.item.kind == kind && j.placed) {
        return (_mesh.ox + j.plant.x * _mesh.k).clamp(16.0, _w - 16);
      }
    }
    return null;
  }

  void _drop(GardenJob j) {
    j
      ..leaving = true
      ..plant.wantGrown = 0
      ..plant.rate = 1
      ..plant.wantAlpha = 0
      ..plant.wantDroop = 0
      ..plant.wantShut = math.max(j.plant.wantShut, .5);
    jobs.remove(j);
    _gone.add(j);
  }

  void open() {
    if (jobs.isEmpty) return;
    if (_calm) {
      _keepGhost();
      _lift = _openTo;
      _v2 = 0;
    }
    _goal = _openTo;
    stir();
    if (_calm) settle();
  }

  void close() {
    if (_calm && _lift > 1) {
      _keepGhost();
      _lift = 0;
    }
    if (_goal > 0) stir();
    _goal = 0;
    if (_calm) settle();
  }

  // ------------------------------------------------------------ the finger

  /// The page follows the hand; [rise] is how high it is held.
  void drag(double rise, double x) {
    if (_calm) return;
    final op = _openTo;
    _drag = rise < 0
        ? 0
        : rise > op
        ? op + 46 * (1 - math.exp(-(rise - op) / 90))
        : rise;
    _pullX = x;
    _pullTo = (16 + (_drag! - _lift) * .05).clamp(0, 26).toDouble();
    stir();
  }

  /// Let go: whether the page should come to rest open.
  bool release() {
    _pullTo = 0;
    if (_drag == null) return isOpen;
    _drag = null;
    return _lift + _speed * .18 > _openTo / 2 && jobs.isNotEmpty;
  }

  /// A hand or mouse moves among the open flowers, and they lean away.
  void feel(Offset at, Offset velocity, {required bool down}) {
    final f = _finger;
    _finger = _Finger(
      at.dx,
      at.dy,
      mix(f?.vx ?? 0, velocity.dx.clamp(-1800, 1800).toDouble(), .4),
      mix(f?.vy ?? 0, velocity.dy.clamp(-1800, 1800).toDouble(), .4),
      down,
      _t,
    );
    stir(1);
  }

  void letGo() => _finger = null;

  /// The flower under [at], if any.
  GardenPlant? _near(Offset at) {
    GardenPlant? best;
    var bd = double.infinity;
    for (final p in _plants()) {
      if (p.grown < .3 || !p.placed) continue;
      final dx = _mesh.ox + p.centerX * _mesh.k - at.dx;
      final dy = _mesh.oy + p.centerY * _mesh.k - at.dy;
      final d = math.sqrt(dx * dx + dy * dy);
      final r = math.max(p.big ? 32.0 : 0.0, p.reach * _mesh.k * .95 + 4);
      if (d < r && d < bd) {
        bd = d;
        best = p;
      }
    }
    return best;
  }

  /// A tap in the open garden. Returns the work whose flower was touched;
  /// on bare ground a new flower is planted.
  GardenJob? tap(Offset at) {
    final p = _near(at);
    if (p == null) {
      final x = (at.dx - _mesh.ox) / _mesh.k, y = (at.dy - _mesh.oy) / _mesh.k;
      if (y > -56 && y < 60) _plant(x, y);
      return null;
    }
    for (final j in jobs) {
      if (identical(j.plant, p)) return j;
    }
    if (_calm) return null;
    final side = at.dx < _mesh.ox + p.headX * _mesh.k ? 1 : -1;
    p.nudge(side * 2.4, side * .7);
    if (p.grown > .9) _shed(p, .3);
    stir();
    return null;
  }

  void _plant(double x, double y) {
    const kinds = [
      Flower.rose,
      Flower.daisy,
      Flower.anemone,
      Flower.ranunculus,
      Flower.tulip,
    ];
    final i = _seeds++;
    if (_sown.length > 24) _sown.removeAt(0);
    final h = mix(64, 120, _dice.nextDouble()),
        py = y.clamp(-46, 34).toDouble();
    _sown.add(
      _Wild(
        GardenPlant(
          id: _nextId++,
          flower: kinds[(i * 2 + _dice.nextInt(2)) % 5],
          color: FlowerColor.values[i % 6],
          x: x,
          y: py,
          scale: mix(.9, 1.15, clamp01((y + 46) / 80)),
          height: h,
          lean: (_dice.nextDouble() - .5) * .3,
          rate: 1,
        ),
        x,
        h,
        0,
      ),
    );
    stir();
    if (_calm) settle();
  }

  void _shed(GardenPlant p, [double up = 0]) {
    if (_calm || _fallen.length > 39) return;
    _fallen.add(
      _Fallen(
        p.headX,
        p.headY,
        (_dice.nextDouble() - .3) * 30,
        -10 - 50 * up * _dice.nextDouble(),
        (p.big ? 40 : 20) * p.scale * mix(.8, 1.1, _dice.nextDouble()),
        p.flower == Flower.spire ? GardenCell.rose : p.flower.cell,
        p.color,
        p.dry,
        p.y + 4 + _dice.nextDouble() * 16,
        _dice,
      ),
    );
  }

  Iterable<GardenPlant> _plants() sync* {
    for (final w in _wilds) {
      yield w.plant;
    }
    for (final w in _tall) {
      yield w.plant;
    }
    for (final w in _sown) {
      yield w.plant;
    }
    yield* _blooms;
    for (final j in _gone) {
      yield j.plant;
    }
    for (final j in jobs) {
      yield j.plant;
    }
  }

  // ---------------------------------------------------------------- time

  /// Less motion: the old picture fades over the new, already settled one.
  void _keepGhost() {
    if (!_calm || _mesh.points == 0 || GardenSheet.ready == null) return;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    paintAir(canvas);
    _mesh.draw(canvas, GardenSheet.ready!);
    _ghost?.dispose();
    _ghost = recorder.endRecording();
    _ghostA = 1;
    _dirty = true;
  }

  void settle() {
    for (var i = 0; i < 150; i++) {
      _step(1 / 25, true);
    }
    lifted.value = _lift;
    _dirty = true;
  }

  /// Moves everything on by [dt] seconds and repaints.
  void tick(double dt) {
    // Slow frames take several steps: springs need short ones.
    for (var left = math.min(dt, .15); left > .0005; left -= .05) {
      _step(math.min(left, .05), false);
    }
    lifted.value = _lift;
    final still = _calm && !_dirty && _ghostA <= 0 && _lift == _goal;
    _dirty = false;
    if (!still) frame.notify();
  }

  /// At rest nothing moves fast, and half the redraws will do.
  bool get resting => _t >= _busy && _lift <= .5 && _goal <= 0;

  /// Nothing moves at all: no redraws are needed until something changes.
  bool get still =>
      asleep || _calm && !_dirty && _ghostA <= 0 && _lift == _goal;

  void _step(double dt, bool quick) {
    if (!quick) {
      _t += dt;
      if (_ghostA > 0) _ghostA = math.max(0, _ghostA - dt / .28);
    }
    if (!_calm) _vt += dt;
    final vt = _vt, was = _lift;
    if (_drag != null) {
      _lift = ease(_lift, _drag!, 26, dt);
    } else {
      final k = _goal > _lift ? 46.0 : 60.0;
      _v2 += ((_goal - _lift) * k - _v2 * 2 * math.sqrt(k)) * dt;
      _lift += _v2 * dt;
      if (_lift < 0) _lift = _v2 = 0;
      if ((_goal - _lift).abs() < .3 && _v2.abs() < 3) {
        _lift = _goal;
        _v2 = 0;
      }
    }
    _speed = (_lift - was) / math.max(dt, .001);
    if (_drag != null) _v2 = _speed;
    _pull = ease(_pull, _pullTo, 9, dt);
    final foot = quiet && jobs.isNotEmpty
        ? strip * (1 - smooth(0, 300, _lift))
        : 0.0;
    _foot = ease(_foot, foot, _lift > 1 ? 40 : 5, dt);
    _any = ease(_any, jobs.isNotEmpty ? 1 : openness, 5, dt);
    if (_ready && !asleep) _grow(dt, vt, quick);
  }

  bool get _ready => _colors != null && _w > 0;

  void _grow(double dt, double vt, bool quick) {
    final o = openness, w = _w, f = _finger, m = _mesh;
    GardenJob? song;
    var alive = 0.0, done = false;
    for (final j in jobs) {
      if (j.item.kind == LightKind.recitation) song = j;
      alive += (1 - j.plant.dry) * (1 - j.plant.wan * .6);
      done = done || j.done;
    }
    final sings =
        song != null && song.item.state == LightState.working && !_calm;
    _air = ease(_air, sings ? 1 : 0, 1.2, dt);
    _gust = ease(_gust, 0, .7, dt);
    _live = ease(_live, jobs.isEmpty ? .8 : alive / jobs.length, 2, dt);
    _touch = ease(_touch, f != null && o > .2 && !_calm ? 1 : 0, 5, dt);
    if (f != null) {
      _tx = f.x;
      _ty = f.y;
    }
    final songX = song?.plant.x ?? 0;
    double wind(double x) => _calm
        ? 0
        : .026 * math.sin(vt * .8 - x * .012) +
              .018 * math.sin(vt * 1.45 - x * .021 + 1) +
              _air *
                  .060 *
                  math.sin(vt * 1.05 - (x - songX).abs() * .011) *
                  (.6 + .4 * math.sin(vt * .23)) +
              _gust * .12 * math.sin(vt * 2.2 - x * .016);
    double push(GardenPlant p) {
      if (f == null || _calm || _t - f.t > .12 || o < .1 || !p.placed) return 0;
      final hx = m.ox + p.headX * m.k, hy = m.oy + p.headY * m.k;
      final ry = m.oy + p.y * m.k;
      final u = ((ry - f.y) / math.max(20, ry - hy)).clamp(0.0, 1.25);
      final dx = mix(m.ox + p.x * m.k, hx, clamp01(u)) - f.x;
      if (dx.abs() > 46 || u > 1.2 || f.y > ry + 30) return 0;
      final q = 1 - dx.abs() / 46;
      return q *
          q *
          (3 - 2 * q) *
          mix(.35, 1, u) *
          (f.vx * .018 + (dx / 12).clamp(-1, 1) * (f.down ? 6 : 2.5));
    }

    final any = jobs.isNotEmpty, kk = _foreK;
    // Where it stands on the screen is eased; its garden place follows.
    for (final q in _wilds) {
      final p = q.plant, x = rtl ? w - q.home : q.home;
      final tx = mix((x - w / 2) * 1.02, x - w / 2, o);
      p.x = w / 2 + tx / kk;
      final cap = _cap(q, x, o);
      q.cap = q.cap == null || quick ? cap : ease(q.cap!, cap, 5, dt);
      final want = any && (!q.fore || o > .3) && !(quiet && o < .1 && q.odd);
      if (want != q.wanted) {
        q.wanted = want;
        p.delay = want && !quick ? .05 + q.turn * .035 : 0;
      }
      p
        ..wantGrown = want ? 1 : 0
        ..rate = want ? .85 : 1.5
        ..clock = vt
        ..step(dt, wind(p.x), push(p));
    }
    for (final q in _tall) {
      final p = q.plant;
      final up = done && jobs.length == 1 && o > .4 && (wide || q.home > w / 2);
      p
        ..x = rtl ? w - q.home : q.home
        ..clock = vt
        ..wantGrown = up ? 1 : 0
        ..rate = up ? .5 : 1.4
        ..step(dt, wind(p.x) * .8, push(p));
    }
    for (final q in _sown) {
      final p = q.plant, up = o > .05;
      final c = _cap(q, m.ox + p.x * m.k, o);
      q.cap = q.cap == null ? c : ease(q.cap!, c, 5, dt);
      p
        ..wantGrown = up ? 1 : 0
        ..rate = up ? 1 : 1.6
        ..clock = vt
        ..step(dt, wind(p.x), push(p));
    }
    if (_lift <= 0 && _goal <= 0) _sown.removeWhere((q) => q.plant.grown < .01);
    GardenJob? host;
    for (final j in jobs) {
      if (j.item.ready > 0) host = j;
    }
    for (final (i, p) in _blooms.indexed) {
      if (host != null) {
        final side = const [1.0, -1.0, 1.75][i] * (rtl ? -1 : 1);
        final x = host.plant.x + side * mix(26, 58, o) / kk;
        p.x = p.grown < .02 || quick ? x : ease(p.x, x, 6, dt);
      }
      final up = host != null && i < host.item.ready;
      p
        // Closed, they stand out above the small flowers.
        ..height =
            const [128.0, 86.0, 84.0][i] * mix(const [2.0, 2.5, 2.2][i], 1, o)
        ..scale = (1.25 - i * .08) * mix(1.25, 1, o)
        ..wantGrown = up ? 1 : 0
        ..clock = vt
        ..step(dt, wind(p.x), push(p));
    }
    for (final j in _gone) {
      final p = j.plant;
      if (j.spot != null) p.x = w / 2 + j.spot! / kk;
      p
        ..clock = vt
        ..step(dt, wind(p.x), 0);
    }
    _gone.removeWhere((j) => j.plant.grown < .01 || j.plant.alpha < .01);
    for (var i = 0; i < jobs.length; i++) {
      _tend(jobs[i], i, dt, vt, quick, o, wind, push);
    }
    _stepBits(dt, vt);
    _show = ease(_show, done && !quiet && _lift > 250 ? 1 : 0, 1.6, dt);
    _drift = _calm
        ? 0
        : ease(
            _drift,
            f != null && wide ? (w / 2 - f.x) / w : math.sin(vt * .15) * .12,
            1.6,
            dt,
          );
  }

  void _tend(
    GardenJob j,
    int i,
    double dt,
    double vt,
    bool quick,
    double o,
    double Function(double) wind,
    double Function(GardenPlant) push,
  ) {
    final p = j.plant..clock = vt, kind = j.item.kind;
    final first = !j.placed || quick;
    final tx = _slot(i) - _w / 2;
    j.spot = j.spot == null || quick ? tx : ease(j.spot!, tx, 8, dt);
    p.x = _w / 2 + j.spot! / _foreK;
    final (h, s) = _stance(j);
    p
      ..height = first ? h : ease(p.height, h, 6, dt)
      ..scale = first ? s : ease(p.scale, s, 6, dt)
      ..lean = ease(
        p.lean,
        _roles[kind]!.lean * (rtl ? -1 : 1),
        first ? 40 : 3,
        dt,
      );
    j.placed = true;
    if (j.wait > 0) {
      j.wait -= dt;
      if (j.wait <= 0) p.sap = 0;
      return;
    }
    if (j.again > 0) j.again -= dt;
    if (j.flush > 0) j.flush -= dt;
    final state = j.item.state;
    // Trying again: it stands up once the water has reached it.
    final bad = state == LightState.failed && !(j.item.trying && j.again < .85);
    final on = state == LightState.working || (j.item.trying && !bad);
    p
      ..wantDroop = bad ? 1 : (state == LightState.waiting ? .20 : 0)
      ..wantDry = bad ? 1 : 0
      ..wantWan = state == LightState.waiting ? 1 : 0
      ..wantShut = state == LightState.paused ? .80 : 0
      ..extra = ease(p.extra, state == LightState.done ? 1 : 0, 1.3, dt);
    if (kind == LightKind.video) {
      p.wantGrown = math.max(.06, j.done ? 1 : j.item.progress);
    } else {
      p
        ..wantGrown = 1
        ..rate = .55;
    }
    if (kind == LightKind.download) {
      p.fill = ease(p.fill, j.done ? 1 : j.item.progress, quick ? 20 : 2, dt);
    }
    final sings = kind == LightKind.recitation && on && !_calm;
    p.breathe = ease(p.breathe, sings ? math.sin(vt * math.pi / 3) : 0, 3, dt);
    if (_calm) {
      p.sap = -1;
    } else if (on && kind != LightKind.recitation && p.sap < 0) {
      j.beat += dt;
      if (j.beat > 1.5) {
        j.beat = 0;
        p.sap = 0;
      }
    }
    if (bad) {
      final due = quick ? 4 : ((_t - j.since - .9) / .6).clamp(0, 4).toInt();
      while (p.lost < due) {
        p.lost++;
        if (!quick && o > .2) _shed(p);
      }
    } else {
      p.lost = 0;
    }
    // What is being fetched really comes down from above.
    if (kind == LightKind.download &&
        on &&
        !quiet &&
        !_calm &&
        jobs.length < 2 &&
        o > .3 &&
        (j.seed -= dt) <= 0) {
      j.seed = .55;
      _bits.add(
        _Bit(
          _BitKind.seed,
          p.x + (_dice.nextDouble() - .5) * 170,
          -_lift + 40,
          size: mix(.8, 1.15, _dice.nextDouble()),
          job: j,
        ),
      );
    }
    p.step(dt, wind(p.x) * .8, push(p) * .8);
  }

  void _stepBits(double dt, double vt) {
    final splash = <_Bit>[];
    for (final b in _bits) {
      b.t += dt;
      switch (b.kind) {
        case _BitKind.seed:
          final p = b.job!.plant;
          final ty = p.y - p.height * p.length * mix(.32, 1, p.fill);
          final d = math.max(0.0, ty - b.y);
          b
            ..y += math.min(120, 40 + d * .16) * dt
            ..x +=
                ((p.x - b.x) * (1.1 - math.min(1, d / 420)) * 1.3 +
                    14 * math.sin(b.t * 1.5 + b.phase)) *
                dt
            ..left = d
            ..dead = b.y > ty - 2 || b.job!.leaving;
        case _BitKind.drop:
          b.vy += 900 * dt;
          b.y += b.vy * dt;
          if (b.y > -6) {
            b.dead = true;
            _gust = .5;
            if (!b.job!.leaving) {
              for (var q = 0; q < 5; q++) {
                splash.add(
                  _Bit(
                    _BitKind.wet,
                    b.job!.plant.x,
                    -6,
                    vx: (q - 2) * 26,
                    vy: -70 - _dice.nextDouble() * 40,
                  ),
                );
              }
            }
          }
        case _BitKind.wet:
          b
            ..vy += 320 * dt
            ..x += b.vx * dt
            ..y += b.vy * dt
            ..dead = b.t > .55;
      }
    }
    _bits
      ..removeWhere((b) => b.dead)
      ..addAll(splash);
    for (final p in _fallen) {
      p.t += dt;
      if (p.y >= p.ground && p.vy > 0) {
        p.lying = math.min(1, p.lying + dt * 2);
        continue;
      }
      p
        ..vx += (9 * math.sin(vt * .8 + p.tilt) - p.vx) * dt
        ..vy += (46 + 16 * math.sin(p.t * 2.2 + p.tilt) - p.vy) * dt * 1.8
        ..x += p.vx * dt
        ..y += p.vy * dt
        ..turn += p.spin * dt
        ..tilt += p.tumble * dt;
    }
    _fallen.removeWhere((p) => p.t >= p.life);
  }

  // ------------------------------- where flowers stand, and how tall

  double _slot(int i) {
    final n = jobs.length, w = _w, span = math.min(w, 780.0);
    final col = math.min(w / n, 300.0);
    final open = n == 1
        ? (w - span) / 2 + span * (wide ? .70 : .795)
        : (w - col * n) / 2 + col * (i + .5);
    final rest =
        w *
        (n == 1
            ? .24
            : (n == 2 ? const [.24, .68][i] : const [.18, .50, .82][i]));
    final x = mix(rest, open, smooth(0, .9, _o));
    return rtl ? w - x : x;
  }

  (double, double) _stance(GardenJob j) {
    final r = _roles[j.item.kind]!, z = math.min(1.0, _w / 402);
    final k = wide ? 1.12 : z;
    if (quiet && _o < .02) {
      return j.item.kind == LightKind.download ? (285, 1.25) : (190, 1.4);
    }
    final air = _openTo - (_block?.height ?? 240) - _base - 6;
    if (jobs.length == 1) {
      // A short window (a phone on its side) keeps the flower under its top.
      final top =
          _openTo -
          _base -
          (r.flower == Flower.spire ? 10 : r.flower.radius * k * .8);
      final h = math.min(r.height * k * (quiet ? .94 : 1), math.max(60.0, top));
      return (mix(r.height * k * 1.12, h, _o), r.scale * k * mix(1.04, 1, _o));
    }
    final s = r.scale * (wide ? .82 : .60 * z);
    final h = math.max(
      46.0,
      air - (r.flower == Flower.spire ? 6 : r.flower.radius * s * .86),
    );
    return (mix(r.height * .98, h, _o), mix(r.scale, s, _o));
  }

  double _cap(_Wild q, double x, double o) {
    final b = _block, p = q.plant;
    if (b == null || o < .02) return q.height;
    final at = rtl ? _w - x : x, r = p.flower.radius * p.scale;
    final many = jobs.length > 1;
    final under = many
        ? smooth(b.end + 60, b.end, at) * smooth(b.start - 60, b.start, at)
        : smooth(b.end + 46, b.end + 4, at) *
              smooth(b.start - 70, b.start - 26, at);
    var near = 0.0;
    for (final j in jobs) {
      near = math.max(
        near,
        1 - (_mesh.ox + j.plant.x * _mesh.k - x).abs() / 66,
      );
    }
    final free = math.max(
      20.0,
      (_openTo - b.height - _base + p.y - r - (many ? 40 : 4)) *
          (1 - (many ? .75 : 0) * near),
    );
    final all = math.max(26.0, _openTo - _base + p.y - r - 14);
    return (1 - (q.fore ? 0 : .5 * near)) *
        mix(math.min(q.height, all), math.min(q.height, free), under);
  }

  // ------------------------------------------------------------- drawing

  /// How round the garden's upper corners are.
  double get _turn => math.min(28 * smooth(0, 60, _lift), _lift);

  /// The garden's upper edge: that of a sheet, and straight on a reading
  /// page.
  double edge(double x) {
    final y = _h - _foot - _lift;
    if (quiet) return y;
    final r = _turn, d = (x - _pullX) / 86;
    final c = r - math.min(x, _w - x);
    final corner = c > 0 ? r - math.sqrt(math.max(0, r * r - c * c)) : 0.0;
    return y + corner - _pull * math.exp(-d * d);
  }

  void _camera() {
    final o = openness, over = math.max(0.0, _lift - _openTo), m = _mesh;
    _o = o;
    m.k = mix(quiet ? .118 : _kr, 1 + over * .0009, o);
    m.ox = _w / 2 + _drift * 10 * o - _w / 2 * m.k;
    m.oy = mix(_h + (quiet ? 1 : 4), _h - _base - over * .05, o);
  }

  /// The garden's top edge, side to side, fine where the corners turn.
  void _along(void Function(double x, double y) to) {
    final r = quiet ? 0.0 : _turn;
    for (var i = 0; i <= 12; i++) {
      final x = r * (1 - math.cos(i / 12 * math.pi / 2));
      to(x, edge(x));
    }
    for (var i = 1; i < 40; i++) {
      final x = r + (_w - 2 * r) * i / 40;
      to(x, edge(x));
    }
    for (var i = 12; i >= 0; i--) {
      final x = _w - r * (1 - math.cos(i / 12 * math.pi / 2));
      to(x, edge(x));
    }
  }

  /// What the garden leaves uncovered of the page. The page itself never
  /// moves or changes size.
  Path get pageShape {
    final path = Path()..moveTo(0, 0);
    _along(path.lineTo);
    return path
      ..lineTo(_w, 0)
      ..close();
  }

  /// Draws a little of what only the open garden uses, out of sight, so the
  /// first opening doesn't wait for the graphics chip to learn it.
  static Future<void> warmUp() async {
    final recorder = ui.PictureRecorder(), canvas = Canvas(recorder);
    const area = Rect.fromLTWH(0, 0, 32, 32);
    const some = [Color(0xFF112233), Color(0x88112233), Color(0x00112233)];
    canvas
      ..save()
      ..clipPath(Path()..addOval(area))
      ..drawRect(
        area,
        Paint()
          ..shader = ui.Gradient.radial(area.center, 16, some, const [
            0,
            .4,
            1,
          ]),
      )
      ..drawRect(
        area,
        Paint()
          ..shader = ui.Gradient.linear(
            area.topLeft,
            area.bottomLeft,
            some,
            const [0, .4, 1],
          ),
      )
      ..restore()
      ..saveLayer(area, Paint()..color = const Color(0x80000000))
      ..drawPath(
        Path()
          ..moveTo(0, 8)
          ..lineTo(16, 12)
          ..lineTo(32, 8),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.7,
      )
      ..restore();
    final picture = recorder.endRecording();
    try {
      (await picture.toImage(32, 32)).dispose();
    } catch (_) {
      // Only a head start.
    } finally {
      picture.dispose();
    }
  }

  /// The soft air behind the open garden.
  void paintAir(Canvas canvas) {
    final p = _colors;
    if (p == null || (_lift <= .5 && _foot <= .5)) return;
    _camera();
    final w = _w, h = _h, dk = p.dark;
    final top = math.max(0.0, h - _foot - _lift - _pull - 4);
    final area = Rect.fromLTRB(0, top, w, h);
    canvas.save();
    canvas.clipRect(area);
    canvas.drawRect(area, Paint()..color = rgbColor(p.page));
    if (_lift > .5) {
      final a = quiet ? smooth(0, 60, _lift) : 1.0;
      final base = dk ? hsl(p.hue, .55, .055) : hsl(p.hue, .60, .945);
      canvas.drawRect(area, Paint()..color = rgbColor(base, a));
      final paint = Paint();
      void blob(double x, double y, double r, Rgb c, double k) {
        if (k * a < .004) return;
        paint.shader = ui.Gradient.radial(
          Offset(x, y),
          r,
          [
            rgbColor(c, k * a),
            rgbColor(c, k * a * .62),
            rgbColor(c, k * a * .16),
            rgbColor(c, 0),
          ],
          const [0, .35, .7, 1],
        );
        canvas.drawRect(
          Rect.fromCircle(center: Offset(x, y), radius: r),
          paint,
        );
      }

      final main = p.tones[FlowerColor.main]!, t = _vt;
      final k = (dk ? .46 : .80) * mix(.35, 1, _live), sc = w > 700 ? 2.2 : 1.0;
      final lights = [
        (main.left, .12, 430.0, 230.0, .13),
        (main.right, .88, 400.0, 250.0, .11),
        (p.tones[FlowerColor.near]!.mid, .34, 300.0, 210.0, .17),
        (p.tones[FlowerColor.far]!.mid, .72, 270.0, 220.0, .15),
        (p.tones[FlowerColor.blush]!.mid, .5, 470.0, 240.0, .09),
        (main.foot, .55, 190.0, 190.0, .12),
      ];
      for (var i = 0; i < lights.length; i++) {
        final (c, u, y, r, v) = lights[i];
        blob(
          w * u + math.sin(t * v * 1.6 + i * 2) * 74 * sc,
          h - y + math.cos(t * v * 1.3 + i) * 46,
          r * sc,
          c,
          k * (i == 5 ? .7 : .8),
        );
      }
      for (final j in [..._gone, ...jobs]) {
        final q = j.plant;
        final on =
            (1 - q.dry) * (1 - q.wan * .7) * smooth(0, .2, q.grown) * q.alpha;
        blob(
          _mesh.ox + q.x * _mesh.k,
          h - 116 - q.height * q.length * .9,
          (150 + 90 * q.bloom) * (1 + q.breathe * .12),
          p.tones[q.color]!.mid,
          (dk ? .34 : .6) * on,
        );
      }
      if (_touch > .01) blob(_tx, _ty, 120, main.foot, (dk ? .4 : .5) * _touch);
      final e = p.leaf.foot;
      final low = dk ? mix3(e, const (0, 0, 0), .45) : mix3(e, p.leaf.tip, .45);
      canvas.drawRect(
        Rect.fromLTRB(0, h - 210, w, h),
        Paint()
          ..shader = ui.Gradient.linear(Offset(0, h - 210), Offset(0, h), [
            rgbColor(e, 0),
            rgbColor(low, (dk ? .88 : .86) * a),
          ]),
      );
      final y = h - _lift - _foot;
      canvas.drawRect(
        Rect.fromLTRB(0, top, w, y + 44),
        Paint()
          ..shader = ui.Gradient.linear(Offset(0, y), Offset(0, y + 44), [
            Color.fromRGBO(6, 20, 22, (dk ? .4 : .14) * smooth(20, 140, _lift)),
            const Color.fromRGBO(6, 20, 22, 0),
          ]),
      );
    }
    canvas.restore();
  }

  /// The page's last lines give way to the light, and its gold edge.
  void paintEdge(Canvas canvas, Color gold) {
    final p = _colors;
    if (p == null) return;
    final fade = quiet ? 0.0 : (1 - openness) * .80 * _any;
    if (fade > .01) {
      final at = Rect.fromLTRB(0, _h - 120, _w, _h);
      canvas.drawRect(
        at,
        Paint()
          ..shader = ui.Gradient.linear(
            at.topLeft,
            at.bottomLeft,
            [
              rgbColor(p.page, 0),
              rgbColor(p.page, fade),
              rgbColor(p.page, fade),
            ],
            const [0, .85, 1],
          ),
      );
    }
    var call = 0.0;
    if (quiet) {
      for (final j in jobs) {
        call = math.max(call, j.red * _call(j));
      }
    } else if (_lift > 1) {
      canvas.drawPath(
        pageShape,
        Paint()..color = Color.fromRGBO(0, 0, 0, smooth(0, 320, _lift) * .32),
      );
    }
    final a = quiet
        ? smooth(8, 40, math.max(_foot, _lift)) * mix(mix(.5, 1, call), 1, _o)
        : smooth(4, 40, _lift);
    if (a < .01) return;
    final line = Path()..moveTo(-2, edge(0) - .4);
    _along((x, y) => line.lineTo(x, y - .4));
    canvas.drawPath(
      line,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.7
        ..color = Color.lerp(
          gold,
          const Color(0xFFFF473D),
          call,
        )!.withValues(alpha: a),
    );
  }

  static final _bx = List<double>.filled(5, 0), _by = List<double>.filled(5, 0);

  /// The living garden in front of everything.
  void paintFront(Canvas canvas, GardenSheet sheet) {
    final p = _colors;
    if (p == null) return;
    _camera();
    final m = _mesh..begin(), o = _o, k = m.k, w = _w;
    if (jobs.isNotEmpty || o > .01 || _gone.isNotEmpty || _any > .01) {
      _curtain(p, o);
      final fine = o > .35, rs = quiet ? 1.25 : 1.05;
      final rh = quiet ? .7 : .58, r0 = quiet ? 20 : 26;
      for (final q in _wilds) {
        q.plant.height = mix(q.height * rh + r0, q.cap ?? q.height, o);
      }
      for (final q in _sown) {
        q.plant.height = q.cap ?? q.height;
      }
      final list = [
        for (final q in _wilds) (q.plant, true),
        for (final q in _tall) (q.plant, false),
        for (final q in _sown) (q.plant, false),
        for (final p in _blooms)
          if (p.grown > .01) (p, false),
        for (final j in _gone) (j.plant, false),
        for (final j in jobs) (j.plant, false),
      ]..retainWhere((e) => e.$1.grown > .004);
      list.sort((a, b) => a.$1.z.compareTo(b.$1.z));
      var bi = 0;
      for (final (plant, wild) in list) {
        while (bi < _blades.length && _blades[bi].y <= plant.y) {
          _blade(_blades[bi++], p, o);
        }
        if (wild) {
          final s = plant.scale;
          plant
            ..scale = s * mix(rs, 1, o)
            ..draw(m, p, fine: fine)
            ..scale = s;
        } else {
          plant.draw(m, p, fine: fine);
        }
      }
      while (bi < _blades.length) {
        _blade(_blades[bi++], p, o);
      }
      _mist(p, o);
      _drawFallen(p);
      _drawBits(p);
      _heartPlate();
      final ox = m.ox, oy = m.oy;
      m
        ..k = 1
        ..ox = 0
        ..oy = 0;
      _finish(p, o);
      m
        ..k = k
        ..ox = ox
        ..oy = oy;
    }
    canvas.save();
    if (quiet) canvas.clipRect(Rect.fromLTRB(0, _h - _foot - _lift + 1, w, _h));
    m.draw(canvas, sheet);
    canvas.restore();
    if (_ghostA > 0 && _ghost != null) {
      canvas.saveLayer(
        Offset.zero & Size(_w, _h),
        Paint()..color = Color.fromRGBO(0, 0, 0, smooth(0, 1, _ghostA)),
      );
      canvas.drawPicture(_ghost!);
      canvas.restore();
    }
  }

  void _blade(_Blade b, GardenPalette p, double o) {
    final vis =
        (b.fore ? smooth(.35, .7, o) : 1) *
        _any *
        (b.tint > .55 && !quiet ? smooth(.1, .5, o) : 1);
    if (vis < .02) return;
    final m = _mesh, k = m.k, f = _finger, lf = p.leaf;
    var q = b.lean;
    if (!_calm) {
      q +=
          .09 * math.sin(_vt - b.x * .014) +
          _air * .11 * math.sin(_vt * 1.05 - b.x * .011);
    }
    if (f != null && _touch > .05) {
      final dx = m.ox + b.x * k - f.x;
      if (dx.abs() < 40 && (m.oy + b.y * k - f.y).abs() < 60) {
        q += math.sin(dx / 40 * math.pi) * .8 * _touch;
      }
    }
    final n = o < .35 ? 4 : 5;
    var x = _w / 2 + (b.x - _w / 2) * mix(1.02 / k, 1, o);
    var y = b.fore ? (_h - m.oy) / k + 6 : b.y * mix(.2, 1, o);
    final h = b.height * mix(quiet ? 2.1 : 1.25, 1, o) / (n - 1);
    for (var i = 0; i < n; i++) {
      _bx[i] = x;
      _by[i] = y;
      final r = q * (i + .4) * .42;
      x += math.sin(r) * h;
      y -= math.cos(r) * h;
    }
    final c0 = mix3(lf.foot, lf.mid, .3), c1 = mix3(lf.mid, lf.tip, b.tint);
    m.ribbon(
      GardenCell.stem,
      _bx,
      _by,
      n,
      mix(8, 5.4, o),
      .5,
      vis * .95,
      (u) => (mix3(c0, c1, u), b.fore ? 1 : mix(1, smooth(-.05, .45, u), o)),
    );
  }

  /// No internet: a low mist lies round the plant.
  void _mist(GardenPalette p, double o) {
    if (quiet) return;
    for (final j in jobs) {
      final a = j.plant.wan * smooth(.2, .8, o);
      if (a <= .01) continue;
      for (var i = 0; i < 6; i++) {
        _mesh.quad(
          GardenCell.glow,
          j.plant.x + math.sin(_vt * .22 + i * 1.9) * 80,
          -10 - i * 34 + math.sin(_vt * .4 + i) * 7,
          290 - i * 12,
          110,
          0,
          p.dark ? const (.46, .60, .74) : const (.86, .92, .97),
          a * (p.dark ? .15 : .34) * (1 - i * .09),
        );
      }
    }
  }

  static final _fallAxes = Axes();

  void _drawFallen(GardenPalette p) {
    for (final q in _fallen) {
      final al = smooth(0, .3, q.t) * smooth(q.life, q.life - 1.4, q.t);
      _fallAxes.face(q.turn, mix(math.sin(q.tilt) * 1.2, 1.35, q.lying));
      _mesh.petal(
        q.cell,
        q.x,
        q.y,
        _fallAxes,
        0,
        .5,
        .8,
        q.size,
        q.size * .9,
        .16,
        0,
        p.tones[q.color]!,
        p.light,
        3,
        3,
        0,
        al,
        q.dry,
        p.dead,
        0,
        0,
      );
    }
  }

  void _drawBits(GardenPalette p) {
    final f = p.tones[FlowerColor.far]!;
    for (final b in _bits) {
      switch (b.kind) {
        case _BitKind.seed:
          final a = smooth(0, .5, b.t) * smooth(0, 40, b.left), z = b.size;
          _mesh
            ..quad(
              GardenCell.glow,
              b.x,
              b.y - 26 * z,
              14 * z,
              90 * z,
              .10 * math.sin(b.t * 1.7 + b.phase),
              f.tip,
              .40 * a,
            )
            ..quad(GardenCell.glow, b.x, b.y, 40 * z, 40 * z, 0, f.mid, .50 * a)
            ..quad(
              GardenCell.glow,
              b.x,
              b.y,
              15 * z,
              15 * z,
              0,
              p.dark ? const (1, 1, .94) : f.foot,
              .95 * a,
            );
        case _BitKind.drop:
          _mesh.quad(GardenCell.drop, b.x, b.y, 22, 30, 0, const (
            1,
            1,
            1,
          ), smooth(0, .15, b.t));
        case _BitKind.wet:
          _mesh.quad(GardenCell.drop, b.x, b.y, 7, 8, 0, const (
            1,
            1,
            1,
          ), 1 - b.t / .55);
      }
    }
  }

  /// How clearly words and buttons stand there.
  double get wordsIn => smooth(_openTo * .52, _openTo * .86, _lift);

  /// The heart of the recitation's flower, on the screen.
  Offset? get heart {
    for (final j in jobs) {
      if (j.item.onToggle != null && j.plant.placed) {
        return Offset(
          _mesh.ox + j.plant.centerX * _mesh.k,
          _mesh.oy + j.plant.centerY * _mesh.k,
        );
      }
    }
    return null;
  }

  double get heartIn {
    for (final j in jobs) {
      if (j.item.onToggle != null) {
        return wordsIn * smooth(.2, .8, j.plant.grown);
      }
    }
    return 0;
  }

  void _heartPlate() {
    final q = smooth(_openTo * .55, _openTo * .85, _lift);
    if (q < .01) return;
    for (final j in jobs) {
      if (j.item.onToggle == null) continue;
      final p = j.plant;
      _mesh.quad(
        GardenCell.glow,
        p.centerX,
        p.centerY,
        84,
        84,
        0,
        const (1, .95, .80),
        .92 * q * p.alpha * smooth(.2, .8, p.grown),
      );
    }
  }

  /// The trail at even steps, with its corners rounded.
  List<(double, double, double)> _smoothTrail() {
    const n = 28;
    final along = <double>[0];
    for (var i = 1; i < _trail.length; i++) {
      final (ax, ay, _) = _trail[i - 1];
      final (bx, by, _) = _trail[i];
      along.add(
        along.last + math.sqrt(math.pow(bx - ax, 2) + math.pow(by - ay, 2)),
      );
    }
    var path = <(double, double, double)>[];
    for (var i = 0, j = 1; i < n; i++) {
      final at = along.last * i / (n - 1);
      while (j < _trail.length - 1 && along[j] < at) {
        j++;
      }
      final u = clamp01(
        (at - along[j - 1]) / math.max(.001, along[j] - along[j - 1]),
      );
      final (ax, ay, at0) = _trail[j - 1];
      final (bx, by, at1) = _trail[j];
      path.add((mix(ax, bx, u), mix(ay, by, u), mix(at0, at1, u)));
    }
    for (var pass = 0; pass < 5; pass++) {
      path = [
        path.first,
        for (var i = 1; i < n - 1; i++)
          (
            (path[i - 1].$1 + path[i].$1 * 2 + path[i + 1].$1) / 4,
            (path[i - 1].$2 + path[i].$2 * 2 + path[i + 1].$2) / 4,
            path[i].$3,
          ),
        path.last,
      ];
    }
    return path;
  }

  /// The finger's trail, and a soft light round the screen when it is ready.
  void _finish(GardenPalette p, double o) {
    final f = _finger, main = p.tones[FlowerColor.main]!, m = _mesh;
    if (f != null && o > .2 && !_calm) {
      if (_trail.isEmpty ||
          (_trail.last.$1 - f.x).abs() + (_trail.last.$2 - f.y).abs() > 6) {
        _trail.add((f.x, f.y, _t));
      }
    }
    while (_trail.isNotEmpty &&
        (_t - _trail.first.$3 > .8 || _trail.length > 50)) {
      _trail.removeAt(0);
    }
    if (_trail.length > 3) {
      final path = _smoothTrail(), n = path.length;
      // Far apart, the lights must be stronger to read as one.
      final (ax, ay, _) = path.first;
      final (bx, by, _) = path[n ~/ 2];
      final step = math.sqrt(math.pow(bx - ax, 2) + math.pow(by - ay, 2)) / n;
      final a = .05 + .11 * clamp01(step / 18);
      for (var i = 0; i < n; i++) {
        final u = i / (n - 1);
        final (x, y, t) = path[i];
        final fresh = math.max(0.0, 1 - (_t - t) / .8);
        final w = mix(56, 96, u);
        m.quad(
          GardenCell.glow,
          x,
          y,
          w,
          w,
          0,
          mix3(main.left, main.right, u),
          a * fresh * smooth(0, .5, u) * smooth(1.1, .85, u),
        );
      }
    }
    if (_show < .01) return;
    final gold = p.tones[FlowerColor.gold]!, w = _w, h = _h;
    final r = math.max(44.0, _round), turn = r * math.pi / 2;
    final a0 = w - 2 * r, b0 = h - 2 * r, per = 2 * (a0 + b0) + 4 * turn;
    final cs = [gold.mid, main.mid, gold.tip, main.right], bw = wide ? 64 : 34;
    const n = 96, rows = [(-.6, .46), (.3, .20), (.62, .06), (1.0, 0.0)];
    final sides = [a0, turn, b0, turn, a0, turn, b0, turn];
    m.grid(n + 1, 4, (c, row) {
      var q = c / n * per, s = 0;
      while (s < 7 && q > sides[s]) {
        q -= sides[s++];
      }
      final i = s >> 1;
      double x, y, g = -math.pi / 2 + i * math.pi / 2;
      if (s.isOdd) {
        final (cx, cy) = [(w - r, r), (w - r, h - r), (r, h - r), (r, r)][i];
        g += q / r;
        x = cx + math.cos(g) * r;
        y = cy + math.sin(g) * r;
      } else {
        (x, y) = [
          (r + q, 0.0),
          (w, r + q),
          (w - r - q, h),
          (0.0, h - r - q),
        ][i];
      }
      final z = (c / n * 4 + _vt * .05) % 4, z0 = z.toInt();
      final (d, a) = rows[row];
      return (
        x - math.cos(g) * bw * d,
        y - math.sin(g) * bw * d,
        mix3(cs[z0], cs[(z0 + 1) % 4], smooth(0, 1, z - z0)),
        a * _show,
      );
    });
  }

  // Three soft pulses and a rest, never faster than one and a half a second.
  double _call(GardenJob j) {
    if (_calm) return .86;
    final e = _t - j.since - .8;
    if (e < 0) return smooth(-.8, 0, e) * .4;
    final u = e % 4.4;
    var v = 0.0;
    for (final c in const [.35, 1.05, 1.75]) {
      v = math.max(v, math.exp(-((u - c) / .22) * ((u - c) / .22)));
    }
    final lo = quiet ? .62 : .42;
    return lo + (1 - lo) * v;
  }

  static Rgb _vivid(Rgb c) {
    final g = (c.$1 + c.$2 + c.$3) / 3;
    double f(double v) => math.max(0, g + (v - g) * 1.22);
    final q = (f(c.$1), f(c.$2), f(c.$3));
    final m = math.max(math.max(q.$1, q.$2), math.max(q.$3, .01));
    return (q.$1 / m, q.$2 / m, q.$3 / m);
  }

  /// Red means trouble, so a red or orange app glows gold or pink instead.
  static Rgb _notRed(Rgb c) {
    final (a, g, b) = c;
    final m = math.max(a, math.max(g, b)), d = m - math.min(a, math.min(g, b));
    if (d < .12 || m == b && g >= a) return c;
    final h = m == a
        ? 60 * (g - b) / d
        : m == g
        ? 60 * (b - a) / d + 120
        : 60 * (a - g) / d - 120;
    if (h >= 0 && h < 82) return hsl(mix(33, 43, h / 82), .96, .60);
    return h < 0 && h > -34 ? hsl(314, .85, .60) : c;
  }

  static const _redDark = [(1.0, .16, .20), (1.0, .34, .14), (1.0, .20, .30)];
  static const _redLight = [(.95, .14, .16), (.98, .30, .12), (.92, .12, .26)];
  static const _gold = [(1.0, .72, .20), (1.0, .56, .18), (1.0, .82, .38)];
  static const _iceDark = [(.40, .62, .95), (.52, .74, .95), (.44, .56, .90)];
  static const _iceLight = [(.26, .46, .82), (.36, .60, .86), (.34, .42, .78)];
  static const _song = [(1.0, .74, .26), (.46, .84, .42), (.20, .78, .72)];
  static const _rise = [
    0.0,
    .02,
    .05,
    .09,
    .14,
    .20,
    .27,
    .35,
    .44,
    .54,
    .65,
    .77,
    .89,
    1.0,
  ];

  /// One smooth curtain of light over the whole foot: a small grid of
  /// coloured points, never added on top of itself, so it cannot burn out.
  void _curtain(GardenPalette p, double o) {
    final rest = 1 - smooth(.05, .7, o);
    final from = [...jobs, ..._gone];
    if (from.isEmpty || rest <= .01) return;
    final m = _mesh, k0 = m.k, x0 = m.ox, y0 = m.oy, dk = p.dark, w = _w;
    Rgb deep(Rgb c) =>
        dk ? c : mix3(c, (c.$1 * c.$1, c.$2 * c.$2, c.$3 * c.$3), .62);
    final lights = [
      for (final j in from) _glow(j, p, deep, x0 + j.plant.x * k0),
    ];
    var all = 0.0;
    for (final g in lights) {
      all = math.max(all, g.red);
    }
    final n = wide ? 84 : 44, sp = w * (lights.length > 1 ? .20 : .5);
    final top = quiet ? strip * .98 : (wide ? 285 : 232) * (dk ? 1 : .94);
    final peak =
        (dk ? .94 : .74) * (quiet ? mix(.82, dk ? 1.06 : 1.30, all) : 1);
    final fall = quiet ? mix(1.8, .75, all) : 1.8;
    m
      ..k = 1
      ..ox = 0
      ..oy = 0;
    var c = const (0.0, 0.0, 0.0), c2 = c;
    var strength = 0.0, high = 0.0, white = 0.0;
    m.grid(n + 1, _rise.length, (col, row) {
      final x = w * col / n;
      if (row == 0) {
        final z = x / 402;
        var sum = 0.0, k = 0.0, h = 0.0;
        white = 0;
        c = c2 = const (0, 0, 0);
        for (final g in lights) {
          final q =
              (_bell((x - g.x) / sp) + .02) *
              mix(1, mix(.05, 1, all > .001 ? g.red / all : 1), all) *
              math.max(.02, g.on);
          final y = (z * 1.15 + _vt * .055) % 3, i = y.toInt();
          final s = smooth(0, 1, y - i);
          final here = mix3(g.colors[i], g.colors[(i + 1) % 3], s);
          var kk = g.k, hh = g.h * mix(.80, 1.10, _bell((x - g.x) / (w * .30)));
          if (g.run >= 0) {
            // The light runs along the ground into the flower.
            for (var r = 0; r < 2; r++) {
              final v = (g.run + r / 2) % 1, e = v * v * (3 - 2 * v);
              final sn = math.sin(v * math.pi);
              final b =
                  _bell(
                    (x - mix(r == 1 ? -60 : w + 60, g.x, e)) /
                        (wide ? 130 : 46),
                  ) *
                  sn *
                  sn;
              hh += (wide ? .09 : .15) * b;
              kk += .16 * b;
              white = math.max(white, b);
            }
          }
          if (g.wave > 0 && g.wave < 1) {
            final b =
                _bell(((x - g.x).abs() - w * g.wave) / 70) *
                math.sin(g.wave * math.pi);
            hh += .34 * b;
            kk += .26 * b;
            white = math.max(white, b);
          }
          sum += q;
          k += kk * q;
          h += hh * q;
          final up = mix3(
            mix3(g.colors[(i + 1) % 3], g.colors[(i + 2) % 3], s),
            g.red > .5 ? const (.86, .06, .24) : const (1, .40, .10),
            math.max(g.red, g.gold),
          );
          c = (c.$1 + here.$1 * q, c.$2 + here.$2 * q, c.$3 + here.$3 * q);
          c2 = (c2.$1 + up.$1 * q, c2.$2 + up.$2 * q, c2.$3 + up.$3 * q);
        }
        strength = math.min(1.06, k / sum);
        high = h / sum;
        if (quiet) {
          high = math.min(1, high);
        } else {
          high *=
              1 +
              .13 * math.sin(z * 4.1 + _vt * .55) +
              .08 * math.sin(z * 8.3 - _vt * .41);
        }
        c = (c.$1 / sum, c.$2 / sum, c.$3 / sum);
        c2 = (c2.$1 / sum, c2.$2 / sum, c2.$3 / sum);
      }
      final v = _rise[row], rim = math.exp(-v * 20);
      final a = math.min(
        1.0,
        peak * strength * rest * math.pow(1 - v, fall) * smooth(0, .25, 1 - v),
      );
      return (
        x,
        _h - v * high * top,
        mix3(mix3(c, c2, .75 * smooth(.05, .7, v)), const (
          1,
          1,
          1,
        ), rim * (dk ? .34 + .42 * white : .10)),
        a,
      );
    });
    m
      ..k = k0
      ..ox = x0
      ..oy = y0;
  }

  static double _bell(double v) => math.exp(-v * v);

  _Glow _glow(GardenJob j, GardenPalette p, Rgb Function(Rgb) deep, double x) {
    final dk = p.dark, plant = j.plant, state = j.item.state;
    final dt = j.seen.isNaN || _calm ? 9.0 : math.min(.05, _t - j.seen);
    j.seen = _t;
    final song = j.item.kind == LightKind.recitation;
    final failed =
        state == LightState.failed && !(j.item.trying && j.again < .85);
    final red = j.red = ease(j.red, failed ? 1 : 0, 4, dt);
    final gold = j.gold = ease(j.gold, j.done || j.flush > 0 ? 1 : 0, 3, dt);
    final cold = j.cold = ease(
      j.cold,
      state == LightState.waiting ? 1 : 0,
      3,
      dt,
    );
    final low = j.low = ease(j.low, state == LightState.paused ? 1 : 0, 3, dt);
    final far = j.far = ease(
      j.far,
      song ? .62 : mix(.40, 1, j.item.progress),
      2,
      dt,
    );
    final call = red > .01 ? _call(j) : 0.0;
    final on = (_calm ? 1 : smooth(0, 1.4, _t - j.born - .2)) * plant.alpha;
    final hue = switch (plant.color) {
      FlowerColor.gold => 40.0,
      FlowerColor.far => p.hue - 38,
      _ => p.hue,
    };
    const spread = [(0.0, .50), (58.0, .60), (-50.0, .54)];
    final colors = [
      for (var i = 0; i < 3; i++)
        mix3(
          mix3(
            mix3(
              song
                  ? deep(_song[i])
                  : deep(
                      _notRed(
                        _vivid(hsl(hue + spread[i].$1, .78, spread[i].$2)),
                      ),
                    ),
              _gold[i],
              gold,
            ),
            dk ? _iceDark[i] : _iceLight[i],
            cold,
          ),
          dk ? _redDark[i] : _redLight[i],
          red,
        ),
    ];
    final k = mix(
      mix(.78, 1, far) *
          (1 - low * (dk ? .46 : .30)) *
          (1 - cold * (dk ? .30 : .12)),
      mix(.46, 1, call),
      red,
    );
    final h = mix(
      mix(.62, 1, far) *
          (1 - low * .42) *
          (1 - cold * .25) *
          (1 + plant.breathe * .10),
      mix(.72, 1.10, call),
      red,
    );
    return _Glow(
      x,
      colors,
      k * on,
      h * mix(.6, 1, on),
      red,
      gold,
      on,
      j.done && !_calm ? (_t - j.since) / 2.8 : -1,
      state == LightState.working && !song && !_calm ? (_t - j.born) / 3.8 : -1,
    );
  }
}

class _Glow {
  const _Glow(
    this.x,
    this.colors,
    this.k,
    this.h,
    this.red,
    this.gold,
    this.on,
    this.wave,
    this.run,
  );
  final double x, k, h, red, gold, on, wave, run;
  final List<Rgb> colors;
}

class _Signal extends ChangeNotifier {
  void notify() => notifyListeners();
}
