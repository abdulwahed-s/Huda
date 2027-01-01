part of 'envelope.dart';

/// What an envelope wears for its moment: its paper, the cut of its flap,
/// its lining and what holds it shut. All of them fold, open and move the
/// same way, so every card surface can use any of them.
enum EnvelopeDress {
  /// Jumu'ah, and the house: the palette's own paper, gilt wax, and a
  /// sprig of jasmine slipped under the seal.
  jumuah,

  /// A night-blue envelope closed by a small brass lantern, lit within.
  ramadan,

  /// Ivory printed with tulips, lined in turquoise, tied with silk.
  eid,

  /// Blush paper with a scalloped flap, marbled inside, a rose in wax.
  life,

  /// Honey handmade paper with a button and string, daisies inside.
  kind,

  /// Dusk paper with a flap as round as a full moon; dawn inside.
  fasts,

  /// The people dear to you: linen, embroidered by hand, a shell button.
  dear,

  /// Those he, peace be upon him, loved: pomegranate silk and a tassel.
  loved,

  /// Words of the prophets: an old binding, tooled in gold.
  prophets,

  /// For a heavy day: mist blue, an olive twig, morning inside.
  heavy,

  /// Rain, moon and thunder: rain on it, clouds in it, closed by a drop.
  sky,

  /// Condolences: plain stone paper and an unmarked seal.
  quiet;

  static EnvelopeDress of(String cardId) => switch (cardId) {
    '21' || '73' || '74' || '75' => quiet,
    _ => shelf(CardShelf.of(cardId)),
  };

  static EnvelopeDress shelf(CardShelf shelf) => switch (shelf) {
    CardShelf.jumuah => jumuah,
    CardShelf.ramadan => ramadan,
    CardShelf.eid => eid,
    CardShelf.life => life,
    CardShelf.kind => kind,
    CardShelf.fasts => fasts,
    CardShelf.dear => dear,
    CardShelf.loved => loved,
    CardShelf.prophets => prophets,
    CardShelf.heavy => heavy,
    CardShelf.sky => sky,
  };
}

const _coral = Color(0xffd5503f), _cobalt = Color(0xff1c4a9c), _turquoise = Color(0xff118a92);

EnvelopeInk _dressed(EnvelopeDress d, {required bool night}) {
  // Printed papers keep their colours in every palette, as the cards do; at
  // night the pale ones are a little lower, so they do not glare.
  Color p(int v) => night ? _mix(Color(v), const Color(0xff17120f), .10) : Color(v);
  return switch (d) {
    EnvelopeDress.ramadan => EnvelopeInk(
      dress: d,
      deep: const Color(0xff0c1433),
      body: const Color(0xff1b2a60),
      lift: const Color(0xff344c93),
      gold: const Color(0xffe9bf6d),
      goldDark: const Color(0xff7c5218),
      wax: const Color(0xffdca548),
      ivory: const Color(0xfffff3d8),
      shadow: const Color(0xff050a1e),
      onPaper: const Color(0xfffff6e4),
      onPaperQuiet: const Color(0xfff3cf8b),
    ),
    EnvelopeDress.eid => EnvelopeInk(
      dress: d,
      deep: p(0xffdfcda8),
      body: p(0xfff7eed9),
      lift: p(0xfffffaf0),
      gold: const Color(0xffb98a35),
      goldDark: const Color(0xff7a5516),
      wax: _coral,
      ivory: p(0xfffffaf0),
      shadow: const Color(0xff4a3418),
      onPaper: const Color(0xff12366f),
      onPaperQuiet: const Color(0xff0a4f56),
    ),
    EnvelopeDress.life => EnvelopeInk(
      dress: d,
      deep: p(0xffd99f9c),
      body: p(0xfff2cdc8),
      lift: p(0xfffce6e0),
      gold: const Color(0xffb27a45),
      goldDark: const Color(0xff6d1f34),
      wax: const Color(0xffb0415a),
      ivory: p(0xfffff4ee),
      shadow: const Color(0xff54242c),
      onPaper: const Color(0xff561327),
      onPaperQuiet: const Color(0xff611c2e),
    ),
    EnvelopeDress.kind => EnvelopeInk(
      dress: d,
      deep: p(0xffc68a3a),
      body: p(0xffebba66),
      lift: p(0xfff8d999),
      gold: const Color(0xffa8691f),
      goldDark: const Color(0xff6b2f1a),
      wax: const Color(0xffa94a2c),
      ivory: p(0xfffff3da),
      shadow: const Color(0xff4b2b0a),
      onPaper: const Color(0xff3a1f07),
      onPaperQuiet: const Color(0xff3f2208),
    ),
    EnvelopeDress.fasts => EnvelopeInk(
      dress: d,
      deep: const Color(0xff2a1c42),
      body: const Color(0xff4b3767),
      lift: const Color(0xff725b93),
      gold: const Color(0xffd3cbe2),
      goldDark: const Color(0xff4d4663),
      wax: const Color(0xffc3bcd2),
      ivory: const Color(0xfff6f2fb),
      shadow: const Color(0xff140b24),
      onPaper: const Color(0xfffaf5ff),
      onPaperQuiet: const Color(0xffe0d6f0),
    ),
    EnvelopeDress.quiet => EnvelopeInk(
      dress: d,
      deep: p(0xff97a098),
      body: p(0xffc3cac1),
      lift: p(0xffdce1d9),
      gold: const Color(0xff7f8a80),
      goldDark: const Color(0xff59645b),
      wax: const Color(0xff8f9a90),
      ivory: p(0xfff3f5f0),
      shadow: const Color(0xff28302a),
      onPaper: const Color(0xff27312a),
      onPaperQuiet: const Color(0xff29342c),
    ),
    EnvelopeDress.jumuah => throw ArgumentError.value(d),
    _ => _crafted(d, p),
  };
}

/// What each dress adds to [EnvelopeArt]: the flap's outline, prints,
/// linings and closures.
extension _Dressing on EnvelopeArt {
  EnvelopeDress get dress => ink.dress;

  /// The flap's outline from the hinge down to [tip], between [l] and [r].
  Path _cut(double l, double r, double y, double tip) {
    final d = tip - y, half = (r - l) / 2;
    final path = Path()..moveTo(l, y);
    switch (dress) {
      case EnvelopeDress.ramadan:
        // A pointed arch, as over a niche.
        path
          ..cubicTo(l + half * .10, y + d * .50, cx - half * .50, y + d * .64, cx - half * .20, y + d * .83)
          ..quadraticBezierTo(cx - half * .055, y + d * .915, cx, tip)
          ..quadraticBezierTo(cx + half * .055, y + d * .915, cx + half * .20, y + d * .83)
          ..cubicTo(cx + half * .50, y + d * .64, r - half * .10, y + d * .50, r, y);
      case EnvelopeDress.fasts:
        path.cubicTo(l + half * .06, y + d * 1.333, r - half * .06, y + d * 1.333, r, y);
      case EnvelopeDress.kind:
        path
          ..lineTo(cx - half * .50, y + d * .82)
          ..quadraticBezierTo(cx - half * .39, tip, cx - half * .20, tip)
          ..lineTo(cx + half * .20, tip)
          ..quadraticBezierTo(cx + half * .39, tip, cx + half * .50, y + d * .82)
          ..lineTo(r, y);
      case EnvelopeDress.life when !tiny:
        // Even scallops down both sides, the widest one the tip.
        const n = 7, end = .15;
        final low = tip - half * .085;
        void side(double s, double from, double to) {
          Offset at(double k) => Offset(cx + s * half * (1 - k * (1 - end)), y + (low - y) * k);
          final p = at(from), q = at(to), v = q - p;
          final c1 = Offset.lerp(p, q, .5)! + Offset(v.dy.abs() * s, v.dx.abs()) * .62;
          path.quadraticBezierTo(c1.dx, c1.dy, q.dx, q.dy);
        }
        for (var i = 0; i < n; i++) {
          side(-1, i / n, (i + 1) / n);
        }
        path.quadraticBezierTo(cx, tip + half * .085, cx + half * end, low);
        for (var i = n; i > 0; i--) {
          side(1, i / n, (i - 1) / n);
        }
      case _ when _Crafts.made.contains(dress):
        _craftCut(path, l, r, y, tip);
      default:
        final s = half * .104, slope = d / half;
        path
          ..lineTo(cx - s, tip - s * slope * .92)
          ..quadraticBezierTo(cx, tip + s * slope * .16, cx + s, tip - s * slope * .92)
          ..lineTo(r, y);
    }
    return path..close();
  }

  Paint _fill(Color c) => Paint()..color = c;

  /// A quiet print on the paper itself.
  void _paper(Canvas c, Path area, {bool flapSide = false}) {
    if (!fine) return;
    c.save();
    c.clipPath(area);
    switch (dress) {
      case EnvelopeDress.jumuah:
        c.restore();
        _lattice(c, area, Colors.white.withValues(alpha: .06), w * .1);
        return;
      case EnvelopeDress.ramadan:
        // A clear night: a few stars, far apart, of three sizes.
        final r = math.Random(flapSide ? 5 : 9), b = area.getBounds();
        for (var i = 0; i < 46; i++) {
          final at = Offset(b.left + r.nextDouble() * b.width, b.top + r.nextDouble() * b.height);
          final k = r.nextDouble();
          final s = w * (k > .9 ? .0052 : k > .6 ? .0034 : .0022);
          c.drawCircle(at, math.max(.35, s), _fill(ink.ivory.withValues(alpha: k > .9 ? .85 : .42)));
        }
      case EnvelopeDress.kind:
        // Fibres in the pulp.
        final r = math.Random(flapSide ? 3 : 7), b = area.getBounds();
        for (var i = 0; i < 70; i++) {
          final at = Offset(b.left + r.nextDouble() * b.width, b.top + r.nextDouble() * b.height);
          final a = r.nextDouble() * math.pi, l = w * (.012 + r.nextDouble() * .022), v = Offset(math.cos(a), math.sin(a)) * l;
          final bend = Offset(-v.dy, v.dx) * (r.nextDouble() - .5);
          c.drawPath(
            Path()
              ..moveTo(at.dx - v.dx, at.dy - v.dy)
              ..quadraticBezierTo(at.dx + bend.dx, at.dy + bend.dy, at.dx + v.dx, at.dy + v.dy),
            _line((i % 3 == 0 ? Colors.white : ink.goldDark).withValues(alpha: i % 3 == 0 ? .34 : .20), (w * .0028).clamp(.4, 1.2)),
          );
        }
      case EnvelopeDress.dear || EnvelopeDress.prophets || EnvelopeDress.loved || EnvelopeDress.heavy || EnvelopeDress.sky:
        _craftPaper(c, area, flapSide);
      case EnvelopeDress.eid || EnvelopeDress.life || EnvelopeDress.fasts || EnvelopeDress.quiet:
        // Laid paper: the faint lines of its mould.
        final b = area.getBounds();
        final line = _fill((ink.dress == EnvelopeDress.fasts ? Colors.white : ink.goldDark).withValues(alpha: .035));
        for (var y = b.top; y < b.bottom; y += math.max(2.4, w * .014)) {
          c.drawRect(Rect.fromLTWH(b.left, y, b.width, math.max(.5, w * .003)), line);
        }
    }
    c.restore();
  }

  /// The lining, seen inside the envelope and on the open flap. On the
  /// flap [up] is how far it reaches; its tip ends up on top.
  void _lining(Canvas c, Path area, {double? up}) {
    final b = area.getBounds();
    c.save();
    c.clipPath(area);
    switch (dress) {
      case EnvelopeDress.jumuah:
        c.restore();
        c.drawPath(area, _wash(b, [_mix(ink.deep, ink.body, .33), ink.deep]));
        if (fine) _lattice(c, area, ink.gold.withValues(alpha: up == null ? .34 : .5), w * .1);
        return;
      case EnvelopeDress.ramadan:
        // Lantern light through pierced brass.
        final glow = Rect.fromCircle(center: Offset(cx, rect.top), radius: w * .62);
        c.drawRect(
          b,
          Paint()
            ..shader = const RadialGradient(
              colors: [Color(0xffffe7a8), Color(0xfff6b955), Color(0xffc26a22), Color(0xff6b2f16)],
              stops: [0, .34, .74, 1],
            ).createShader(glow),
        );
        if (fine) _pierced(c, b);
      case EnvelopeDress.eid:
        c.drawRect(b, _wash(b, const [Color(0xff1a9ea3), Color(0xff0c6f7c)]));
        if (fine) {
          final step = w * .125;
          _drop(b, step, (at, odd) => _tulip(c, at + Offset(0, step * .16), step * .42, up == null ? 0 : math.pi, petals: odd ? _coral : ink.ivory, leaf: const Color(0xff0a4f66), throat: odd ? ink.ivory : _coral));
        }
      case EnvelopeDress.life:
        _marbled(c, b);
      case EnvelopeDress.kind:
        c.drawRect(b, _wash(b, const [Color(0xff3f8f8a), Color(0xff23696b)]));
        if (fine) {
          final step = w * .115;
          _drop(b, step, (at, odd) {
            final r = step * (odd ? .20 : .27);
            c.drawPath(jasmine(at, r, odd ? .5 : 0), _fill(const Color(0xfffff6e2)));
            c.drawCircle(at, r * .24, _fill(const Color(0xffefb03c)));
          });
        }
      case EnvelopeDress.fasts:
        _dawn(c, b, up);
      case EnvelopeDress.dear || EnvelopeDress.prophets || EnvelopeDress.loved || EnvelopeDress.heavy || EnvelopeDress.sky:
        _craftLining(c, b, up);
      case EnvelopeDress.quiet:
        c.drawRect(b, _wash(b, [_mix(ink.deep, ink.body, .30), ink.deep]));
    }
    c.restore();
  }

  /// Calls [draw] on a half-drop repeat over [b].
  void _drop(Rect b, double step, void Function(Offset at, bool odd) draw) {
    final rows = (b.height / (step * .5)).ceil() + 1, n = (b.width / step / 2).ceil() + 1;
    for (var row = 0; row <= rows; row++) {
      for (var i = -n; i <= n; i++) {
        draw(Offset(cx + i * step + (row.isOdd ? step / 2 : 0), b.top + row * step * .5), row.isOdd);
      }
    }
  }

  /// A lantern's brass wall: pointed cells with the light behind them.
  void _pierced(Canvas c, Rect b) {
    final step = w * .092, brass = Path();
    final rows = (b.height / (step * .72)).ceil() + 1, n = (b.width / step / 2).ceil() + 1;
    for (var row = 0; row <= rows; row++) {
      for (var i = -n; i <= n; i++) {
        final x = cx + i * step + (row.isOdd ? step / 2 : 0), y = b.top + row * step * .72;
        final a = step * .47, h = step * .68;
        brass
          ..moveTo(x, y - h)
          ..quadraticBezierTo(x + a * .16, y - h * .52, x + a, y)
          ..quadraticBezierTo(x + a * .16, y + h * .52, x, y + h)
          ..quadraticBezierTo(x - a * .16, y + h * .52, x - a, y)
          ..quadraticBezierTo(x - a * .16, y - h * .52, x, y - h)
          ..addOval(Rect.fromCircle(center: Offset(x, y), radius: step * .10));
      }
    }
    c.drawPath(brass, _line(const Color(0xff7a3d12).withValues(alpha: .62), (w * .0052).clamp(.5, 2.2)));
  }

  /// Marbled paper: inks laid in lines, then drawn through with a comb.
  void _marbled(Canvas c, Rect b) {
    c.drawRect(b, _fill(const Color(0xfffbe9e0)));
    const inks = [Color(0xffcf7180), Color(0xfffdf4ea), Color(0xffefb0a2), Color(0xffa84660), Color(0xfffbded0), Color(0xffd9ab62)];
    const wide = [.95, .60, .80, .50, .75, .30];
    final step = w * .0235, comb = w * .088, rows = (b.height / step).ceil() + 5;
    for (var i = -4; i < rows; i++) {
      final y = b.top + i * step, drag = step * (3.1 + .5 * math.sin(i * 1.7)), p = Path()..moveTo(b.left - comb, y);
      for (var x = b.left - comb; x < b.right + comb; x += comb) {
        // Pulled to a point under each tooth, round between two.
        p
          ..cubicTo(x + comb * .10, y + drag * .72, x + comb * .34, y + drag, x + comb * .5, y + drag)
          ..cubicTo(x + comb * .66, y + drag, x + comb * .90, y + drag * .72, x + comb, y);
      }
      final k = (i + 4) % inks.length;
      c.drawPath(p, _line(inks[k], step * wide[k]));
    }
  }

  /// The hour before Fajr: night above, first light at the hinge.
  void _dawn(Canvas c, Rect b, double? up) {
    if (up == null) {
      c.drawRect(b, _wash(b, const [Color(0xff8c5a78), Color(0xff33224e)]));
      return;
    }
    // On the flap's plane down is up once it is open.
    c.drawRect(
      b,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xffffd9a0), Color(0xfff2a287), Color(0xffa3648f), Color(0xff4a3a7c), Color(0xff221d4d)],
          stops: [0, .20, .46, .74, 1],
        ).createShader(b),
    );
    if (tiny) return;
    final r = math.Random(12);
    for (var i = 0; i < 26; i++) {
      final k = r.nextDouble();
      final at = Offset(b.left + r.nextDouble() * b.width, b.top + b.height * (.46 + .5 * k));
      c.drawCircle(at, math.max(.4, w * (.002 + .0022 * r.nextDouble())), _fill(Colors.white.withValues(alpha: .35 + .5 * k)));
    }
    for (final (k, color) in const [(.115, Color(0xff9a5f7e)), (.07, Color(0xff5d3c67)), (.03, Color(0xff33224e))]) {
      final p = Path()..moveTo(b.left, b.top);
      for (var i = 0; i <= 24; i++) {
        final u = i / 24;
        p.lineTo(b.left + b.width * u, b.top + up * (k + .030 * math.sin(u * 9 + k * 60) + .018 * math.sin(u * 21 + k * 20)));
      }
      c.drawPath(p..lineTo(b.right, b.top)..close(), _fill(color));
    }
  }

  /// A tulip on its stem with two long leaves, [turn]ed about its foot.
  void _tulip(Canvas c, Offset at, double s, double turn, {required Color petals, required Color leaf, required Color throat, double lean = 0}) {
    c.save();
    c.translate(at.dx, at.dy);
    c.rotate(turn + lean);
    final stem = Path()
      ..moveTo(0, s * .95)
      ..quadraticBezierTo(s * .05, s * .3, 0, -s * .1);
    c.drawPath(stem, _line(leaf, s * .075));
    for (final k in [-1.0, 1.0]) {
      c.drawPath(
        Path()
          ..moveTo(0, s * .9)
          ..quadraticBezierTo(k * s * .55, s * .55, k * s * .46, -s * .12)
          ..quadraticBezierTo(k * s * .20, s * .34, 0, s * .9)
          ..close(),
        _fill(leaf),
      );
      c.drawPath(
        Path()
          ..moveTo(0, s * .12)
          ..cubicTo(k * s * .44, s * .06, k * s * .34, -s * .44, k * s * .30, -s * .74)
          ..quadraticBezierTo(k * s * .06, -s * .46, 0, s * .12)
          ..close(),
        _fill(petals),
      );
    }
    c.drawPath(
      Path()
        ..moveTo(0, s * .10)
        ..quadraticBezierTo(s * .22, -s * .36, 0, -s * .80)
        ..quadraticBezierTo(-s * .22, -s * .36, 0, s * .10)
        ..close(),
      _fill(throat),
    );
    c.restore();
  }

  /// A carnation: a fan of cut petals.
  void _carnation(Canvas c, Offset at, double s, double turn, Color petals, Color leaf) {
    c.save();
    c.translate(at.dx, at.dy);
    c.rotate(turn);
    c.drawPath(Path()..moveTo(0, s * .9)..quadraticBezierTo(-s * .08, s * .4, 0, 0), _line(leaf, s * .075));
    final fan = Path()..moveTo(0, s * .10);
    for (var i = 0; i <= 14; i++) {
      final a = -math.pi / 2 + (i / 14 - .5) * 2.3, q = s * (i.isEven ? .56 : .70);
      fan.lineTo(math.cos(a) * q, math.sin(a) * q);
    }
    c.drawPath(fan..close(), _fill(petals));
    for (var i = -2; i <= 2; i++) {
      final a = -math.pi / 2 + i * .42;
      c.drawLine(Offset(0, s * .02), Offset(math.cos(a), math.sin(a)) * s * .44, _line(ink.ivory.withValues(alpha: .85), s * .045));
    }
    c.drawPath(Path()..addOval(Rect.fromCenter(center: Offset(0, s * .08), width: s * .22, height: s * .26)), _fill(leaf));
    c.restore();
  }

  /// Eid's printed spray, growing from a lower corner. [side] is -1 left.
  void _spray(Canvas c, double side, {double size = 1}) {
    if (!fine) return;
    final s = math.min(w * .115, h * .19) * size, x = side < 0 ? rect.left : rect.right, y = rect.bottom;
    const leaf = Color(0xff0e7d86), blue = _cobalt;
    void saz(double dx, double dy, double turn, double k, Color color) {
      c.save();
      c.translate(x - side * dx * s, y - dy * s);
      c.rotate(-side * turn);
      c.drawPath(
        Path()
          ..moveTo(0, 0)
          ..cubicTo(s * .34 * k, -s * .35 * k, s * .30 * k, -s * .95 * k, -s * .10 * k, -s * 1.45 * k)
          ..cubicTo(-s * .16 * k, -s * .95 * k, -s * .24 * k, -s * .45 * k, 0, 0)
          ..close(),
        _fill(color),
      );
      c.drawPath(Path()..moveTo(0, -s * .1)..quadraticBezierTo(s * .08 * k, -s * .7 * k, -s * .06 * k, -s * 1.25 * k), _line(ink.ivory.withValues(alpha: .7), s * .035));
      c.restore();
    }

    saz(.25, .05, .18, 1.0, leaf);
    saz(.35, .02, 1.12, 1.15, leaf);
    saz(.20, .02, .66, .8, blue);
    _tulip(c, Offset(x - side * s * 1.02, y - s * 1.12), s, -side * .52, petals: _coral, leaf: leaf, throat: _mix(_coral, ink.ivory, .72));
    _carnation(c, Offset(x - side * s * 1.95, y - s * .62), s * .92, -side * .98, blue, leaf);
    _carnation(c, Offset(x - side * s * .42, y - s * 1.98), s * .80, -side * .10, _coral, leaf);
    for (final (dx, dy, r) in const [(1.62, 1.42, .09), (1.12, 2.02, .07), (2.55, .34, .07)]) {
      c.drawCircle(Offset(x - side * s * dx, y - s * dy), s * r, _fill(_turquoise));
    }
  }

  /// Pinholes in the lace edge, one in each scallop.
  void _lace(Canvas c) {
    if (dress != EnvelopeDress.life || !fine) return;
    const n = 7, end = .15;
    final half = w / 2, low = rect.top + reach - half * .085, r = (w * .0050).clamp(.6, 2.4);
    for (final s in [-1.0, 1.0]) {
      for (var i = 0; i < n - 1; i++) {
        final k = (i + .5) / n;
        final at = Offset(cx + s * half * (1 - k * (1 - end)), rect.top + (low - rect.top) * k) + Offset(-s * w * .003, -w * .006);
        c.drawCircle(at, r, _fill(_mix(ink.deep, ink.goldDark, .45)));
        c.drawCircle(at + Offset(0, r * .5), r * .7, _fill(_mix(ink.deep, ink.goldDark, .15)));
      }
    }
  }

  /// Things that lie across the front, under the flap.
  void _across(Canvas c) {
    if (dress != EnvelopeDress.eid || tiny) return;
    final t = w * .036, y = rect.top + reach - w * .05;
    final band = Rect.fromLTWH(rect.left, y - t / 2, w, t);
    c.drawRect(band.shift(Offset(0, w * .006)), _soft(ink.shadow.withValues(alpha: .35), w * .006));
    c.drawRect(
      band,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_mix(_coral, Colors.white, .20), _coral, _mix(_coral, Colors.black, .22)],
        ).createShader(band),
    );
    c.drawRect(Rect.fromLTWH(rect.left, y - t * .34, w, math.max(.5, t * .06)), _fill(Colors.white.withValues(alpha: .35)));
    c.drawRect(Rect.fromLTWH(rect.left, y + t * .28, w, math.max(.5, t * .06)), _fill(Colors.white.withValues(alpha: .22)));
  }

  /// What holds the flap shut, drawn on the flap's own plane.
  void _closure(Canvas c, double lift, {double? floor}) {
    final tip = rect.top + reach;
    switch (dress) {
      case EnvelopeDress.jumuah:
        final r = tiny ? w * .105 : (w * .07).clamp(4.0, 30.0), at = Offset(cx, tip - r * .62);
        if (fine) _sprig(c, at, r);
        _wax(c, at, r);
      case EnvelopeDress.life:
        final r = tiny ? w * .105 : (w * .075).clamp(4.0, 32.0);
        _wax(c, Offset(cx, tip - r * .74), r);
      case EnvelopeDress.quiet:
        final r = tiny ? w * .10 : (w * .062).clamp(4.0, 28.0);
        _wax(c, Offset(cx, tip - r * .62), r);
      case EnvelopeDress.fasts:
        final r = tiny ? w * .105 : (w * .072).clamp(4.0, 30.0);
        _wax(c, Offset(cx, tip - r * .30), r);
      case EnvelopeDress.ramadan:
        if (tiny) {
          c.drawCircle(Offset(cx, tip), w * .10, _fill(ink.wax));
          c.drawCircle(Offset(cx, tip), w * .055, _fill(ink.ivory));
        } else {
          _lantern(c, Offset(cx, tip - w * .012), (w * .165).clamp(9.0, 64.0));
        }
      case EnvelopeDress.eid:
        if (tiny) {
          c.drawCircle(Offset(cx, tip - w * .05), w * .10, _fill(_coral));
        } else {
          _bow(c, Offset(cx, tip - w * .05), (w * .135).clamp(9.0, 60.0));
        }
      case EnvelopeDress.kind:
        final r = tiny ? w * .085 : (w * .042).clamp(3.2, 20.0);
        _button(c, Offset(cx, tip - r * 1.9), r);
      case EnvelopeDress.dear || EnvelopeDress.prophets || EnvelopeDress.loved || EnvelopeDress.heavy || EnvelopeDress.sky:
        _craftClosure(c, floor);
    }
  }

  /// The string that ties the kind envelope: wound while shut, let go as
  /// the flap lifts. It stays on the pocket's own button. Above a name
  /// ([floor]) its end lies to the side, away from where the name starts.
  void _string(Canvas c, {double? floor, bool rtl = false}) {
    if (dress != EnvelopeDress.kind || tiny) return;
    final (b, r) = held(floor);
    if (r <= .5) return;
    final a = Offset(cx, rect.top + reach - (w * .042).clamp(3.2, 20.0) * 1.9);
    final k = 1 - (flap / .16).clamp(0.0, 1.0);
    final wound = Path()..moveTo(b.dx - r * .72, b.dy);
    for (var i = 0; i < 2; i++) {
      final q = r * (.74 + i * .10);
      wound
        ..cubicTo(b.dx - q, b.dy - r * 1.1, a.dx + q, a.dy + r * 1.1, a.dx + q, a.dy)
        ..arcToPoint(Offset(a.dx - q, a.dy), radius: Radius.circular(q), clockwise: false)
        ..cubicTo(a.dx - q, a.dy + r * 1.1, b.dx + q, b.dy - r * 1.1, b.dx + q, b.dy)
        ..arcToPoint(Offset(b.dx - q, b.dy), radius: Radius.circular(q));
    }
    final string = _mix(ink.ivory, ink.gold, .18), st = (w * .0075).clamp(.8, 3.2);
    final s = rtl ? -1 : 1;
    final tail = floor == null
        ? (Path()
            ..moveTo(b.dx + r * .6, b.dy + r * .35)
            ..cubicTo(b.dx + r * 2.2, b.dy + r * 1.3, b.dx + r * 1.0, b.dy + r * 2.7, b.dx + r * 2.6, math.min(b.dy + r * (2.7 + .3 * (1 - k)), rect.bottom - r * .4)))
        : (Path()
            ..moveTo(b.dx + s * r * .7, b.dy + r * .2)
            ..cubicTo(b.dx + s * r * 2.0, b.dy + r * 1.1, b.dx + s * r * 2.9, b.dy - r * .5, b.dx + s * r * 4.2, b.dy + r * .5));
    void lay(Path p) {
      c.drawPath(p.shift(Offset(st * .3, st * .7)), _line(ink.shadow.withValues(alpha: .34), st * 1.1));
      c.drawPath(p, _line(string, st));
      c.drawPath(p, _line(ink.goldDark.withValues(alpha: .22), st * .3));
    }

    lay(tail);
    if (k > 0) {
      for (final m in wound.computeMetrics()) {
        lay(m.extractPath(0, m.length * k));
      }
    }
  }

  /// A round board button held by an eyelet.
  void _button(Canvas c, Offset at, double r) {
    if (!tiny) c.drawCircle(at + Offset(0, r * .16), r, _soft(ink.shadow.withValues(alpha: .5), r * .16));
    c.drawCircle(
      at,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-.4, -.5),
          radius: 1.2,
          colors: [_mix(ink.wax, Colors.white, .30), ink.wax, _mix(ink.wax, Colors.black, .28)],
        ).createShader(Rect.fromCircle(center: at, radius: r)),
    );
    if (r < 3) return;
    c.drawCircle(at, r * .82, _line(Colors.white.withValues(alpha: .16), r * .05));
    c.drawCircle(at, r * .26, _fill(const Color(0xffe2b766)));
    c.drawCircle(at, r * .13, _fill(ink.goldDark));
  }

  /// A silk bow: two loops, two tails and the knot over them.
  void _bow(Canvas c, Offset at, double s) {
    const silk = _coral;
    final light = _mix(silk, Colors.white, .34), dark = _mix(silk, const Color(0xff4d0f12), .55);
    c.save();
    c.translate(at.dx, at.dy);
    final parts = <(Path, Alignment, Alignment)>[];
    for (final k in [-1.0, 1.0]) {
      parts.add((
        Path()
          ..moveTo(k * s * .04, s * .02)
          ..cubicTo(k * s * .20, s * .34, k * s * .40, s * .58, k * s * (.60 + (k > 0 ? .06 : 0)), s * .98)
          ..lineTo(k * s * .36, s * .86)
          ..lineTo(k * s * .24, s * 1.06)
          ..cubicTo(k * s * .20, s * .62, k * s * .06, s * .36, -k * s * .04, s * .06)
          ..close(),
        Alignment.topCenter,
        Alignment.bottomCenter,
      ));
    }
    for (final k in [-1.0, 1.0]) {
      parts.add((
        Path()
          ..moveTo(0, -s * .08)
          ..cubicTo(k * s * .28, -s * .58, k * s * .94, -s * .66, k * s * 1.0, -s * .20)
          ..cubicTo(k * s * 1.04, s * .18, k * s * .42, s * .26, 0, s * .10)
          ..close(),
        k < 0 ? Alignment.centerRight : Alignment.centerLeft,
        k < 0 ? Alignment.centerLeft : Alignment.centerRight,
      ));
    }
    for (final (p, a, b) in parts) {
      c.drawPath(p.shift(Offset(0, s * .07)), _soft(ink.shadow.withValues(alpha: .34), s * .06));
      c.drawPath(
        p,
        Paint()
          ..shader = LinearGradient(begin: a, end: b, colors: [dark, silk, light, silk], stops: const [0, .34, .68, 1]).createShader(p.getBounds()),
      );
    }
    for (final k in [-1.0, 1.0]) {
      // The dark inside of each loop, and its creases.
      c.drawPath(
        Path()
          ..moveTo(k * s * .20, -s * .08)
          ..cubicTo(k * s * .42, -s * .36, k * s * .80, -s * .42, k * s * .84, -s * .18)
          ..cubicTo(k * s * .80, s * .02, k * s * .44, s * .04, k * s * .20, -s * .08)
          ..close(),
        _fill(dark.withValues(alpha: .62)),
      );
      for (final (y, l) in const [(-.05, .34), (.03, .40)]) {
        c.drawPath(Path()..moveTo(k * s * .08, s * y * .4)..quadraticBezierTo(k * s * .22, s * (y - .10), k * s * l, s * y), _line(dark.withValues(alpha: .5), s * .022));
      }
    }
    final knot = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(0, s * .01), width: s * .30, height: s * .34), Radius.circular(s * .10));
    c.drawRRect(knot.shift(Offset(0, s * .04)), _soft(ink.shadow.withValues(alpha: .45), s * .04));
    c.drawRRect(knot, Paint()..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [light, silk, dark]).createShader(knot.outerRect));
    c.drawPath(Path()..moveTo(-s * .05, -s * .13)..quadraticBezierTo(0, 0, -s * .04, s * .15), _line(dark.withValues(alpha: .45), s * .022));
    c.restore();
  }

  /// A small brass lantern hanging from the flap's tip.
  void _lantern(Canvas c, Offset top, double s) {
    c.save();
    c.translate(top.dx, top.dy);
    final brass = [_mix(ink.wax, Colors.white, .50), ink.wax, _mix(ink.wax, ink.goldDark, .75)];
    Paint metal(Rect r) => Paint()..shader = LinearGradient(colors: brass, stops: const [.05, .45, 1]).createShader(r);
    // What it throws on the paper around it.
    final glow = Rect.fromCircle(center: Offset(0, s * .60), radius: s * 1.25);
    c.drawCircle(
      glow.center,
      glow.width / 2,
      Paint()..shader = RadialGradient(colors: [const Color(0xffffc766).withValues(alpha: .55), const Color(0xffffb050).withValues(alpha: .16), const Color(0x00ffb050)], stops: const [0, .48, 1]).createShader(glow),
    );
    // Its hasp on the flap, and a ring.
    c.drawCircle(Offset(0, -s * .02), s * .085, metal(Rect.fromCircle(center: Offset(0, -s * .02), radius: s * .085)));
    c.drawCircle(Offset(0, s * .10), s * .085, _line(ink.wax, s * .035));
    final cap = Path()
      ..moveTo(-s * .06, s * .17)
      ..quadraticBezierTo(-s * .08, s * .30, -s * .27, s * .37)
      ..lineTo(s * .27, s * .37)
      ..quadraticBezierTo(s * .08, s * .30, s * .06, s * .17)
      ..close();
    final glass = Path()
      ..moveTo(-s * .22, s * .41)
      ..quadraticBezierTo(-s * .37, s * .62, -s * .20, s * .86)
      ..lineTo(s * .20, s * .86)
      ..quadraticBezierTo(s * .37, s * .62, s * .22, s * .41)
      ..close();
    final gb = glass.getBounds();
    c.drawPath(
      glass,
      Paint()..shader = const RadialGradient(center: Alignment(0, .25), radius: .85, colors: [Color(0xfffffbe6), Color(0xffffdf8e), Color(0xfff29a35), Color(0xffa9501a)], stops: [0, .30, .72, 1]).createShader(gb),
    );
    c.save();
    c.clipPath(glass);
    for (final x in [-.13, 0.0, .13]) {
      c.drawPath(
        Path()..moveTo(s * x * .8, s * .41)..quadraticBezierTo(s * x * 1.75, s * .62, s * x * .8, s * .86),
        _line(ink.goldDark.withValues(alpha: .75), s * .022),
      );
    }
    c.drawLine(Offset(-s * .4, s * .63), Offset(s * .4, s * .63), _line(ink.goldDark.withValues(alpha: .55), s * .018));
    c.restore();
    c.drawPath(glass, _line(_mix(ink.wax, ink.goldDark, .35), s * .024));
    for (final (y, half) in const [(.39, .285), (.875, .25)]) {
      final r = Rect.fromCenter(center: Offset(0, s * y), width: s * half * 2, height: s * .062);
      c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(s * .02)), metal(r));
    }
    c.drawPath(cap, metal(cap.getBounds()));
    final foot = Path()
      ..moveTo(-s * .17, s * .905)
      ..quadraticBezierTo(-s * .08, s * .96, 0, s * 1.06)
      ..quadraticBezierTo(s * .08, s * .96, s * .17, s * .905)
      ..close();
    c.drawPath(foot, metal(foot.getBounds()));
    c.restore();
  }

  /// Jasmine picked for Friday, its stem held by the wax.
  void _sprig(Canvas c, Offset seal, double r) {
    final leaf = _mix(ink.body, const Color(0xff9ccb83), .62), stem = _mix(leaf, ink.deep, .35);
    c.save();
    c.translate(seal.dx, seal.dy);
    c.rotate(-.42);
    final line = Path()
      ..moveTo(r * 1.5, r * .5)
      ..quadraticBezierTo(0, -r * .1, -r * 3.0, r * .30);
    final p = Path();
    void leafAt(double x, double y, double turn, double k) {
      final m = Matrix4.translationValues(x * r, y * r, 0)..rotateZ(turn);
      p.addPath(
        Path()
          ..moveTo(0, 0)
          ..quadraticBezierTo(-r * .50 * k, -r * .38 * k, -r * 1.05 * k, 0)
          ..quadraticBezierTo(-r * .50 * k, r * .30 * k, 0, 0),
        Offset.zero,
        matrix4: m.storage,
      );
    }

    leafAt(-.95, .02, .85, .92);
    leafAt(-1.15, .05, -.75, .95);
    leafAt(-1.95, .12, .75, .8);
    leafAt(-2.15, .16, -.80, .78);
    leafAt(-2.9, .28, .10, .7);
    leafAt(1.35, .42, 3.0, .7);
    c.drawPath(p.shift(Offset(0, r * .12)), _soft(ink.shadow.withValues(alpha: .5), r * .10));
    c.drawPath(line, _line(stem, r * .09));
    c.drawPath(p, _fill(leaf));
    for (final (x, y, k, a) in const [(-1.55, -.50, .52, .2), (-2.45, .55, .46, .9), (-1.25, .72, .40, .5)]) {
      final at = Offset(x * r, y * r);
      c.drawPath(jasmine(at + Offset(0, r * .07), r * k, a), _soft(ink.shadow.withValues(alpha: .45), r * .06));
      c.drawPath(jasmine(at, r * k, a), _fill(ink.ivory));
      c.drawCircle(at, r * k * .20, _fill(ink.wax));
    }
    c.restore();
  }

  /// A pressed seal in the dress's own wax and with its own mark.
  void _wax(Canvas c, Offset at, double r) {
    final wax = Path();
    for (var i = 0; i <= 60; i++) {
      final a = i * math.pi / 30;
      final q = r * (1 + .035 * math.cos(5 * a + .6) + .018 * math.cos(8 * a));
      final p = at + Offset(math.cos(a) * q, math.sin(a) * q);
      i == 0 ? wax.moveTo(p.dx, p.dy) : wax.lineTo(p.dx, p.dy);
    }
    wax.close();
    if (r > 5) c.drawPath(wax.shift(Offset(0, r * .10)), _soft(ink.shadow.withValues(alpha: .6), r * .12));
    c.drawPath(
      wax,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-.35, -.45),
          radius: 1.05,
          colors: [_mix(ink.wax, Colors.white, dress == EnvelopeDress.life ? .36 : .58), ink.wax, _mix(ink.wax, ink.goldDark, .55)],
          stops: const [0, .52, 1],
        ).createShader(Rect.fromCircle(center: at, radius: r)),
    );
    final mark = ink.goldDark.withValues(alpha: .88);
    if (r < 6) {
      if (dress != EnvelopeDress.quiet) c.drawCircle(at, r * .42, _fill(ink.goldDark));
      return;
    }
    c.drawCircle(at, r * .78, _line(ink.goldDark.withValues(alpha: .55), r * .05));
    c.drawCircle(at + Offset(0, r * .03), r * .78, _line(Colors.white.withValues(alpha: .35), r * .03));
    void press(Path p) {
      c.drawPath(p.shift(Offset(0, r * .035)), _fill(Colors.white.withValues(alpha: .5)));
      c.drawPath(p, _fill(mark));
    }

    switch (dress) {
      case EnvelopeDress.quiet:
        return;
      case EnvelopeDress.fasts:
        // The young crescent, bright on its evening.
        c.drawCircle(at, r * .66, _fill(_mix(ink.goldDark, ink.deep, .45)));
        c.drawPath(
          Path.combine(
            PathOperation.difference,
            Path()..addOval(Rect.fromCircle(center: at + Offset(r * .02, 0), radius: r * .50)),
            Path()..addOval(Rect.fromCircle(center: at + Offset(-r * .17, -r * .11), radius: r * .43)),
          ),
          _fill(ink.ivory),
        );
      case EnvelopeDress.life:
        // A rose from above: petals closing on their heart.
        for (final (q, n, turn) in const [(.62, 6, 0.0), (.44, 5, .5), (.26, 4, .2)]) {
          final petals = Path();
          for (var i = 0; i < n; i++) {
            final a = turn + i * 2 * math.pi / n;
            petals.addOval(Rect.fromCircle(center: at + Offset(math.cos(a), math.sin(a)) * r * q * .55, radius: r * q * .48));
          }
          c.drawPath(petals, _fill(_mix(ink.wax, ink.goldDark, .30 + (.62 - q) * .9)));
          c.drawPath(petals.shift(Offset(0, r * .02)), _line(Colors.white.withValues(alpha: .22), r * .028));
        }
        c.drawCircle(at, r * .10, _fill(ink.goldDark));
      default:
        press(jasmine(at, r * .64));
        c.drawCircle(at, r * .10, _fill(_mix(ink.gold, Colors.white, .4)));
    }
  }
}
