import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/presentation/widgets/design/ornament/ornament_geometry.dart';
import 'package:huda/presentation/widgets/home/home_lit_hour.dart'
    show paintHomeRosette;

import 'day_metrics.dart';
import 'day_moment.dart';
import 'day_rule.dart';
import 'day_scene.dart';

/// The views a band has painted: the one it shows, and the one it is
/// crossing over from (another hour of the same day, or another window size).
@immutable
class DayViews {
  const DayViews({this.view, this.before, required this.shown});
  final DayPanorama? view, before;

  /// How far [view] has come up over [before], or over the band's colour.
  final Animation<double> shown;
}

/// Paints Home's band with its day: the ground, the view, what opens onto
/// it, the everyday girih and the gilt rule on the foot.
class DayBandPainter extends CustomPainter {
  DayBandPainter({
    required this.moment,
    required this.views,
    required this.clock,
    required this.metrics,
    required this.foot,
    required this.opening,
    required this.gradient,
    required this.tokens,
    required this.rtl,
    required this.dark,
    required this.textTop,
    required this.textShown,
    this.shown,
    this.floor = 0,
    this.scrolled = 0,
    this.flat = true,
    this.beside = false,
    this.leafOnly = false,
  }) : super(repaint: Listenable.merge([clock, views.shown]));

  final DayMoment moment;
  final DayViews views;

  /// The slow time the view moves in.
  final ValueListenable<double> clock;
  final DayMetrics metrics;
  final DayFoot foot;
  final DayOpening opening;
  final LinearGradient gradient;
  final HudaTokens tokens;
  final bool rtl, dark;
  final double textTop, textShown;

  /// The header's height now, and its height once it is only the toolbar.
  final double? shown;
  final double floor, scrolled;

  /// The foot is straight while the day is closed. A themed Home's hero
  /// already ends on a curve.
  final bool flat;

  /// The hero is beside this band, not above it.
  final bool beside;

  /// Only the turning leaf, above the greeting.
  final bool leafOnly;

  static const _module = 44.0;
  bool get _lattice => metrics.place == DayPlace.band;
  Color get _under => gradient.colors.last;
  static double _part(double x, double a, double b, [Curve c = Curves.easeInOut]) =>
      DayMoment.part(x, a, b, c);

  @override
  void paint(Canvas canvas, Size size) {
    final m = metrics, f = moment.foot;
    const curve = DayMetrics.curve;
    final y = foot.y, sag = foot.sag;
    canvas.save();
    canvas.clipPath(
      opening == DayOpening.leaf && !leafOnly
          ? foot.path(size, flat ? 0 : -2)
          : foot.path(size),
    );
    final full = Rect.fromLTRB(0, m.strip && !flat ? -2 : 0, size.width, y + curve);
    final ground = Paint()
      ..shader = gradient.createShader(
        Rect.fromLTWH(
          0,
          0,
          size.width,
          math.max(1, _lattice ? math.min(m.band, shown ?? m.band) : 1),
        ),
      );
    if (leafOnly) {
      _leaf(canvas, size, full, y, sag, ground);
      canvas.restore();
      return;
    }
    canvas.drawRect(full, ground);
    final view = views.view;
    final open = view == null
        ? 0.0
        : switch (opening) {
            DayOpening.lattice => moment.open,
            DayOpening.halo => moment.bloom,
            DayOpening.leaf => moment.turn,
          };
    if (view != null && open > 0) {
      _view(canvas, size, full);
      _settle(canvas, size, full);
    }
    if (view != null && !moment.rest && !moment.again) {
      final source = _at(view, view.source, size);
      switch (opening) {
        case DayOpening.lattice:
          _screen(canvas, size, full, source, ground, open);
        case DayOpening.halo:
          _halo(canvas, size, full, source, ground);
        case DayOpening.leaf:
          break;
      }
    }
    if (moment.leaving > 0) {
      canvas.saveLayer(
        full,
        Paint()..color = Color.fromRGBO(0, 0, 0, _part(moment.leaving, 0, .7)),
      );
      canvas.drawRect(full, ground);
      canvas.restore();
    }
    if (_lattice) {
      _girih(
        canvas,
        size,
        open *
            (views.before == null ? views.shown.value : 1) *
            (1 - _part(moment.leaving, 0, .7)),
      );
    }
    if (scrolled > 0) {
      canvas.drawRect(
        full,
        Paint()
          ..color = gradient.colors.first.withValues(
            alpha: Curves.easeInQuad.transform(
              (scrolled / math.max(1, m.height - floor)).clamp(0.0, 1.0),
            ),
          ),
      );
    }
    canvas.restore();
    _rule(canvas, size, y, sag, f);
  }

  /// Where [u], in a view's own units, falls on the band.
  Offset _at(DayPanorama view, Offset u, Size size) {
    final k = metrics.width / view.W;
    final x = u.dx * k, y = (u.dy - view.foot) * k + metrics.height;
    return Offset(rtl ? size.width - x : x, y);
  }

  void _view(Canvas canvas, Size size, Rect full) {
    final up = views.shown.value;
    void show(DayPanorama view) {
      canvas.save();
      if (rtl) {
        canvas.translate(size.width, 0);
        canvas.scale(-1, 1);
      }
      canvas.translate(0, metrics.height - scrolled * .55);
      // The scale it was painted at, except while a window is being resized
      // and its new painting is not ready. The sky's top is the band's own
      // colour, so a shorter view leaves no edge.
      canvas.scale(metrics.width / view.W);
      canvas.translate(0, -view.foot);
      view.show(canvas, clock.value, moment.rise, scrolled * .12);
      canvas.restore();
    }

    final before = views.before;
    if (up < 1 && before != null && before.alive) show(before);
    if (up >= 1) return show(views.view!);
    canvas.saveLayer(full, Paint()..color = Color.fromRGBO(0, 0, 0, up));
    show(views.view!);
    canvas.restore();
  }

  /// Settles the view behind large text and under the chrome above it.
  void _settle(Canvas canvas, Size size, Rect full) {
    final m = metrics;
    void fall(double from, double to, List<double> alpha, List<double> stops) {
      final box = Rect.fromLTRB(0, from, size.width, to);
      canvas.drawRect(
        box,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [for (final a in alpha) _under.withValues(alpha: a)],
            stops: stops,
          ).createShader(box),
      );
    }

    if (m.big) {
      // Large text crosses the whole view: the day stands back behind it,
      // evenly from side to side.
      final end = textTop + m.textHeight, tall = end + 96, a = textShown;
      if (end > 0) {
        fall(0, tall, [.84 * a, .8 * a, .3 * a, 0], [
          0,
          math.max(0, end - 4) / tall,
          (end + 44) / tall,
          1,
        ]);
      }
    }
    // One sky with the chrome above it.
    if (m.strip) fall(full.top, m.low ? 34 : 64, const [1, .62, 0], const [0, .4, 1]);
  }

  /// The gilt rule rides on the foot.
  void _rule(Canvas canvas, Size size, double y, double sag, double f) {
    final a = flat ? f : 1.0;
    if (a <= 0) return;
    canvas.drawPath(
      Path()
        ..moveTo(0, y)
        ..quadraticBezierTo(size.width / 2, y + sag * 2, size.width, y),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = tokens.stroke.hairline + .6 * f
        ..shader = LinearGradient(
          colors: [
            for (final (i, k) in const [.35, .95, .6, 1.0, .5].indexed)
              Color.lerp(
                tokens.gilt,
                Colors.white,
                i == 3 ? .35 * f : 0,
              )!.withValues(alpha: flat ? k * a : .55 + (k - .55) * f),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, 1)),
    );
  }

  static double _grow(double q) => .36 + .14 * _part(q, .2, .6);

  /// Classic: the closed lattice in front of the day, star by star.
  void _screen(
    Canvas canvas,
    Size size,
    Rect full,
    Offset source,
    Paint ground,
    double open,
  ) {
    const spread = 1.35;
    final far = math.max(
      (source - Offset(rtl ? size.width : 0, 0)).distance,
      1,
    );
    final stars = [
      for (double y = 0; y <= full.bottom + _module; y += _module)
        for (double x = 0; x <= size.width + _module; x += _module)
          if (((Offset(x, y) - source).distance / far).clamp(0.0, 1.0)
              case final d)
            (Offset(x, y), open * (1.25 + spread) - d * spread, d),
    ];
    if (open > 0 && stars.any((s) => s.$2 < .96)) {
      canvas.saveLayer(full, Paint());
      canvas.drawRect(full, ground);
      final cut = Paint()..blendMode = BlendMode.dstOut;
      // The stars grow until their tips meet, the old star-and-cross; then
      // the crosses clear and only the gilt tracery is left, and it goes too.
      for (final (p, q, _) in stars) {
        if (q <= .16) continue;
        final cross = _part(q, .56, .96);
        if (cross > 0) {
          canvas.drawRect(
            Rect.fromCenter(center: p, width: _module, height: _module),
            Paint()
              ..isAntiAlias = false
              ..blendMode = BlendMode.dstOut
              ..color = Color.fromRGBO(0, 0, 0, cross),
          );
        }
        if (cross < 1) {
          canvas.drawPath(OrnamentGeometry.khatam(p, _module * _grow(q)), cut);
        }
      }
      canvas.restore();
    }
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    final light = Color.lerp(tokens.gilt, Colors.white, .3)!;
    final fill = Paint();
    for (final (p, q, d) in stars) {
      // Light gathers behind each star, then the star lets it through.
      final lit = _part(moment.glow * 2 - d, 0, 1);
      if (lit <= 0 || q > 1.25) continue;
      final held = lit * (1 - _part(q, .22, .62)), first = _part(q, 0, .2);
      final shape = OrnamentGeometry.khatam(p, _module * _grow(q));
      if (held > 0) {
        fill.shader = RadialGradient(
          colors: [
            light.withValues(alpha: (.18 + .74 * first) * held),
            tokens.gilt.withValues(alpha: (.05 + .62 * first) * held),
          ],
        ).createShader(Rect.fromCircle(center: p, radius: _module * .4));
        canvas.drawPath(shape, fill);
      }
      final edge = lit * (1 - _part(q, .78, 1.24));
      if (edge <= 0) continue;
      canvas.drawPath(
        shape,
        line..color = light.withValues(alpha: (.35 + .5 * _part(q, 0, .3)) * edge),
      );
      canvas.drawPath(
        OrnamentGeometry.polygon(
          p + const Offset(_module / 2, _module / 2),
          _module * .16,
          sides: 4,
          rotation: 0,
        ),
        line
          ..color = tokens.gilt.withValues(
            alpha: .3 * lit * (1 - _part(q, .5, .8)),
          ),
      );
    }
  }

  /// Prayer today: a flower of the halo's own five petals. The light falls
  /// from the halo, then the petals open ring by ring, each one a window.
  void _halo(Canvas canvas, Size size, Rect full, Offset c, Paint ground) {
    final q = moment.bloom;
    final light = Color.lerp(tokens.gilt, Colors.white, .3)!;
    const n = 5, rings = 3, gap = .17, own = .62;
    final far = [
      full.topLeft,
      full.topRight,
      full.bottomLeft,
      full.bottomRight,
    ].map((p) => (p - c).distance).reduce(math.max);
    // The last ring's petals reach past the farthest corner.
    final first = math.min(size.height * .92, 270.0);
    final step = math.sqrt(math.max(far / .43, first * 2) / first);
    double at(int ring, int i) =>
        ((q * (gap * (rings - 1) + own + .064) - ring * gap - i * .016) / own)
            .clamp(0.0, 1.0);
    const open = Cubic(.32, .06, .22, 1);
    Path petal(int ring, int i, double t) {
      final s = first * math.pow(step, ring) * open.transform(t);
      final wide = _part(t, .5, 1);
      final o = Path()
        ..addOval(
          Rect.fromCenter(
            center: Offset(0, -s * .28),
            width: s * (.22 + .24 * wide),
            height: s * (.34 + .14 * wide),
          ),
        );
      final a =
          (rtl ? -1 : 1) * (i * 2 * math.pi / n + ring * math.pi / n);
      return o.transform(
        (Matrix4.translationValues(c.dx, c.dy, 0)..rotateZ(a)).storage,
      );
    }

    final flower = [
      for (int r = 0; r < rings; r++)
        [
          for (int i = 0; i < n; i++)
            if (at(r, i) > 0) (petal(r, i, at(r, i)), at(r, i)),
        ],
    ];
    final heart = Path()
      ..addOval(
        Rect.fromCircle(center: c, radius: first * .15 * open.transform(at(0, 0))),
      );
    final left = 1 - _part(q, .72, .95);
    if (left > 0) {
      canvas.saveLayer(full, Paint()..color = Color.fromRGBO(0, 0, 0, left));
      canvas.drawRect(full, ground);
      final cut = Paint()..blendMode = BlendMode.dstOut;
      void window(Path p, double t) => canvas.drawPath(
        p,
        cut..color = Color.fromRGBO(0, 0, 0, _part(t, .06, .34)),
      );
      for (final (p, t) in flower.expand((ring) => ring)) {
        window(p, t);
      }
      window(heart, at(0, 0));
      canvas.restore();
    }
    // Each ring opens from behind the one before it.
    Path inner = heart;
    for (final ring in flower) {
      final lit = ring.any((p) => p.$2 < .84);
      if (lit) {
        canvas.save();
        canvas.clipPath(
          Path.combine(
            PathOperation.difference,
            Path()..addRect(full.inflate(4)),
            inner,
          ),
        );
        for (final (p, t) in ring) {
          final box = p.getBounds();
          final held = _part(t, 0, .1) * (1 - _part(t, .14, .5));
          if (held > 0) {
            canvas.drawPath(
              p,
              Paint()
                ..shader = RadialGradient(
                  colors: [
                    light.withValues(alpha: .7 * held),
                    tokens.gilt.withValues(alpha: .16 * held),
                  ],
                ).createShader(
                  Rect.fromCircle(
                    center: box.center,
                    radius: box.longestSide * .6,
                  ),
                ),
            );
          }
          final edge = _part(t, 0, .1) * (1 - _part(t, .42, .84));
          if (edge > 0) {
            canvas.drawPath(
              p,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.3
                ..color = light.withValues(alpha: .85 * edge),
            );
          }
        }
        canvas.restore();
      }
      for (final (p, _) in ring) {
        inner = Path.combine(PathOperation.union, inner, p);
      }
    }
    // The light on its way down from the halo.
    final fall = _part(moment.seconds, .40, .90, Curves.easeInOutCubic);
    if (fall <= 0 || q >= .3) return;
    final from = beside
        ? Offset(rtl ? size.width + 14 : -14, c.dy * .55)
        : Offset(size.width / 2, -26);
    final p = Offset(
      from.dx + (c.dx - from.dx) * fall,
      from.dy + (c.dy - from.dy) * fall - 16 * math.sin(math.pi * fall),
    );
    final a =
        (beside ? _part(fall, .08, .4) : _part(p.dy, 16, 74)) *
        (1 - _part(q, .08, .26));
    canvas.drawCircle(
      p,
      46,
      Paint()
        ..shader = RadialGradient(
          colors: [
            light.withValues(alpha: .55 * a),
            tokens.gilt.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: p, radius: 46)),
    );
    paintHomeRosette(canvas, p, 7 + 5 * fall, light.withValues(alpha: a));
  }

  /// Quran journey: a leaf with this Home's gilt rule and rosette. Its corner
  /// lifts and it turns towards the hero, the way the language reads.
  void _leaf(
    Canvas canvas,
    Size size,
    Rect full,
    double y,
    double sag,
    Paint ground,
  ) {
    final q = moment.turn;
    if (q >= 1) return;
    final w = size.width, h = full.bottom;
    canvas.save();
    if (rtl) {
      canvas.translate(w, 0);
      canvas.scale(-1, 1);
    }
    final a = .44 * (1 - .72 * q), lean = math.tan(a);
    // The fold: through (f, h), leaning to the free edge at the top.
    final f = w + 6 - (w + 10 + h * lean) * q;
    final u = Offset(math.sin(a), -math.cos(a));
    final n = Offset(math.cos(a), math.sin(a));
    final o = Offset(f, h);
    Path half(double side) => Path()
      ..addPolygon([
        o + u * 3000,
        o - u * 3000,
        o - u * 3000 + n * (4000 * side),
        o + u * 3000 + n * (4000 * side),
      ], true);
    Shader along(List<Color> colors, List<double> stops, double reach) =>
        LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: colors,
          stops: stops,
          transform: _Along(o, a, reach),
        ).createShader(const Rect.fromLTWH(0, 0, 1, 1));
    void face(Color rule, double alpha, {bool back = false}) {
      final write = back ? 1.0 : _part(moment.seconds, .42, 1.0);
      if (write <= 0) return;
      final line = Paint()
        ..style = PaintingStyle.stroke
        ..color = rule.withValues(alpha: .8 * alpha * write);
      for (final (inset, stroke) in const [(12.0, 1.3), (16.5, .7)]) {
        final r = Rect.fromLTRB(
          inset,
          inset + 2,
          w - inset,
          math.max(inset + 4, y - inset + 4),
        );
        canvas.drawPath(
          Path()
            ..moveTo(r.left, r.bottom)
            ..lineTo(r.left, r.top)
            ..lineTo(r.right, r.top)
            ..lineTo(r.right, r.bottom)
            ..quadraticBezierTo(w / 2, r.bottom + sag * 1.9, r.left, r.bottom),
          line..strokeWidth = stroke,
        );
      }
      if (y <= 70) return;
      final c = Offset(w / 2, (y + sag * .7) / 2 + 2);
      final reach = math.min(w * .27, 150.0) * write;
      for (final k in const [-1.0, 1.0]) {
        final from = c + Offset(k * 18, 0), to = c + Offset(k * (18 + reach), 0);
        canvas.drawLine(
          from,
          to,
          Paint()
            ..strokeWidth = 1
            ..shader = LinearGradient(
              begin: k > 0 ? Alignment.centerLeft : Alignment.centerRight,
              end: k > 0 ? Alignment.centerRight : Alignment.centerLeft,
              colors: [
                rule.withValues(alpha: .9 * alpha * write),
                rule.withValues(alpha: 0),
              ],
            ).createShader(Rect.fromPoints(from, to + const Offset(0, 1))),
        );
      }
      paintHomeRosette(canvas, c, 9, rule.withValues(alpha: alpha * write));
    }

    // The leaf still lying down.
    canvas.save();
    canvas.clipPath(half(-1));
    canvas.drawRect(full, ground);
    face(tokens.gilt, .8);
    canvas.restore();
    if (q > 0) {
      // Its shadow on the day. It thins out over the hero, where the leaf
      // stands higher.
      canvas.save();
      canvas.clipPath(half(1));
      final wide = Rect.fromLTRB(0, -110, w, h);
      canvas.saveLayer(wide, Paint());
      canvas.drawRect(
        wide,
        Paint()
          ..shader = along(
            [
              Colors.black.withValues(alpha: .42),
              Colors.black.withValues(alpha: .12),
              Colors.transparent,
            ],
            const [0, .4, 1],
            26 + 60 * math.sin(math.pi * q),
          ),
      );
      canvas.drawRect(
        wide,
        Paint()
          ..blendMode = BlendMode.dstIn
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: const [
              Color(0x00FFFFFF),
              Color(0x40FFFFFF),
              Color(0xFFFFFFFF),
              Color(0xFFFFFFFF),
            ],
            stops: [0, 70 / wide.height, 124 / wide.height, 1],
          ).createShader(wide),
      );
      canvas.restore();
      canvas.restore();
      // The turned part, seen from behind and a little foreshortened.
      final flat = 1 - .42 * math.sin(math.pi * q);
      Offset over(Offset p) {
        final d = p - o;
        final side = d.dx * u.dx + d.dy * u.dy, off = d.dx * n.dx + d.dy * n.dy;
        return o + u * side - n * (off * flat);
      }

      final zero = over(Offset.zero);
      final ex = over(const Offset(1, 0)) - zero;
      final ey = over(const Offset(0, 1)) - zero;
      final turn = Matrix4.identity()
        ..setEntry(0, 0, ex.dx)
        ..setEntry(1, 0, ex.dy)
        ..setEntry(0, 1, ey.dx)
        ..setEntry(1, 1, ey.dy)
        ..setEntry(0, 3, zero.dx)
        ..setEntry(1, 3, zero.dy);
      final lifted = Path.combine(
        PathOperation.intersect,
        half(1),
        foot.path(size, 0),
      );
      canvas.drawPath(
        lifted.transform(turn.storage).shift(const Offset(-5, 5)),
        Paint()
          ..color = Colors.black.withValues(alpha: .34)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 13),
      );
      final sheet = Rect.fromLTRB(-20, -20, w + 20, h + 20);
      canvas.save();
      canvas.transform(turn.storage);
      canvas.clipPath(lifted);
      canvas.drawRect(
        sheet,
        Paint()
          ..color = dark
              ? Color.lerp(tokens.chromeEnd, Colors.white, .09)!
              : Color.lerp(tokens.gilt, Colors.white, .88)!,
      );
      face(
        dark ? tokens.gilt : Color.lerp(tokens.gilt, Colors.black, .22)!,
        .9,
        back: true,
      );
      // Paper bending over the fold: dark in the crease, light on the crest.
      canvas.drawRect(
        sheet,
        Paint()
          ..shader = along(
            [
              Colors.black.withValues(alpha: .34),
              Colors.black.withValues(alpha: .10),
              Colors.white.withValues(alpha: dark ? .10 : .5),
              Colors.black.withValues(alpha: 0),
            ],
            const [0, .3, .56, 1],
            30 + 44 * math.sin(math.pi * q),
          ),
      );
      canvas.restore();
    }
    canvas.restore();
  }

  /// Home's everyday girih. Once the day is open it stays along the top.
  void _girih(Canvas canvas, Size size, double open) {
    final h = metrics.band;
    final rect = Rect.fromLTWH(0, 0, size.width, h);
    canvas.saveLayer(
      rect,
      Paint()..color = Color.fromRGBO(0, 0, 0, .35 * (1 - .35 * open)),
    );
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = tokens.stroke.hairline
      ..color = tokens.gilt.withValues(alpha: .5);
    for (double y = 0; y <= h + _module; y += _module) {
      for (double x = 0; x <= size.width + _module; x += _module) {
        canvas.drawPath(OrnamentGeometry.khatam(Offset(x, y), _module * .36), p);
        canvas.drawPath(
          OrnamentGeometry.polygon(
            Offset(x + _module / 2, y + _module / 2),
            _module * .16,
            sides: 4,
            rotation: 0,
          ),
          p,
        );
      }
    }
    final fade = Paint()..blendMode = BlendMode.dstIn;
    canvas.drawRect(
      rect,
      fade
        ..shader = LinearGradient(
          begin: rtl ? Alignment.centerRight : Alignment.centerLeft,
          end: rtl ? Alignment.centerLeft : Alignment.centerRight,
          colors: const [Color(0x00FFFFFF), Color(0xFFFFFFFF)],
        ).createShader(rect),
    );
    if (open > 0) {
      canvas.drawRect(
        rect,
        fade
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              const Color(0xFFFFFFFF),
              Color.fromRGBO(255, 255, 255, 1 - open),
            ],
            stops: [.1, 1 - .15 * open],
          ).createShader(rect),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(DayBandPainter old) =>
      old.moment != moment ||
      old.views.view != views.view ||
      old.views.before != views.before ||
      old.clock != clock ||
      old.metrics != metrics ||
      old.foot != foot ||
      old.opening != opening ||
      old.gradient != gradient ||
      old.tokens != tokens ||
      old.rtl != rtl ||
      old.dark != dark ||
      old.textTop != textTop ||
      old.textShown != textShown ||
      old.shown != shown ||
      old.floor != floor ||
      old.scrolled != scrolled ||
      old.flat != flat ||
      old.beside != beside;
}

/// Runs a unit gradient from [o] along the fold's normal, over [reach].
class _Along extends GradientTransform {
  const _Along(this.o, this.angle, this.reach);
  final Offset o;
  final double angle, reach;
  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.translationValues(o.dx, o.dy, 0)
        ..rotateZ(angle)
        ..scaleByDouble(reach, reach, 1, 1);
}
