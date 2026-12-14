import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/presentation/widgets/design/feature_identity.dart';
import 'package:huda/presentation/widgets/design/ornament/ornaments.dart';

final FeatureIdentity quranIdentity = FeatureIdentity(
  id: 'quran',
  motif:
      'Illumination: a surah headpiece (a ruled panel, a lobed cartouche, '
      'a star roundel in each margin), 12-lobed ayah-end rosettes and a '
      '12-point star medallion',
  count: 114,
  rhythm: IdentityRhythm.sequence,
  material: IdentityMaterial.light,
  headerArt: (style) => QuranStarPainter(style: style, foot: 10),
);

const quranRosetteLobes = 12;

abstract final class QuranGeometry {
  static Path lobedCircle(
    Offset center,
    double radius, {
    int lobes = quranRosetteLobes,
    double depth = 0.12,
    double rotation = -math.pi / 2,
  }) {
    final path = Path();
    const steps = 240;
    for (var i = 0; i <= steps; i++) {
      final a = rotation + i / steps * math.pi * 2;
      final lobe = (math.cos((a - rotation) * lobes / 2)).abs();
      final r = radius * (1 - depth + depth * math.sqrt(lobe));
      final p = center + Offset(math.cos(a) * r, math.sin(a) * r);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    return path..close();
  }

  static Path star(
    Offset center,
    double radius, {
    int points = quranRosetteLobes,
    int step = 5,
    double rotation = -math.pi / 2,
  }) {
    final path = Path();
    for (var i = 0; i <= points; i++) {
      final a = rotation + (i * step % points) / points * math.pi * 2;
      final p = center + Offset(math.cos(a), math.sin(a)) * radius;
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    return path;
  }

  static Path ring(Offset center, double radius) {
    final box = Rect.fromCircle(center: center, radius: radius);
    return Path()
      ..addArc(box, -math.pi / 2, math.pi)
      ..addArc(box, math.pi / 2, math.pi);
  }

  static void paintRoundel(
    Canvas canvas,
    Offset center,
    double radius,
    double t, {
    required Paint line,
    required Paint dot,
  }) {
    if (t <= 0 || radius <= 0) return;
    final ringT = phase(t, 0, 0.5);
    canvas.drawPath(partial(ring(center, radius), ringT), line);
    final starT = phase(t, 0.3, 1);
    if (starT <= 0) return;
    final fine = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = line.strokeWidth * 0.55
      ..strokeJoin = StrokeJoin.round
      ..color = line.color;
    final heart = radius * 0.34;
    canvas.saveLayer(Rect.fromCircle(center: center, radius: radius), Paint());
    canvas.drawPath(partial(star(center, radius * 0.86), starT), fine);
    canvas.drawCircle(center, heart, Paint()..blendMode = BlendMode.clear);
    canvas.restore();
    canvas.drawCircle(center, heart * starT, fine);
    canvas.drawCircle(center, heart * 0.4 * starT, dot);
  }

  static Path partial(Path path, double t) {
    if (t >= 1) return path;
    final out = Path();
    if (t <= 0) return out;
    for (final PathMetric metric in path.computeMetrics()) {
      out.addPath(metric.extractPath(0, metric.length * t), Offset.zero);
    }
    return out;
  }

  static double phase(double t, double from, double to) =>
      Curves.easeOutCubic.transform(((t - from) / (to - from)).clamp(0, 1));
}

class QuranRosettePainter extends CustomPainter {
  const QuranRosettePainter({
    required this.color,
    required this.fill,
    this.lit = 0,
    this.stroke = 1.2,
  });

  final Color color;

  final Color fill;
  final double lit;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - stroke;
    if (r <= 0) return;
    final outer = QuranGeometry.lobedCircle(c, r);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    canvas.drawPath(
      outer,
      Paint()..color = Color.lerp(fill, color, 0.14 + 0.86 * lit)!,
    );
    canvas.drawPath(outer, line);
    canvas.drawCircle(
      c,
      r * 0.7,
      Paint()..color = Color.lerp(fill, color, lit * 0.82)!,
    );
    canvas.drawCircle(c, r * 0.7, line..strokeWidth = stroke * 0.75);
  }

  @override
  bool shouldRepaint(QuranRosettePainter old) =>
      old.color != color ||
      old.fill != fill ||
      old.lit != lit ||
      old.stroke != stroke;
}

class QuranAyahRosette extends StatelessWidget {
  const QuranAyahRosette({
    super.key,
    required this.number,
    this.size = 34,
    this.lit = false,
    this.color,
    this.background,
    this.mushafDigits = false,
    this.followNumerals = false,
  });

  final int number;
  final double size;
  final bool lit;

  final bool mushafDigits;

  /// A surah's number outside the reader (index, lists): it follows the
  /// Numerals setting. Verse markers leave it off and stay as they are.
  final bool followNumerals;

  final Color? color;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final scheme = Theme.of(context).colorScheme;
    final gold = color ?? scheme.tertiary;
    final page = background ?? scheme.surface;
    final digits = mushafDigits
        ? String.fromCharCodes(
            '$number'.codeUnits.map((c) => c - 0x30 + 0x0660),
          )
        : followNumerals
        ? context.hudaFormat.number(number)
        : quranNumber(context, number);
    final duration = tokens.motion.of(context, tokens.motion.medium);
    return TweenAnimationBuilder<double>(
      tween: Tween(end: lit ? 1 : 0),
      duration: duration,
      curve: tokens.motion.standard,
      builder: (context, value, _) => SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: QuranRosettePainter(
            color: gold,
            fill: page,
            lit: value,
            stroke: size < 30 ? 1 : 1.3,
          ),
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(size * 0.2),
              child: FittedBox(
                child: Text(
                  digits,
                  textScaler: TextScaler.noScaling,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: Color.lerp(gold, page, value),
                    height: 1,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String quranNumber(BuildContext context, int number) {
  final language = Localizations.localeOf(context).languageCode;
  final zero = switch (language) {
    'ar' => 0x0660,
    'ur' => 0x06F0,
    _ => null,
  };
  if (zero == null) return '$number';
  return String.fromCharCodes('$number'.codeUnits.map((c) => zero + c - 0x30));
}

/// Quran's mark: the {12/5} medallion distilled into a solid 12-point star
/// with the ayah rosette at its heart, crisp from a 40 px Home plate up to
/// the landing header. Draws in: the star traces point by point, its ground
/// fills, the rosette closes, the heart lights.
class QuranStarPainter extends CustomPainter {
  QuranStarPainter({
    required this.style,
    double draw = 1,
    this.drawOf,
    this.foot = 0,
  }) : _draw = draw,
       super(repaint: drawOf);

  final OrnamentStyle style;
  final double _draw;
  final ValueListenable<double>? drawOf;

  /// Space kept free under the star (the landing header's foot).
  final double foot;

  double get draw => drawOf?.value ?? _draw;

  @override
  void paint(Canvas canvas, Size size) {
    final t = draw.clamp(0.0, 1.0);
    if (t <= 0) return;
    final room = Size(size.width, math.max(0, size.height - foot));
    final m = room.shortestSide;
    if (m < 12) return;
    final c = room.center(Offset.zero);
    final r = m * 0.47 - (foot > 0 ? style.stroke * 3 : 0);
    final star = Path();
    const points = quranRosetteLobes;
    for (var i = 0; i <= points * 2; i++) {
      final a = -math.pi / 2 + i * math.pi / points;
      final p = c + Offset(math.cos(a), math.sin(a)) * (i.isEven ? r : r * 0.74);
      i == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
    }
    final fillT = QuranGeometry.phase(t, 0.3, 0.8);
    if (fillT > 0) canvas.drawPath(star, style.fill(0.16 * fillT));
    style.draw(
      canvas,
      QuranGeometry.partial(star, QuranGeometry.phase(t, 0, 0.6)),
      closed: false,
    );
    final rosT = QuranGeometry.phase(t, 0.5, 0.9);
    if (rosT > 0) {
      style.draw(
        canvas,
        QuranGeometry.partial(
          QuranGeometry.lobedCircle(c, r * 0.5, depth: 0.16),
          rosT,
        ),
        closed: false,
      );
    }
    final heartT = QuranGeometry.phase(t, 0.8, 1);
    if (heartT > 0) canvas.drawCircle(c, r * 0.2 * heartT, style.fill());
  }

  @override
  bool shouldRepaint(QuranStarPainter old) =>
      old.style != style ||
      old._draw != _draw ||
      old.drawOf != drawOf ||
      old.foot != foot;
}

class QuranIlluminate extends StatefulWidget {
  const QuranIlluminate({
    super.key,
    required this.builder,
    this.duration = const Duration(milliseconds: 1000),
    this.delay = Duration.zero,
  });

  final Widget Function(BuildContext context, ValueListenable<double> draw)
  builder;
  final Duration duration;

  final Duration delay;

  @override
  State<QuranIlluminate> createState() => _QuranIlluminateState();
}

class _QuranIlluminateState extends State<QuranIlluminate>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.delay + widget.duration,
  );

  late final Animation<double> _draw = CurvedAnimation(
    parent: _controller,
    curve: Interval(
      widget.delay.inMicroseconds /
          (widget.delay + widget.duration).inMicroseconds,
      1,
    ),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _draw);
}

class QuranSurahMark extends StatelessWidget {
  const QuranSurahMark({super.key, required this.number, this.size = 44});

  final int number;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: QuranAyahRosette(number: number, size: size, followNumerals: true),
  );
}
