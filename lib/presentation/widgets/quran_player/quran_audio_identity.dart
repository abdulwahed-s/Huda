import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/presentation/widgets/design/feature_identity.dart';
import 'package:huda/presentation/widgets/design/ornament/ornaments.dart';

final FeatureIdentity quranAudioIdentity = FeatureIdentity(
  id: 'quran-audio',
  motif: 'The arabesque vine: a waving stem whose tendrils curl into coils',
  count: 2,
  rhythm: IdentityRhythm.band,
  material: IdentityMaterial.brass,
  headerArt: (style) => ArabesqueVinePainter(style: style, coils: 2),
  emptyArt: (style) => ArabesqueVinePainter(style: style, coils: 2),
);

final FeatureIdentity quranRadioIdentity = FeatureIdentity(
  id: 'quran-audio',
  motif: 'The open vine: the scroll runs off both edges',
  count: 3,
  rhythm: IdentityRhythm.band,
  material: IdentityMaterial.brass,
  headerArt: (style) =>
      ArabesqueVinePainter(style: style, coils: 3, open: true),
  emptyArt: (style) => ArabesqueVinePainter(style: style, coils: 3, open: true),
);

class ArabesqueVinePainter extends CustomPainter {
  ArabesqueVinePainter({
    required this.style,
    this.coils,
    this.open = false,
    this.grow = 1,
    this.growth,
    this.leadingSpace = 0,
    this.textDirection = TextDirection.ltr,
  }) : super(repaint: growth);

  final OrnamentStyle style;

  final int? coils;
  final bool open;
  final double grow;
  final Animation<double>? growth;

  final double leadingSpace;
  final TextDirection textDirection;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    if (textDirection == TextDirection.rtl) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    final box = Rect.fromLTRB(
      size.width * leadingSpace,
      0,
      size.width,
      size.height,
    );
    final g = (growth?.value ?? grow).clamp(0.0, 1.0);
    if (g <= 0) return;
    final pad = open ? 0.0 : style.stroke * 4;
    final reveal = Rect.fromLTRB(
      box.left - pad,
      0,
      box.left - pad + (box.width + pad * 2) * g,
      size.height,
    );
    if (!open) {
      canvas
        ..save()
        ..clipRect(reveal);
      _paintVine(canvas, box);
      canvas.restore();
      return;
    }
    // The open vine runs off both ends: it fades out softly inside its box
    // instead of being sliced at the box (or screen) edge.
    final bounds = Offset.zero & size;
    canvas
      ..save()
      ..clipRect(reveal)
      ..saveLayer(bounds, Paint());
    // Keep the coils off the band's bottom edge (the art box overhangs it).
    _paintVine(
      canvas,
      Rect.fromLTRB(box.left, box.top, box.right, box.bottom - box.height * 0.08),
    );
    final fade = (box.width * 0.2).clamp(0.0, box.width / 2);
    final stop = box.width == 0 ? 0.0 : fade / box.width;
    canvas
      ..drawRect(
        bounds,
        Paint()
          ..blendMode = BlendMode.dstIn
          ..shader = LinearGradient(
            colors: const [
              Color(0x00000000),
              Color(0xFF000000),
              Color(0xFF000000),
              Color(0x00000000),
            ],
            stops: [0, stop, 1 - stop, 1],
          ).createShader(box),
      )
      ..restore()
      ..restore();
  }

  void _paintVine(Canvas canvas, Rect area) {
    var box = area;
    final tip = open ? 0.0 : box.height * 0.22;
    box = Rect.fromLTRB(box.left + tip, box.top, box.right - tip, box.bottom);
    final n = coils ?? math.max(2, (box.width / (box.height * 1.5)).round());
    final half = math.min(box.width / n, box.height * 1.6);
    final total = half * n;
    final left = box.left + (box.width - total) / 2;
    final cy = box.center.dy;
    final amp = math.min(box.height * 0.3, half * 0.34);
    final r = math.min(half * 0.32, amp * 0.92);
    final stroke = style.stroke;
    final from = open ? -1 : 0;
    final to = open ? n : n - 1;

    for (var i = from; i <= to; i++) {
      final x0 = left + i * half;
      final x1 = x0 + half;
      final xm = (x0 + x1) / 2;
      // Segments wholly outside the box are masked away (see [paint]).
      if (open && (x1 <= box.left || x0 >= box.right)) continue;
      final color = style.color;
      final line = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color;
      final leafFill = Paint()..color = color.withValues(alpha: color.a * 0.35);

      final s = i.isEven ? -1.0 : 1.0;
      final k = half * 0.36;
      final lift = amp * 1.33;
      final a = Offset(x0, cy);
      final b = Offset(x0 + k, cy + s * lift);
      final c = Offset(x1 - k, cy + s * lift);
      final d = Offset(x1, cy);
      final stem = Path()
        ..moveTo(a.dx, a.dy)
        ..cubicTo(b.dx, b.dy, c.dx, c.dy, d.dx, d.dy);

      final center = Offset(xm + half * 0.02, cy - s * amp * 0.3);
      const turns = 1.85 * math.pi;
      const steps = 48;
      final spiral = <Offset>[
        for (var j = 0; j <= steps; j++)
          () {
            final t = j / steps;
            final theta = t * turns;
            final rr = r * (1 - 0.78 * t);
            return center +
                Offset(math.cos(theta) * rr, -s * math.sin(theta) * rr);
          }(),
      ];
      final branch = _cubicPoint(a, b, c, d, 0.6);
      final along = _cubicPoint(a, b, c, d, 0.64) - branch;
      final start = spiral.first;
      final tendril = Path()
        ..moveTo(branch.dx, branch.dy)
        ..cubicTo(
          branch.dx + along.dx * 2.2,
          branch.dy + along.dy * 2.2,
          start.dx,
          start.dy + s * r * 0.9,
          start.dx,
          start.dy,
        );
      for (final p in spiral.skip(1)) {
        tendril.lineTo(p.dx, p.dy);
      }

      final end = spiral.last;
      final heart = _leaf(end, end - spiral[spiral.length - 6], r * 0.7);

      final bud = _leaf(d, Offset(half * 0.18, s * amp), r * 0.55);

      canvas
        ..drawPath(stem, line)
        ..drawPath(tendril, line);
      if (!open && i == 0) {
        final first = _leaf(a, a - b, tip * 1.1);
        canvas
          ..drawPath(first, leafFill)
          ..drawPath(first, line);
      }
      if (!open && i == to) {
        final last = _leaf(d, d - c, tip * 1.1);
        canvas
          ..drawPath(last, leafFill)
          ..drawPath(last, line);
      }
      canvas
        ..drawPath(heart, leafFill)
        ..drawPath(heart, line);
      if (i < to || open) {
        canvas
          ..drawPath(bud, leafFill)
          ..drawPath(bud, line);
      }
    }
  }

  static Path _leaf(Offset base, Offset dir, double length) {
    final u = dir.distance == 0 ? const Offset(1, 0) : dir / dir.distance;
    final n = Offset(-u.dy, u.dx);
    final tip = base + u * length;
    final w = length * 0.42;
    final mid = base + u * (length * 0.42);
    return Path()
      ..moveTo(base.dx, base.dy)
      ..quadraticBezierTo(mid.dx + n.dx * w, mid.dy + n.dy * w, tip.dx, tip.dy)
      ..quadraticBezierTo(
        mid.dx - n.dx * w,
        mid.dy - n.dy * w,
        base.dx,
        base.dy,
      )
      ..close();
  }

  static Offset _cubicPoint(Offset a, Offset b, Offset c, Offset d, double t) {
    final u = 1 - t;
    return a * (u * u * u) +
        b * (3 * u * u * t) +
        c * (3 * u * t * t) +
        d * (t * t * t);
  }

  @override
  bool shouldRepaint(ArabesqueVinePainter old) =>
      old.style != style ||
      old.coils != coils ||
      old.open != open ||
      old.grow != grow ||
      old.growth != growth ||
      old.leadingSpace != leadingSpace ||
      old.textDirection != textDirection;
}

class QuranVoiceGlyph extends StatefulWidget {
  const QuranVoiceGlyph({
    super.key,
    required this.playing,
    this.size = 24,
    this.color,
  });

  final bool playing;
  final double size;
  final Color? color;

  @override
  State<QuranVoiceGlyph> createState() => _QuranVoiceGlyphState();
}

class _QuranVoiceGlyphState extends State<QuranVoiceGlyph>
    with SingleTickerProviderStateMixin {
  late final AnimationController _turn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 6000),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(QuranVoiceGlyph old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final still = MediaQuery.disableAnimationsOf(context);
    if (widget.playing && !still) {
      if (!_turn.isAnimating) _turn.repeat();
    } else {
      _turn.stop();
    }
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? Theme.of(context).colorScheme.primary;
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: RotationTransition(
          turns: _turn,
          child: CustomPaint(
            size: Size.square(widget.size),
            painter: _CurlPainter(
              color: color,
              stroke: context.tokens.stroke.fine,
            ),
          ),
        ),
      ),
    );
  }
}

class _CurlPainter extends CustomPainter {
  const _CurlPainter({required this.color, required this.stroke});

  final Color color;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - stroke;
    const steps = 40;
    const turns = 1.6 * 2 * math.pi;
    final points = [
      for (var j = 0; j <= steps; j++)
        () {
          final t = j / steps;
          final theta = math.pi + t * turns;
          final rr = r * (1 - 0.78 * t);
          return c + Offset(math.cos(theta) * rr, math.sin(theta) * rr);
        }(),
    ];
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final p in points.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
    final end = points.last;
    final leaf = ArabesqueVinePainter._leaf(
      end,
      end - points[points.length - 5],
      r * 0.6,
    );
    canvas.drawPath(leaf, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_CurlPainter old) =>
      old.color != color || old.stroke != stroke;
}
