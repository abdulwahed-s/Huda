part of 'envelope.dart';

const _crimson = Color(0xffa3243a), _moss = Color(0xff3f6b3a), _pearl = Color(0xfffffaee);

/// The papers of the five dresses made by hand: cloth, binding, silk, mist
/// and rain. They keep their colours in every palette, as the cards do.
EnvelopeInk _crafted(EnvelopeDress d, Color Function(int v) p) => switch (d) {
  EnvelopeDress.dear => EnvelopeInk(
    dress: d,
    deep: p(0xff93a67c),
    body: p(0xffbccaa3),
    lift: p(0xffdae4c6),
    gold: const Color(0xff7f8d57),
    goldDark: const Color(0xff4c5a2e),
    wax: _pearl,
    ivory: p(0xfffffaee),
    shadow: const Color(0xff28331a),
    onPaper: const Color(0xff222f12),
    onPaperQuiet: const Color(0xff243113),
  ),
  EnvelopeDress.prophets => EnvelopeInk(
    dress: d,
    deep: const Color(0xff45180f),
    body: const Color(0xff78321f),
    lift: const Color(0xff9d4c30),
    gold: const Color(0xffe3b863),
    goldDark: const Color(0xff6f4312),
    wax: const Color(0xffe3b863),
    ivory: const Color(0xfffff1d6),
    shadow: const Color(0xff230b06),
    onPaper: const Color(0xfffff4e2),
    onPaperQuiet: const Color(0xfff7dba4),
  ),
  EnvelopeDress.loved => EnvelopeInk(
    dress: d,
    deep: const Color(0xff5c0c20),
    body: const Color(0xff9a1c37),
    lift: const Color(0xffc33c52),
    gold: const Color(0xffe8b96b),
    goldDark: const Color(0xff7d4a16),
    wax: const Color(0xffe8b96b),
    ivory: const Color(0xfffff3e6),
    shadow: const Color(0xff32040f),
    onPaper: const Color(0xfffff4ec),
    onPaperQuiet: const Color(0xffffdcc6),
  ),
  EnvelopeDress.heavy => EnvelopeInk(
    dress: d,
    deep: p(0xff7f9cab),
    body: p(0xffaec5d0),
    lift: p(0xffd3e1e7),
    gold: const Color(0xff6f8c9a),
    goldDark: const Color(0xff3d5866),
    wax: p(0xffe9f0f2),
    ivory: p(0xfff6fafa),
    shadow: const Color(0xff1b3440),
    onPaper: const Color(0xff102c39),
    onPaperQuiet: const Color(0xff14313e),
  ),
  EnvelopeDress.sky => EnvelopeInk(
    dress: d,
    deep: const Color(0xff1b3f52),
    body: const Color(0xff32627a),
    lift: const Color(0xff5b8ca3),
    gold: const Color(0xffc3dde8),
    goldDark: const Color(0xff24485a),
    wax: const Color(0xffbfe2f0),
    ivory: const Color(0xfff3fbff),
    shadow: const Color(0xff0c2430),
    onPaper: const Color(0xffffffff),
    onPaperQuiet: const Color(0xffe6f4fa),
  ),
  _ => throw ArgumentError.value(d),
};

/// Their cuts, prints, linings and closures.
extension _Crafts on EnvelopeArt {
  static const made = {EnvelopeDress.dear, EnvelopeDress.prophets, EnvelopeDress.loved, EnvelopeDress.heavy, EnvelopeDress.sky};

  /// The flap from [l], [y] round to [r], [y]; the path is closed after.
  void _craftCut(Path path, double l, double r, double y, double tip) {
    final d = tip - y, half = (r - l) / 2;
    switch (dress) {
      case EnvelopeDress.dear:
        // A cloth folded straight over, its corners turned.
        final k = half * .05, q = d * .10, low = y + d * _hem;
        path
          ..lineTo(l + k, low - q)
          ..quadraticBezierTo(l + k * 1.1, low, l + k + q, low)
          ..lineTo(r - k - q, low)
          ..quadraticBezierTo(r - k * 1.1, low, r - k, low - q)
          ..lineTo(r, y);
      case EnvelopeDress.prophets:
        // The fore-edge flap of an old binding.
        final side = y + d * .30, s = half * .05;
        path
          ..lineTo(l, side)
          ..lineTo(cx - s, tip - s * d * .70 / half)
          ..quadraticBezierTo(cx, tip + s * .1, cx + s, tip - s * d * .70 / half)
          ..lineTo(r, side)
          ..lineTo(r, y);
      case EnvelopeDress.loved:
        // Full shoulders drawn in to a point.
        path
          ..cubicTo(l + half * .05, y + d * .48, l + half * .34, y + d * .80, cx - half * .30, y + d * .84)
          ..quadraticBezierTo(cx - half * .09, y + d * .86, cx, tip)
          ..quadraticBezierTo(cx + half * .09, y + d * .86, cx + half * .30, y + d * .84)
          ..cubicTo(r - half * .34, y + d * .80, r - half * .05, y + d * .48, r, y);
      case EnvelopeDress.heavy:
        // Two easy slopes and a tongue that tucks in.
        final t = half * .13;
        path
          ..cubicTo(l + half * .26, y + d * .25, l + half * .44, y + d * .64, cx - half * .30, y + d * .70)
          ..cubicTo(cx - t * 1.4, y + d * .73, cx - t, y + d * .78, cx - t, y + d * .90)
          ..quadraticBezierTo(cx - t, tip, cx, tip)
          ..quadraticBezierTo(cx + t, tip, cx + t, y + d * .90)
          ..cubicTo(cx + t, y + d * .78, cx + t * 1.4, y + d * .73, cx + half * .30, y + d * .70)
          ..cubicTo(r - half * .44, y + d * .64, r - half * .26, y + d * .25, r, y);
      default:
        // A cloud's edge: three rounds, the middle one lowest.
        path
          ..cubicTo(l, y + d * .44, l + half * .26, y + d * .80, cx - half * .50, y + d * .60)
          ..cubicTo(cx - half * .46, y + d * 1.133, cx + half * .46, y + d * 1.133, cx + half * .50, y + d * .60)
          ..cubicTo(r - half * .26, y + d * .80, r, y + d * .44, r, y);
    }
  }

  static const _hem = .86;

  void _craftPaper(Canvas c, Path area, bool flapSide) {
    final b = area.getBounds(), r = math.Random(flapSide ? 4 : 8);
    switch (dress) {
      case EnvelopeDress.dear:
        // Linen: threads both ways, a few of them thicker.
        final step = math.max(1.6, w * .0085), light = Path(), dark = Path();
        for (var x = b.left; x < b.right; x += step) {
          (r.nextBool() ? light : dark).addRect(Rect.fromLTWH(x, b.top, step * (.26 + .30 * r.nextDouble()), b.height));
        }
        for (var y = b.top; y < b.bottom; y += step) {
          (r.nextBool() ? light : dark).addRect(Rect.fromLTWH(b.left, y, b.width, step * (.26 + .30 * r.nextDouble())));
        }
        c.drawPath(light, _fill(Colors.white.withValues(alpha: .13)));
        c.drawPath(dark, _fill(ink.goldDark.withValues(alpha: .085)));
      case EnvelopeDress.prophets:
        // The grain of the leather.
        final light = Path(), dark = Path(), n = w >= 200 ? 260 : 120;
        for (var i = 0; i < n; i++) {
          final at = Offset(b.left + r.nextDouble() * b.width, b.top + r.nextDouble() * b.height), s = math.max(.35, w * (.0016 + .0022 * r.nextDouble()));
          (i.isEven ? light : dark).addOval(Rect.fromCenter(center: at, width: s * 2.4, height: s * 1.4));
        }
        c.drawPath(light, _fill(const Color(0xffe59a72).withValues(alpha: .16)));
        c.drawPath(dark, _fill(Colors.black.withValues(alpha: .20)));
      case EnvelopeDress.loved:
        // The old weavers' lattice of pointed ovals, a flower in each, seen
        // only as the silk turns the light.
        final net = Path(), flower = Path(), step = w * .15;
        _drop(b, step, (at, odd) {
          final x = step * .5, y = step * .5;
          for (final k in [-1.0, 1.0]) {
            net
              ..moveTo(at.dx, at.dy - y)
              ..cubicTo(at.dx + k * x * .16, at.dy - y * .56, at.dx + k * x * .84, at.dy - y * .44, at.dx + k * x, at.dy);
          }
          flower.addPath(jasmine(at, step * .15, odd ? .6 : 0), Offset.zero);
        });
        const woven = Color(0xffff9aa2);
        c.drawPath(net, _line(woven.withValues(alpha: .24), (w * .0050).clamp(.5, 2.2)));
        c.drawPath(flower, _fill(woven.withValues(alpha: .15)));
      case EnvelopeDress.heavy:
        // Still water: a few long lines, wide apart.
        for (var i = 0; i < 9; i++) {
          final y = b.top + b.height * (i + .6) / 9, a = w * (.006 + .004 * r.nextDouble()), at = r.nextDouble() * 6;
          final p = Path()..moveTo(b.left, y + a * math.sin(at));
          for (var k = 1; k <= 24; k++) {
            p.lineTo(b.left + b.width * k / 24, y + a * math.sin(at + k * .55));
          }
          c.drawPath(p, _line(Colors.white.withValues(alpha: i.isEven ? .30 : .18), (w * .0035).clamp(.5, 1.6)));
        }
      default:
        // Rain, all of it leaning one way.
        final near = Path(), far = Path(), v = Offset(-w * .010, w * .040);
        for (var i = 0; i < 74; i++) {
          final at = Offset(b.left + r.nextDouble() * b.width, b.top + r.nextDouble() * b.height), k = r.nextDouble();
          (k > .6 ? near : far)
            ..moveTo(at.dx, at.dy)
            ..relativeLineTo(v.dx * (.5 + k), v.dy * (.5 + k));
        }
        c.drawPath(far, _line(Colors.white.withValues(alpha: .15), (w * .0026).clamp(.4, 1.2)));
        c.drawPath(near, _line(Colors.white.withValues(alpha: .30), (w * .0036).clamp(.5, 1.6)));
    }
  }

  void _craftLining(Canvas c, Rect b, double? up) {
    // On the open flap a motif is seen the other way up.
    final turn = up == null ? 0.0 : math.pi;
    switch (dress) {
      case EnvelopeDress.dear:
        c.drawRect(b, _wash(b, const [Color(0xfffff8e8), Color(0xfff0e2c4)]));
        if (!fine) return;
        final red = Path(), green = Path(), s = math.max(.8, w * .0072);
        _drop(b, w * .105, (at, odd) => _stitches(odd ? green : red, at, s, odd ? 1 : 2));
        c.drawPath(red, _fill(_crimson));
        c.drawPath(green, _fill(_moss));
      case EnvelopeDress.prophets:
        c.drawRect(b, _wash(b, const [Color(0xff14595a), Color(0xff083538)]));
        if (!fine) return;
        final star = Path(), dots = Path(), step = w * .118;
        _drop(b, step, (at, odd) {
          star.addPath(_khatam(at, step * .215), Offset.zero);
          dots.addOval(Rect.fromCircle(center: at, radius: step * .045));
          dots.addOval(Rect.fromCircle(center: at + Offset(step * .5, 0), radius: step * .022));
        });
        c.drawPath(star, _line(ink.gold.withValues(alpha: .85), (w * .0036).clamp(.5, 1.6)));
        c.drawPath(dots, _fill(ink.gold));
      case EnvelopeDress.loved:
        c.drawRect(b, _wash(b, const [Color(0xfffff6ea), Color(0xfff9e0cb)]));
        if (!fine) return;
        final fruit = Path(), leaf = Path(), blossom = Path(), hearts = Path(), step = w * .135;
        _drop(b, step, (at, odd) {
          if (odd) {
            blossom.addPath(jasmine(at, step * .15), Offset.zero);
            hearts.addOval(Rect.fromCircle(center: at, radius: step * .038));
          } else {
            _pomegranate(fruit, leaf, at, step * .25, turn);
          }
        });
        c.drawPath(leaf, _fill(const Color(0xff4e7d4a)));
        c.drawPath(fruit, _fill(const Color(0xffb8233f)));
        c.drawPath(blossom, _fill(const Color(0xffe88b7c)));
        c.drawPath(hearts, _fill(ink.gold));
      case EnvelopeDress.heavy:
        // The light that is already on the other side.
        c.drawRect(b, _wash(b, const [Color(0xfffff3cf), Color(0xfff7d79a)]));
        if (!fine) return;
        final leaf = Path(), step = w * .12;
        _drop(b, step, (at, odd) => _shoot(leaf, at, step * (odd ? .20 : .27), turn));
        c.drawPath(leaf, _fill(const Color(0xff6d9a55)));
      default:
        c.drawRect(b, _wash(b, const [Color(0xffeef9ff), Color(0xffaed6ea)]));
        if (!fine) return;
        final cloud = Path(), step = w * .19;
        _drop(b, step, (at, odd) => _cloud(cloud, at, step * (odd ? .20 : .28), turn));
        c.drawPath(cloud.shift(Offset(0, w * .006)), _fill(const Color(0xff6fa9c4).withValues(alpha: .55)));
        c.drawPath(cloud, _fill(Colors.white));
    }
  }

  /// What is worked on the flap itself, under its closure.
  void _trim(Canvas c) {
    switch (dress) {
      case EnvelopeDress.dear:
        final s = math.max(.9, w * .0088), low = rect.top + reach * _hem, mid = low - s * 9.4;
        final red = Path(), green = Path(), cream = Path();
        final n = (w / 2 / s).ceil();
        for (var x = -n; x <= n; x++) {
          final a = ((x % 12) + 12) % 12, dx = a > 6 ? 12 - a : a;
          for (var y = -4; y <= 4; y++) {
            final ring = dx + y.abs(), other = (6 - dx) + y.abs();
            final into = ring == 4 || ring == 2
                ? red
                : ring == 0 || other == 0
                ? cream
                : other == 1
                ? green
                : null;
            into?.addRect(_stitch(Offset(cx + x * s, mid + y * s), s));
          }
          if (x.isEven) {
            red.addRect(_stitch(Offset(cx + x * s, mid - 6 * s), s));
            red.addRect(_stitch(Offset(cx + x * s, mid + 6 * s), s));
          }
        }
        c.save();
        c.clipPath(_flap(reach, w * .016));
        c.drawPath(red, _fill(_crimson));
        c.drawPath(green, _fill(_moss));
        c.drawPath(cream, _fill(_pearl));
        c.restore();
      case EnvelopeDress.prophets:
        // Gold tooling: a rule of beads, and the almond in the middle.
        for (final m in _flap(reach, w * .034).computeMetrics()) {
          final beads = Path(), step = math.max(2.6, w * .0165);
          for (var at = 0.0; at < m.length; at += step) {
            final p = m.getTangentForOffset(at)!.position;
            if (p.dy < rect.top + w * .044 + reach * .162) continue;
            beads.addOval(Rect.fromCircle(center: p, radius: math.max(.55, w * .0034)));
          }
          c.drawPath(beads, _fill(ink.gold.withValues(alpha: .9)));
        }
        final at = Offset(cx, rect.top + reach * .43), a = reach * .235, b = reach * .172;
        Path almond(double k) => Path()
          ..moveTo(at.dx, at.dy - a * k)
          ..cubicTo(at.dx + b * .35 * k, at.dy - a * .62 * k, at.dx + b * k, at.dy - a * .45 * k, at.dx + b * k, at.dy)
          ..cubicTo(at.dx + b * k, at.dy + a * .45 * k, at.dx + b * .35 * k, at.dy + a * .62 * k, at.dx, at.dy + a * k)
          ..cubicTo(at.dx - b * .35 * k, at.dy + a * .62 * k, at.dx - b * k, at.dy + a * .45 * k, at.dx - b * k, at.dy)
          ..cubicTo(at.dx - b * k, at.dy - a * .45 * k, at.dx - b * .35 * k, at.dy - a * .62 * k, at.dx, at.dy - a * k)
          ..close();
        final gilt = _wash(almond(1).getBounds(), [_mix(ink.gold, Colors.white, .30), ink.gold, _mix(ink.gold, ink.goldDark, .45)]);
        c.drawPath(almond(1).shift(Offset(0, w * .003)), _fill(Colors.black.withValues(alpha: .32)));
        c.drawPath(almond(1), gilt);
        final sunk = _mix(ink.body, ink.deep, .35);
        c.drawPath(almond(.86), _line(sunk, (w * .0040).clamp(.6, 2)));
        final vine = Path()..addPath(jasmine(at, b * .52), Offset.zero);
        for (final (x, y) in const [(0.0, -.60), (0.0, .60)]) {
          vine.addPath(jasmine(at + Offset(b * x, a * y), b * .22), Offset.zero);
        }
        for (final s in [-1.0, 1.0]) {
          vine.addOval(Rect.fromCircle(center: at + Offset(s * b * .58, -a * .24), radius: b * .085));
          vine.addOval(Rect.fromCircle(center: at + Offset(s * b * .58, a * .24), radius: b * .085));
        }
        c.drawPath(vine, _fill(sunk));
        c.drawCircle(at, b * .12, _fill(ink.gold));
        final drops = Path();
        for (final s in [-1.0, 1.0]) {
          final tip = at + Offset(0, s * a * 1.26);
          drops
            ..moveTo(tip.dx, tip.dy + s * a * .16)
            ..quadraticBezierTo(tip.dx + b * .28, tip.dy, tip.dx, tip.dy - s * a * .16)
            ..quadraticBezierTo(tip.dx - b * .28, tip.dy, tip.dx, tip.dy + s * a * .16);
          // The corner pieces, at the hinge: a quarter of the almond's leaf.
          final q = Offset(cx + s * (w / 2 - w * .050), rect.top + w * .036), k = reach * .27;
          drops
            ..moveTo(q.dx, q.dy)
            ..lineTo(q.dx - s * k * 1.9, q.dy)
            ..cubicTo(q.dx - s * k * 1.20, q.dy + k * .02, q.dx - s * k * .98, q.dy + k * .26, q.dx - s * k * .86, q.dy + k * .46)
            ..cubicTo(q.dx - s * k * .66, q.dy + k * .30, q.dx - s * k * .24, q.dy + k * .34, q.dx, q.dy + k * .60)
            ..close();
        }
        c.drawPath(drops, gilt);
      default:
    }
  }

  void _craftClosure(Canvas c, double? floor) {
    final tip = rect.top + reach;
    switch (dress) {
      case EnvelopeDress.dear:
        final r = tiny ? w * .095 : (w * .040).clamp(3.4, 19.0);
        _shell(c, Offset(cx, rect.top + reach * _hem - r * .25), r);
      case EnvelopeDress.prophets:
        final r = tiny ? w * .095 : (w * .036).clamp(3.0, 17.0);
        _boss(c, Offset(cx, tip - r * .55), r);
      case EnvelopeDress.loved:
        final (at, s) = hung(floor);
        if (tiny || s < 7) {
          c.drawCircle(Offset(cx, tip), w * (tiny ? .095 : .022), _fill(ink.gold));
          c.drawCircle(Offset(cx, tip), w * (tiny ? .05 : .011), _fill(ink.goldDark));
        } else {
          _tassel(c, at, s);
        }
      case EnvelopeDress.heavy:
        _tuck(c, tip);
      default:
        final s = tiny ? w * .17 : (w * .088).clamp(6.0, 36.0);
        _glassDrop(c, Offset(cx, tip - s * .62), s);
    }
  }

  Rect _stitch(Offset at, double s) => Rect.fromCenter(center: at, width: s * .80, height: s * .80);

  /// A small diamond in cross-stitch.
  void _stitches(Path into, Offset at, double s, int size) {
    for (var x = -size; x <= size; x++) {
      for (var y = -size; y <= size; y++) {
        final ring = x.abs() + y.abs();
        if (ring == size || size > 1 && ring == 0) into.addRect(_stitch(at + Offset(x * s, y * s), s));
      }
    }
  }

  /// Two squares laid over each other.
  Path _khatam(Offset at, double r) {
    final p = Path();
    for (var i = 0; i <= 16; i++) {
      final a = i * math.pi / 8, q = i.isEven ? r : r * .765;
      final v = at + Offset(math.sin(a), -math.cos(a)) * q;
      i == 0 ? p.moveTo(v.dx, v.dy) : p.lineTo(v.dx, v.dy);
    }
    return p..close();
  }

  /// A pomegranate hanging from its twig, crown down.
  void _pomegranate(Path fruit, Path leaf, Offset at, double s, double turn) {
    final m = (Matrix4.translationValues(at.dx, at.dy, 0)..rotateZ(turn)).storage;
    fruit.addPath(
      Path()
        ..addOval(Rect.fromCenter(center: Offset.zero, width: s * 1.44, height: s * 1.36))
        ..moveTo(s * .20, s * .56)
        ..lineTo(s * .32, s * 1.04)
        ..lineTo(s * .10, s * .84)
        ..lineTo(0, s * 1.10)
        ..lineTo(-s * .10, s * .84)
        ..lineTo(-s * .32, s * 1.04)
        ..lineTo(-s * .20, s * .56)
        ..close(),
      Offset.zero,
      matrix4: m,
    );
    leaf.addPath(
      Path()
        ..addRect(Rect.fromLTWH(-s * .05, -s * 1.12, s * .10, s * .50))
        ..moveTo(0, -s * .80)
        ..quadraticBezierTo(s * .22, -s * 1.30, s * .84, -s * 1.22)
        ..quadraticBezierTo(s * .60, -s * .74, 0, -s * .80),
      Offset.zero,
      matrix4: m,
    );
  }

  /// Two leaves just out of the ground.
  void _shoot(Path into, Offset at, double s, double turn) {
    final p = Path()..addRect(Rect.fromLTWH(-s * .045, -s * .05, s * .09, s * .95));
    for (final k in [-1.0, 1.0]) {
      p
        ..moveTo(0, s * .12)
        ..cubicTo(k * s * .10, -s * .50, k * s * .52, -s * .86, k * s * .84, -s * .80)
        ..cubicTo(k * s * .82, -s * .28, k * s * .50, s * .08, 0, s * .12);
    }
    into.addPath(p, Offset.zero, matrix4: (Matrix4.translationValues(at.dx, at.dy, 0)..rotateZ(turn)).storage);
  }

  void _cloud(Path into, Offset at, double s, double turn) {
    final p = Path()
      ..moveTo(-s, s * .34)
      ..cubicTo(-s * 1.38, s * .30, -s * 1.30, -s * .30, -s * .78, -s * .20)
      ..cubicTo(-s * .74, -s * .86, s * .18, -s * .96, s * .30, -s * .30)
      ..cubicTo(s * .66, -s * .62, s * 1.12, -s * .26, s * .94, s * .02)
      ..cubicTo(s * 1.30, s * .06, s * 1.24, s * .36, s * .98, s * .34)
      ..close();
    into.addPath(p, Offset.zero, matrix4: (Matrix4.translationValues(at.dx, at.dy, 0)..rotateZ(turn)).storage);
  }

  /// Mother-of-pearl, sewn on with the embroidery's own thread.
  void _shell(Canvas c, Offset at, double r) {
    if (!tiny) c.drawCircle(at + Offset(0, r * .18), r, _soft(ink.shadow.withValues(alpha: .5), r * .16));
    c.drawCircle(
      at,
      r,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.4, -.5),
          radius: 1.25,
          colors: [Color(0xffffffff), Color(0xfff7ecdf), Color(0xffd9dfe2), Color(0xffcbb9b4)],
          stops: [0, .40, .74, 1],
        ).createShader(Rect.fromCircle(center: at, radius: r)),
    );
    c.drawCircle(at, r, _line(const Color(0xff9c8f7c).withValues(alpha: .7), math.max(.5, r * .06)));
    if (r < 3) return;
    c.drawCircle(at, r * .70, _line(Colors.white.withValues(alpha: .8), r * .07));
    final k = r * .22;
    for (final (a, b) in [(Offset(-k, -k), Offset(k, k)), (Offset(k, -k), Offset(-k, k))]) {
      c.drawLine(at + a, at + b, _line(_crimson, r * .13));
    }
  }

  /// A gilt boss, cut like a flower.
  void _boss(Canvas c, Offset at, double r) {
    if (!tiny) c.drawCircle(at + Offset(0, r * .20), r, _soft(ink.shadow.withValues(alpha: .6), r * .18));
    c.drawCircle(
      at,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-.35, -.45),
          radius: 1.1,
          colors: [_mix(ink.gold, Colors.white, .55), ink.gold, _mix(ink.gold, ink.goldDark, .70)],
          stops: const [0, .5, 1],
        ).createShader(Rect.fromCircle(center: at, radius: r)),
    );
    if (r < 3) return;
    c.drawPath(jasmine(at, r * .74), _fill(ink.goldDark.withValues(alpha: .72)));
    c.drawCircle(at, r * .20, _fill(_mix(ink.gold, Colors.white, .5)));
  }

  /// A silk tassel hanging from the flap's point.
  void _tassel(Canvas c, Offset top, double s) {
    c.save();
    c.translate(top.dx, top.dy);
    final light = _mix(ink.gold, Colors.white, .45), dark = _mix(ink.gold, ink.goldDark, .75);
    final skirt = Path()
      ..moveTo(-s * .13, s * .40)
      ..cubicTo(-s * .21, s * .62, -s * .21, s * .86, -s * .25, s * 1.06)
      ..quadraticBezierTo(0, s * 1.13, s * .25, s * 1.06)
      ..cubicTo(s * .21, s * .86, s * .21, s * .62, s * .13, s * .40)
      ..close();
    c.drawPath(skirt.shift(Offset(s * .05, s * .06)), _soft(ink.shadow.withValues(alpha: .5), s * .06));
    c.drawPath(skirt, Paint()..shader = LinearGradient(colors: [dark, ink.gold, light, ink.gold, dark], stops: const [0, .3, .45, .7, 1]).createShader(skirt.getBounds()));
    final threads = Path();
    for (var i = -4; i <= 4; i++) {
      final k = i / 4.4;
      threads
        ..moveTo(k * s * .12, s * .42)
        ..quadraticBezierTo(k * s * .19, s * .72, k * s * .235, s * 1.07);
    }
    c.drawPath(threads, _line(dark.withValues(alpha: .55), math.max(.5, s * .014)));
    void ball(double y, double rx, double ry) {
      final b = Rect.fromCenter(center: Offset(0, y), width: rx * 2, height: ry * 2);
      c.drawOval(b, Paint()..shader = RadialGradient(center: const Alignment(-.35, -.5), radius: 1, colors: [light, ink.gold, dark], stops: const [0, .5, 1]).createShader(b));
    }

    ball(s * .04, s * .10, s * .09);
    ball(s * .27, s * .165, s * .155);
    final band = Rect.fromCenter(center: Offset(0, s * .425), width: s * .29, height: s * .075);
    c.drawRRect(RRect.fromRectAndRadius(band, Radius.circular(s * .03)), _fill(_crimson));
    c.drawRect(Rect.fromLTWH(band.left + s * .03, band.top + s * .012, band.width - s * .06, s * .014), _fill(Colors.white.withValues(alpha: .4)));
    c.restore();
  }

  /// The tongue goes under a strap of the same paper; an olive twig is
  /// slipped in with it.
  void _tuck(Canvas c, double tip) {
    final y = tip - reach * .125, half = tiny ? w * .15 : w * .135, t = tiny ? w * .075 : w * .034;
    final strap = Rect.fromCenter(center: Offset(cx, y), width: half * 2, height: t);
    if (!tiny) {
      _twig(c, Offset(cx, y), (w * .062).clamp(5.0, 26.0));
      c.drawRect(strap.shift(Offset(0, w * .007)).deflate(w * .002), _soft(ink.shadow.withValues(alpha: .5), w * .006));
    }
    final body = RRect.fromRectAndRadius(strap, Radius.circular(t * .18));
    c.drawRRect(
      body,
      Paint()
        ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [ink.ivory, ink.wax, _mix(ink.wax, ink.deep, .45)]).createShader(strap),
    );
    if (!tiny) c.drawRRect(body, _line(ink.goldDark.withValues(alpha: .35), edge * .5));
  }

  void _twig(Canvas c, Offset at, double r) {
    const leaf = Color(0xff66895a), under = Color(0xff9db58a), stem = Color(0xff5d6b45);
    c.save();
    c.translate(at.dx, at.dy);
    c.rotate(-1.05);
    final line = Path()
      ..moveTo(-r * 1.7, r * .10)
      ..quadraticBezierTo(r * .2, -r * .22, r * 2.7, r * .12);
    final a = Path(), b = Path();
    void leafAt(Path into, double x, double y, double turn, double k) => into.addPath(
      Path()
        ..moveTo(0, 0)
        ..quadraticBezierTo(r * .55 * k, -r * .27 * k, r * 1.25 * k, 0)
        ..quadraticBezierTo(r * .55 * k, r * .27 * k, 0, 0),
      Offset.zero,
      matrix4: (Matrix4.translationValues(x * r, y * r, 0)..rotateZ(turn)).storage,
    );
    for (final (x, y, k) in const [(-.9, .02, .80), (.45, -.09, 1.0), (1.35, -.05, .92), (2.05, .03, .74)]) {
      leafAt(a, x, y, -.72, k);
      leafAt(b, x + .16, y, .70, k * .95);
    }
    leafAt(a, 2.62, .11, .05, .72);
    c.drawPath((Path()..addPath(a, Offset.zero)..addPath(b, Offset.zero)).shift(Offset(0, r * .13)), _soft(ink.shadow.withValues(alpha: .38), r * .10));
    c.drawPath(line, _line(stem, r * .10));
    c.drawPath(b, _fill(under));
    c.drawPath(a, _fill(leaf));
    c.restore();
  }

  /// One drop of rain, clear as glass.
  void _glassDrop(Canvas c, Offset at, double s) {
    final drop = Path()
      ..moveTo(at.dx, at.dy - s * .92)
      ..cubicTo(at.dx + s * .16, at.dy - s * .40, at.dx + s * .56, at.dy - s * .10, at.dx + s * .56, at.dy + s * .30)
      ..cubicTo(at.dx + s * .56, at.dy + s * .98, at.dx - s * .56, at.dy + s * .98, at.dx - s * .56, at.dy + s * .30)
      ..cubicTo(at.dx - s * .56, at.dy - s * .10, at.dx - s * .16, at.dy - s * .40, at.dx, at.dy - s * .92)
      ..close();
    final b = drop.getBounds();
    if (!tiny) c.drawPath(drop.shift(Offset(s * .06, s * .16)), _soft(ink.shadow.withValues(alpha: .55), s * .12));
    c.drawPath(
      drop,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(.30, .62),
          radius: .95,
          colors: [Color(0xfff4fdff), Color(0xffa9dcef), Color(0xff4f97b8), Color(0xff1f5672)],
          stops: [0, .34, .74, 1],
        ).createShader(b),
    );
    c.drawPath(drop, _line(Colors.white.withValues(alpha: .75), math.max(.6, s * .045)));
    if (tiny) return;
    final shine = Path()
      ..moveTo(at.dx - s * .07, at.dy - s * .44)
      ..cubicTo(at.dx - s * .38, at.dy - s * .08, at.dx - s * .46, at.dy + s * .20, at.dx - s * .36, at.dy + s * .44)
      ..cubicTo(at.dx - s * .28, at.dy + s * .12, at.dx - s * .16, at.dy - s * .12, at.dx - s * .07, at.dy - s * .44);
    c.drawPath(shine, _fill(Colors.white.withValues(alpha: .85)));
    c.drawCircle(at + Offset(s * .20, s * .52), s * .06, _fill(Colors.white.withValues(alpha: .9)));
  }
}
