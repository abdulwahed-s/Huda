import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/data/models/home/home_preferences.dart';
import 'package:huda/presentation/widgets/home/home_lit_hour.dart';

class HomeThemePreview extends StatelessWidget {
  const HomeThemePreview({super.key, required this.theme});

  final HomeThemeId theme;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final scheme = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(tokens.radius.sm),
        child: RepaintBoundary(
          child: CustomPaint(
            key: ValueKey('home-preview-${theme.name}'),
            painter: _PreviewPainter(
              theme: theme,
              page: Theme.of(context).scaffoldBackgroundColor,
              surface: scheme.surfaceContainerLow,
              outline: scheme.outlineVariant,
              line: scheme.onSurfaceVariant.withValues(alpha: 0.35),
              onSurface: scheme.onSurface.withValues(alpha: 0.7),
              chrome: tokens.chrome,
              chromeEnd: tokens.chromeEnd,
              gilt: tokens.gilt,
              onChrome: tokens.onChrome,
              ornament: tokens.ornament,
              warm: Color.lerp(tokens.chromeEnd, tokens.gilt, 0.55)!,
            ),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}

class _PreviewPainter extends CustomPainter {
  const _PreviewPainter({
    required this.theme,
    required this.page,
    required this.surface,
    required this.outline,
    required this.line,
    required this.onSurface,
    required this.chrome,
    required this.chromeEnd,
    required this.gilt,
    required this.onChrome,
    required this.ornament,
    required this.warm,
  });

  final HomeThemeId theme;
  final Color page;
  final Color surface;
  final Color outline;
  final Color line;
  final Color onSurface;
  final Color chrome;
  final Color chromeEnd;
  final Color gilt;
  final Color onChrome;
  final Color ornament;
  final Color warm;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 120;
    final sy = size.height / 160;
    canvas.save();
    canvas.scale(sx, sy);
    canvas.drawRect(const Rect.fromLTWH(0, 0, 120, 160), Paint()..color = page);
    switch (theme) {
      case HomeThemeId.classic:
        _header(canvas);
        _plates(canvas, top: 46, rows: 4);
      case HomeThemeId.prayerToday:
        _litHour(canvas);
      case HomeThemeId.quranJourney:
        _todaysAyah(canvas);
    }
    canvas.restore();
  }

  void _logo(Canvas canvas, Rect rect, Color color) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = rect.height * 0.22;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(rect.height * 0.3)),
      paint,
    );
    canvas.drawLine(
      Offset(rect.left + rect.width * 0.4, rect.bottom),
      Offset(rect.left + rect.width * 0.4, rect.top + rect.height * 0.45),
      paint,
    );
  }

  void _header(Canvas canvas) {
    const band = Rect.fromLTWH(0, 0, 120, 38);
    canvas.drawRect(
      band,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [chrome, chromeEnd],
        ).createShader(band),
    );
    canvas.drawCircle(
      const Offset(20, 26),
      12,
      Paint()..color = gilt.withValues(alpha: 0.12),
    );
    _logo(canvas, const Rect.fromLTWH(8, 20, 24, 13), gilt);
  }

  void _plates(Canvas canvas, {required double top, required int rows}) {
    const columns = 4;
    const gap = 6.0;
    const side = (120 - 16 - gap * (columns - 1)) / columns;
    var n = 0;
    for (var row = 0; row < rows; row++) {
      for (var column = 0; column < columns; column++) {
        final x = 8 + column * (side + gap);
        final y = top + row * (side + 10);
        if (y + side > 158) return;
        _plate(canvas, Rect.fromLTWH(x, y, side, side), n++);
        _bar(
          canvas,
          Rect.fromLTWH(x + side * 0.18, y + side + 3, side * 0.64, 2.2),
          line,
        );
      }
    }
  }

  void _plate(Canvas canvas, Rect rect, int n) {
    final side = rect.width;
    final plate = RRect.fromRectAndRadius(rect, Radius.circular(side * 0.16));
    canvas.drawRRect(
      plate,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [chrome, chromeEnd],
        ).createShader(rect),
    );
    canvas.drawRRect(
      plate,
      Paint()
        ..color = gilt.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.6,
    );
    final mark = Paint()
      ..color = gilt
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
    final c = rect.center;
    switch (n % 4) {
      case 0:
        canvas.drawCircle(c, side * 0.24, mark);
      case 1:
        canvas.drawArc(
          Rect.fromCircle(center: c, radius: side * 0.24),
          -1.2,
          3.6,
          false,
          mark,
        );
      case 2:
        canvas.drawPath(_star(c, side * 0.26), mark);
      default:
        canvas.drawRect(
          Rect.fromCenter(center: c, width: side * 0.42, height: side * 0.32),
          mark,
        );
    }
  }

  /// Prayer today, "the lit hour": the time left in a halo of five petals,
  /// the moment's line, the day's timetable, a soft curve, then the reading
  /// left off and a row of medallions.
  void _litHour(Canvas canvas) {
    final hero = Path()
      ..lineTo(120, 0)
      ..lineTo(120, 100)
      ..quadraticBezierTo(60, 110, 0, 100)
      ..close();
    canvas.drawPath(
      hero,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [chrome, chromeEnd],
        ).createShader(const Rect.fromLTWH(0, 0, 120, 106)),
    );
    canvas.drawPath(
      Path()
        ..moveTo(0, 100)
        ..quadraticBezierTo(60, 110, 120, 100),
      Paint()
        ..color = gilt.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.5,
    );
    _logo(canvas, const Rect.fromLTWH(55, 5, 10, 6), gilt);
    _bar(
      canvas,
      const Rect.fromLTWH(50, 14, 20, 1.6),
      onChrome.withValues(alpha: 0.5),
    );
    // The halo: Fajr and Dhuhr passed, Asr next and brightening.
    const c = Offset(60, 42);
    canvas.drawCircle(
      c,
      26,
      Paint()
        ..shader = RadialGradient(
          colors: [gilt.withValues(alpha: 0.28), gilt.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: c, radius: 26)),
    );
    const levels = [0.34, 0.34, 0.75, 0.05, 0.05];
    for (var i = 0; i < 5; i++) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(i * 2 * math.pi / 5);
      final petal = Rect.fromCenter(
        center: const Offset(0, -14),
        width: 11,
        height: 17,
      );
      canvas.drawOval(
        petal,
        Paint()..color = gilt.withValues(alpha: 0.5 * levels[i]),
      );
      canvas.drawOval(
        petal,
        Paint()
          ..color = gilt.withValues(alpha: 0.06 + 0.3 * levels[i])
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.4,
      );
      canvas.restore();
    }
    _bar(canvas, const Rect.fromLTWH(50, 33, 20, 1.6), gilt);
    _bar(canvas, const Rect.fromLTWH(46, 37.5, 28, 8), onChrome);
    _bar(
      canvas,
      const Rect.fromLTWH(52, 48.5, 16, 2),
      onChrome.withValues(alpha: 0.7),
    );
    // The moment's line and its source.
    _bar(
      canvas,
      const Rect.fromLTWH(18, 66, 84, 2.2),
      onChrome.withValues(alpha: 0.75),
    );
    _bar(canvas, const Rect.fromLTWH(48, 71, 24, 1.6), gilt);
    // The timetable: Fajr, sunrise (small), Dhuhr, Asr (lit), Maghrib, Isha.
    const xs = [12.0, 29.0, 46.0, 64.0, 82.0, 100.0];
    for (var i = 0; i < 6; i++) {
      final x = xs[i];
      final small = i == 1;
      final lit = i == 3;
      if (lit) {
        canvas.drawRect(
          Rect.fromLTWH(x - 8, 78, 16, 16),
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [gilt.withValues(alpha: 0.25), gilt.withValues(alpha: 0)],
            ).createShader(Rect.fromLTWH(x - 8, 78, 16, 16)),
        );
        _bar(canvas, Rect.fromLTWH(x - 8, 93.4, 16, 0.9), gilt);
      }
      paintHomeRosette(
        canvas,
        Offset(x, 81.5),
        small ? 1.6 : 2.2,
        lit ? gilt : gilt.withValues(alpha: i < 3 ? 0.55 : 0.85),
        filled: i <= 3,
        stroke: 0.4,
      );
      _bar(
        canvas,
        Rect.fromLTWH(x - (small ? 3.5 : 5), 85.5, small ? 7 : 10, 1.8),
        lit ? gilt : onChrome.withValues(alpha: small ? 0.5 : 0.75),
      );
      _bar(
        canvas,
        Rect.fromLTWH(x - (small ? 3.5 : 5), 89, small ? 7 : 10, 1.4),
        onChrome.withValues(alpha: 0.5),
      );
    }
    // The reading left off.
    final card = RRect.fromLTRBR(8, 110, 112, 124, const Radius.circular(3));
    canvas.drawRRect(card, Paint()..color = surface);
    canvas.drawRRect(
      card,
      Paint()
        ..color = outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.6,
    );
    canvas.drawCircle(const Offset(16, 117), 4, Paint()..color = chrome);
    canvas.drawCircle(
      const Offset(16, 117),
      4,
      Paint()
        ..color = gilt.withValues(alpha: 0.6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.5,
    );
    _bar(canvas, const Rect.fromLTWH(24, 113.5, 18, 1.6), line);
    _bar(canvas, const Rect.fromLTWH(24, 117.5, 34, 2.8), onSurface);
    _bar(canvas, const Rect.fromLTWH(100, 116.4, 6, 1.4), onSurface);
    // A row of medallions.
    for (var i = 0; i < 5; i++) {
      final m = Offset(16 + i * 22.0, 137);
      canvas.drawCircle(
        m,
        7,
        Paint()
          ..shader = RadialGradient(
            colors: [chromeEnd, chrome],
          ).createShader(Rect.fromCircle(center: m, radius: 7)),
      );
      canvas.drawCircle(
        m,
        7,
        Paint()
          ..color = gilt.withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6,
      );
      canvas.drawCircle(
        m,
        2.4,
        Paint()
          ..color = gilt
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.7,
      );
      _bar(canvas, Rect.fromLTWH(m.dx - 6, m.dy + 10, 12, 1.8), line);
    }
  }

  /// Quran journey: today's ayah on the chrome, the reading and listening
  /// bar, the Khatma band between gilt rules, then the Quran's tools.
  void _todaysAyah(Canvas canvas) {
    final hero = Path()
      ..lineTo(120, 0)
      ..lineTo(120, 116)
      ..quadraticBezierTo(60, 126, 0, 116)
      ..close();
    canvas.drawPath(
      hero,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [chrome, chromeEnd],
        ).createShader(const Rect.fromLTWH(0, 0, 120, 122)),
    );
    canvas.drawPath(
      Path()
        ..moveTo(0, 116)
        ..quadraticBezierTo(60, 126, 120, 116),
      Paint()
        ..color = gilt.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.5,
    );
    _logo(canvas, const Rect.fromLTWH(55, 5, 10, 6), gilt);
    const glow = Offset(60, 30);
    canvas.drawCircle(
      glow,
      30,
      Paint()
        ..shader = RadialGradient(
          colors: [gilt.withValues(alpha: 0.2), gilt.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: glow, radius: 30)),
    );
    _bar(canvas, const Rect.fromLTWH(46, 15, 28, 1.5), gilt);
    _bar(canvas, const Rect.fromLTWH(18, 20.5, 84, 3.4), onChrome);
    _bar(canvas, const Rect.fromLTWH(36, 27.5, 56, 3.4), onChrome);
    canvas.drawCircle(
      const Offset(30, 29.2),
      2.6,
      Paint()
        ..color = gilt
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7,
    );
    final muted = onChrome.withValues(alpha: 0.45);
    _bar(canvas, const Rect.fromLTWH(22, 35.5, 76, 1.6), muted);
    _bar(canvas, const Rect.fromLTWH(34, 39.5, 52, 1.6), muted);

    // The way back in: reading over listening.
    final bar = RRect.fromLTRBR(10, 46, 110, 76, const Radius.circular(4));
    canvas.drawRRect(bar, Paint()..color = onChrome.withValues(alpha: 0.06));
    canvas.drawRRect(
      bar,
      Paint()
        ..color = gilt.withValues(alpha: 0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.5,
    );
    _bar(
      canvas,
      const Rect.fromLTWH(16, 60.8, 88, 0.5),
      gilt.withValues(alpha: 0.3),
    );
    for (final (y, play) in [(53.5, false), (68.5, true)]) {
      canvas.drawCircle(
        Offset(19, y),
        4.2,
        Paint()..color = Color.lerp(chrome, gilt, 0.25)!,
      );
      canvas.drawCircle(
        Offset(19, y),
        4.2,
        Paint()
          ..color = gilt.withValues(alpha: 0.6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.4,
      );
      _bar(canvas, Rect.fromLTWH(27, y - 3.6, 14, 1.3), gilt);
      _bar(canvas, Rect.fromLTWH(27, y - 1.2, 28, 2.6), onChrome);
      _bar(canvas, Rect.fromLTWH(27, y + 2.4, 20, 1.3), muted);
      if (play) {
        canvas.drawCircle(Offset(102, y), 3.8, Paint()..color = gilt);
      } else {
        _bar(canvas, Rect.fromLTWH(98, y - 0.5, 7, 1.1), gilt);
      }
    }
    _bar(canvas, const Rect.fromLTWH(48, 79.5, 26, 1.5), muted);

    // The Khatma band: rules, the juz' medallion, the day and the portion.
    for (final y in [85.0, 111.0]) {
      _bar(
        canvas,
        Rect.fromLTWH(12, y, 44, 0.5),
        gilt.withValues(alpha: 0.45),
      );
      _bar(
        canvas,
        Rect.fromLTWH(64, y, 44, 0.5),
        gilt.withValues(alpha: 0.45),
      );
      canvas.drawCircle(Offset(60, y + 0.25), 1.6, Paint()..color = gilt);
    }
    const medal = Offset(23, 98);
    canvas.drawCircle(
      medal,
      8.5,
      Paint()..color = Color.lerp(chrome, gilt, 0.18)!,
    );
    for (final r in [8.5, 10.0]) {
      canvas.drawCircle(
        medal,
        r,
        Paint()
          ..color = gilt.withValues(alpha: r < 9 ? 0.75 : 0.45)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.5,
      );
    }
    _bar(canvas, const Rect.fromLTWH(19.5, 94.5, 7, 4.2), gilt);
    _bar(canvas, const Rect.fromLTWH(20.5, 100.6, 5, 1), muted);
    _bar(canvas, const Rect.fromLTWH(38, 91, 30, 1.4), gilt);
    _bar(canvas, const Rect.fromLTWH(38, 94.5, 50, 2.8), onChrome);
    _bar(
      canvas,
      const Rect.fromLTWH(38, 100, 68, 0.8),
      onChrome.withValues(alpha: 0.18),
    );
    _bar(canvas, const Rect.fromLTWH(38, 100, 27, 0.8), gilt);
    _bar(canvas, const Rect.fromLTWH(38, 103.5, 16, 1.4), muted);
    _bar(canvas, const Rect.fromLTWH(80, 103.5, 26, 1.4), gilt);

    // The page: the Quran's tools.
    _bar(canvas, const Rect.fromLTWH(8, 130, 14, 1.4), ornament);
    for (var i = 0; i < 4; i++) {
      final c = Offset(20 + i * 27.0, 142);
      canvas.drawCircle(
        c,
        6.5,
        Paint()
          ..shader = RadialGradient(
            colors: [chromeEnd, chrome],
          ).createShader(Rect.fromCircle(center: c, radius: 6.5)),
      );
      canvas.drawCircle(
        c,
        6.5,
        Paint()
          ..color = gilt.withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.5,
      );
      canvas.drawCircle(
        c,
        2.3,
        Paint()
          ..color = gilt
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.7,
      );
      _bar(canvas, Rect.fromLTWH(c.dx - 7, c.dy + 9, 14, 1.6), line);
    }
  }

  Path _star(Offset c, double r) {
    final path = Path();
    for (var i = 0; i < 14; i++) {
      final a = -1.5708 + i * 3.14159 / 7;
      final d = i.isEven ? r : r * 0.48;
      final p = c + Offset(d * _cos(a), d * _sin(a));
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    return path..close();
  }

  static double _cos(double a) => Offset.fromDirection(a).dx;
  static double _sin(double a) => Offset.fromDirection(a).dy;

  void _bar(Canvas canvas, Rect rect, Color color) => canvas.drawRRect(
    RRect.fromRectAndRadius(rect, Radius.circular(rect.height / 2)),
    Paint()..color = color,
  );

  @override
  bool shouldRepaint(_PreviewPainter old) =>
      old.theme != theme ||
      old.page != page ||
      old.chrome != chrome ||
      old.gilt != gilt ||
      old.surface != surface;
}
