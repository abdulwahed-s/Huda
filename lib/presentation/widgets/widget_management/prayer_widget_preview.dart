import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:huda/core/services/prayer_widget_service.dart';
import 'package:huda/core/services/prayer_widget_style.dart';
import 'package:huda/core/theme/app_colors.dart';
import 'package:huda/core/theme/app_fonts.dart';
import 'package:huda/core/theme/capitals.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/core/theme/huda_numerals.dart';
import 'package:huda/l10n/app_localizations.dart';

/// The prayer widget as the home screen shows it (medium), redrawn in
/// Flutter for Settings › Widgets. It mirrors `PrayerWidgetCelestialViews
/// .swift` and `PrayerGarlandRenderer.kt` ("the garland"): keep the three in
/// step.
class PrayerWidgetPreview extends StatelessWidget {
  const PrayerWidgetPreview({
    super.key,
    required this.settings,
    required this.palette,
    this.details,
    required this.languageCode,
  });

  final PrayerWidgetSettings settings;

  /// The palette the widget paints with (its own choice, or the app's).
  final AppColorTheme palette;

  /// The app's "Details" choice.
  final HudaDetails? details;

  /// The widget's language (its own choice, or the app's).
  final String languageCode;

  static const size = Size(364, 170);
  static final _colors =
      <(AppColorTheme, Brightness, HudaDetails?), PrayerWidgetColors>{};

  static PrayerWidgetColors colorsFor(
    AppColorTheme palette,
    Brightness b, [
    HudaDetails? details,
  ]) => _colors.putIfAbsent((
    palette,
    b,
    details,
  ), () => PrayerWidgetColors.of(palette, b, details));

  @override
  Widget build(BuildContext context) {
    final colors = colorsFor(palette, Theme.of(context).brightness, details);
    final l10n = lookupAppLocalizations(Locale(languageCode));
    final numerals =
        HudaNumeralsScope.maybeOf(context) ?? HudaNumerals.automatic;
    final format = HudaFormat(
      l10n: l10n,
      locale: languageCode,
      digitSystem: numerals.resolve(languageCode),
      use24Hour: HudaNumeralsScope.use24HourOf(context),
    );
    final rtl = const {'ar', 'ur'}.contains(languageCode);
    return MediaQuery.withNoTextScaling(
      child: Directionality(
        textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
        child: Center(
          child: FittedBox(
            child: SizedBox.fromSize(
              size: size,
              child: _PrayerWidgetFace(
                colors: colors,
                design: settings.design,
                plate: settings.backgroundEnabled,
                scale: settings.contentSize / 100,
                l10n: l10n,
                format: format,
                rtl: rtl,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The sample afternoon the preview shows: Dhuhr has passed, Asr comes in
/// 1:11:20, so the garland is two-thirds in bloom.
class _Sample {
  static const times = [(4, 52), (12, 14), (15, 42), (18, 21), (19, 47)];
  static const next = 2;
  static const remaining = (1, 11);
  static double get progress {
    final (h0, m0) = times[next - 1];
    final (h1, m1) = times[next];
    final span = (h1 * 60 + m1) - (h0 * 60 + m0);
    final left = remaining.$1 * 60 + remaining.$2;
    return (1 - left / span).clamp(0.0, 1.0);
  }
}

enum _RoseState { passed, next, future }

class _PrayerWidgetFace extends StatelessWidget {
  const _PrayerWidgetFace({
    required this.colors,
    required this.design,
    required this.plate,
    required this.scale,
    required this.l10n,
    required this.format,
    required this.rtl,
  });

  final PrayerWidgetColors colors;
  final PrayerWidgetDesign design;
  final bool plate;
  final double scale;
  final AppLocalizations l10n;
  final HudaFormat format;
  final bool rtl;

  List<String> get _names => [
    l10n.fajr,
    l10n.dhuhr,
    l10n.asr,
    l10n.maghrib,
    l10n.isha,
  ];

  TextStyle _style(
    double size,
    Color color, {
    bool bold = false,
    double height = 1.15,
    List<Shadow>? shadows,
  }) => format.digitSystem.style(
    TextStyle(
      fontFamily: AppFonts.amiri,
      fontSize: size * scale,
      height: height,
      color: color,
      fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
      fontFeatures: const [
        FontFeature.liningFigures(),
        FontFeature.tabularFigures(),
      ],
      shadows: shadows,
    ),
  );

  /// As the widgets' live timer shows it, seconds included.
  String get _countdown {
    final (h, m) = _Sample.remaining;
    return format.digits('$h:${m.toString().padLeft(2, '0')}:20');
  }

  _RoseState _state(int i) => i < _Sample.next
      ? _RoseState.passed
      : i == _Sample.next
      ? _RoseState.next
      : _RoseState.future;

  Color _rowColor(_RoseState s) => switch (s) {
    _RoseState.next => colors.accent,
    _RoseState.passed => colors.faint,
    _RoseState.future => colors.body,
  };

  @override
  Widget build(BuildContext context) {
    final w = PrayerWidgetPreview.size.width;
    double x(double v) => rtl ? w - v : v;
    final Widget body = design == PrayerWidgetDesign.hero ? _next(x) : _day(x);
    // The plate's light comes from the wreath's head, or the next prayer's
    // rose on the vine.
    final Offset light;
    if (design == PrayerWidgetDesign.hero) {
      final a = PrayerGarland.angle(_Sample.progress, rtl: rtl);
      light = Offset(x(86) + 60 * math.cos(a), 85 + 60 * math.sin(a));
    } else {
      light = Offset(
        x(_dayPad + (_Sample.next + 0.5) * (w - _dayPad * 2) / 5),
        _dayCy,
      );
    }
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: plate
          ? BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: colors.rim),
            )
          : const BoxDecoration(),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: plate
            ? CustomPaint(
                painter: _PlatePainter(colors, light, _Sample.progress),
                child: body,
              )
            : body,
      ),
    );
  }

  static const _dayPad = 22.0, _dayCy = 78.0;

  Widget _next(double Function(double) x) {
    final n = _Sample.progress;
    final glow = [
      Shadow(color: colors.glow.withValues(alpha: 0.5), blurRadius: 14),
    ];
    final sub = l10n.prayerWidgetAtTime(
      format.hm(_Sample.times[_Sample.next].$1, _Sample.times[_Sample.next].$2),
    );
    return Stack(
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: _GarlandPainter(
              colors: colors,
              center: Offset(x(86), 85),
              radius: 60,
              roses: PrayerGarland.rosesSmall,
              progress: n,
              rtl: rtl,
            ),
          ),
        ),
        // The name and countdown inside the wreath.
        PositionedDirectional(
          start: 26,
          width: 120,
          top: 0,
          bottom: 0,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _fit(
                Text(
                  _names[_Sample.next],
                  maxLines: 1,
                  style: _style(13, colors.accent, bold: true),
                ),
              ),
              _fit(
                Text(
                  _countdown,
                  maxLines: 1,
                  textDirection: TextDirection.ltr,
                  style: _style(32, colors.ink, height: 1, shadows: glow),
                ),
              ),
            ],
          ),
        ),
        // The next three prayers, a contents page.
        PositionedDirectional(
          start: 180,
          end: 22,
          top: 0,
          bottom: 0,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = _Sample.next; i < _Sample.next + 3; i++)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: _row(_names[i], _Sample.times[i], _state(i), 13),
                ),
              const SizedBox(height: 10),
              Text(
                sub,
                maxLines: 1,
                overflow: TextOverflow.clip,
                style: _style(11.5, colors.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _day(double Function(double) x) {
    const pad = _dayPad, cy = _dayCy, r = 17.0;
    final w = PrayerWidgetPreview.size.width;
    final slots = [
      for (var i = 0; i < 5; i++)
        (
          center: Offset(x(pad + (i + 0.5) * (w - pad * 2) / 5), cy),
          state: _state(i),
        ),
    ];
    final today = DateTime.now();
    String bare(int i) {
      final (h, m) = _Sample.times[i];
      return format.clock.clock(h, m);
    }

    return Stack(
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: _VinePainter(
              colors: colors,
              slots: [for (final s in slots) (s.center, s.state)],
              radius: r,
            ),
          ),
        ),
        PositionedDirectional(
          start: 22,
          end: 22,
          top: 14,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: _eyebrow(_weekday(today)),
                        style: _eyebrowStyle(),
                      ),
                      const TextSpan(text: ' '),
                      TextSpan(
                        text: _date(today),
                        style: _style(13, colors.ink),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                l10n.prayerWidgetPrayerInTime(_names[_Sample.next], _countdown),
                maxLines: 1,
                style: _style(12.5, colors.muted),
              ),
            ],
          ),
        ),
        for (var i = 0; i < 5; i++)
          Positioned(
            left: slots[i].center.dx - 36,
            width: 72,
            top: cy + r + 5,
            child: Column(
              children: [
                _fit(
                  Text(
                    _names[i],
                    maxLines: 1,
                    style: _style(
                      13,
                      _rowColor(slots[i].state),
                      bold: slots[i].state == _RoseState.next,
                    ),
                  ),
                ),
                _fit(
                  Text(
                    bare(i),
                    maxLines: 1,
                    textDirection: TextDirection.ltr,
                    style: _style(
                      12.5,
                      _rowColor(slots[i].state),
                      bold: slots[i].state == _RoseState.next,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  String _weekday(DateTime d) {
    try {
      return format.weekday(d);
    } catch (_) {
      return '';
    }
  }

  String _date(DateTime d) {
    try {
      return format.date(d, 'MMMMd');
    } catch (_) {
      return format.number(d.day);
    }
  }

  bool get _latin => !const {'ar', 'ur', 'bn'}.contains(l10n.localeName);

  String _eyebrow(String text) => _latin ? capitals(text, l10n.localeName) : text;

  TextStyle _eyebrowStyle() => _style(
    _latin ? 10 : 12,
    colors.gilt,
    bold: true,
  ).copyWith(letterSpacing: _latin ? 1.7 : 0);

  Widget _fit(Widget child) => FittedBox(fit: BoxFit.scaleDown, child: child);

  /// A time with its day period a little smaller and quieter: `3:42 PM`.
  InlineSpan _time(int hour, int minute, TextStyle style) {
    final clock = format.clock;
    final text = clock.clock(hour, minute);
    final period = clock.period(hour);
    if (period == null) return TextSpan(text: text, style: style);
    final small = style.copyWith(
      fontSize: style.fontSize! * 0.78,
      color: style.color!.withValues(alpha: style.color!.a * 0.8),
    );
    return TextSpan(
      style: style,
      children: clock.periodFirst
          ? [TextSpan(text: '$period ', style: small), TextSpan(text: text)]
          : [
              TextSpan(text: text),
              TextSpan(text: '\u00A0$period', style: small),
            ],
    );
  }

  /// Name · dotted leaders · time.
  Widget _row(String name, (int, int) time, _RoseState state, double size) {
    final color = _rowColor(state);
    final style = _style(size, color, bold: state == _RoseState.next);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(name, maxLines: 1, style: style),
        const SizedBox(width: 6),
        // A blank line of the same text gives the leader the row's baseline;
        // the dots sit just above it, as the widgets draw them.
        Expanded(
          child: CustomPaint(
            painter: _LeaderPainter(color.withValues(alpha: 0.35), style),
            child: Text(' ', maxLines: 1, style: style),
          ),
        ),
        const SizedBox(width: 6),
        Text.rich(_time(time.$1, time.$2, style), maxLines: 1),
      ],
    );
  }
}

/// The garland's drawing, shared by the preview and the design icons. The
/// numbers match the native widgets (see [PrayerGarland]).
abstract final class PrayerGarlandPaint {
  /// A soft pool of light: [alpha] at the heart, fading out by [radius].
  static void glow(
    Canvas canvas,
    Offset center,
    double radius,
    Color color,
    double alpha,
  ) {
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: alpha),
            color.withValues(alpha: alpha * 0.38),
            color.withValues(alpha: 0),
          ],
          stops: const [0, 0.45, 1],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
  }

  /// A rose of light: five soft petals, brighter at the heart; [bloom] opens
  /// it from a bud (0) to a full flower (1).
  static void rose(
    Canvas canvas,
    Offset center,
    double r,
    PrayerWidgetColors colors, {
    double alpha = 0.85,
    double bloom = 1,
    double rotation = 0,
    double glowAlpha = 0,
  }) {
    if (glowAlpha > 0) glow(canvas, center, r * 2.6, colors.glow, glowAlpha);
    final p = PrayerGarland.petals(r, bloom);
    final shader = RadialGradient(
      center: const Alignment(-0.4, 0),
      radius: 0.7,
      colors: [
        colors.petalIn.withValues(alpha: colors.petalIn.a * alpha),
        colors.petalOut.withValues(alpha: colors.petalOut.a * alpha * 0.3),
      ],
    ).createShader(const Rect.fromLTRB(-1, -1, 1, 1));
    final paint = Paint()..shader = shader;
    for (var i = 0; i < 5; i++) {
      final angle = (rotation - 90 + i * 72) * math.pi / 180;
      canvas
        ..save()
        ..translate(
          center.dx + p.offset * math.cos(angle),
          center.dy + p.offset * math.sin(angle),
        )
        ..rotate(angle)
        ..scale(p.rx, p.ry)
        ..drawCircle(Offset.zero, 1, paint)
        ..restore();
    }
    canvas.drawCircle(
      center,
      r * 0.16,
      Paint()
        ..color = colors.petalIn.withValues(
          alpha: colors.petalIn.a * math.min(1, alpha + 0.1),
        ),
    );
  }

  /// A leaf [length] long, turned [degrees] from upright.
  static void leaf(
    Canvas canvas,
    Offset at,
    double length,
    double degrees,
    Color color,
    double alpha,
  ) {
    final h = length / 2, b = length * 0.3;
    final path = Path()
      ..moveTo(0, -h)
      ..quadraticBezierTo(b, 0, 0, h)
      ..quadraticBezierTo(-b, 0, 0, -h)
      ..close();
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(degrees * math.pi / 180)
      ..drawPath(
        path,
        Paint()..color = color.withValues(alpha: color.a * alpha),
      )
      ..restore();
  }

  /// The wreath: [roses] roses and pairs of leaves round a hairline, open
  /// up to [progress], the newest glowing at the head.
  static void garland(
    Canvas canvas,
    Offset c,
    double radius,
    int roses,
    double progress,
    PrayerWidgetColors colors, {
    required bool rtl,
    double roseScale = 1,
  }) {
    glow(canvas, c, radius * 1.15, colors.glow, 0.14 + 0.3 * progress);
    canvas.drawCircle(
      c,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = colors.leaf.withValues(alpha: colors.leaf.a * 0.22),
    );
    final dir = rtl ? -1 : 1;
    for (var i = 0; i < roses; i++) {
      final fraction = i / roses;
      final on = fraction <= progress;
      final deg = -90 + dir * (fraction + 0.5 / roses) * 360;
      final rad = deg * math.pi / 180;
      for (final side in const [-1, 1]) {
        final rr = radius + side * radius * 0.05;
        leaf(
          canvas,
          c + Offset(rr * math.cos(rad), rr * math.sin(rad)),
          radius * 0.13,
          deg + side * 35,
          colors.leaf,
          on ? 0.5 : 0.2,
        );
      }
    }
    for (var i = 0; i < roses; i++) {
      final fraction = i / roses;
      final on = fraction <= progress;
      final a = PrayerGarland.angle(fraction, rtl: rtl);
      rose(
        canvas,
        c + Offset(radius * math.cos(a), radius * math.sin(a)),
        radius *
            (i.isEven ? PrayerGarland.bigRose : PrayerGarland.smallRose) *
            roseScale,
        colors,
        alpha: on ? 0.9 : 0.28,
        bloom: on ? 1 : 0.4,
        rotation: i * 23.0,
      );
    }
    final head = PrayerGarland.angle(progress, rtl: rtl);
    rose(
      canvas,
      c + Offset(radius * math.cos(head), radius * math.sin(head)),
      radius * PrayerGarland.headRose * roseScale,
      colors,
      alpha: 1,
      bloom: 1,
      rotation: 11,
      glowAlpha: 0.7,
    );
  }
}

class _GarlandPainter extends CustomPainter {
  const _GarlandPainter({
    required this.colors,
    required this.center,
    required this.radius,
    required this.roses,
    required this.progress,
    required this.rtl,
  });

  final PrayerWidgetColors colors;
  final Offset center;
  final double radius;
  final int roses;
  final double progress;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) => PrayerGarlandPaint.garland(
    canvas,
    center,
    radius,
    roses,
    progress,
    colors,
    rtl: rtl,
  );

  @override
  bool shouldRepaint(covariant _GarlandPainter old) =>
      old.colors != colors ||
      old.center != center ||
      old.progress != progress ||
      old.rtl != rtl;
}

/// "The day": a soft vine through the five prayers, a rose at each.
class _VinePainter extends CustomPainter {
  const _VinePainter({
    required this.colors,
    required this.slots,
    required this.radius,
  });

  final PrayerWidgetColors colors;
  final List<(Offset, _RoseState)> slots;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final r = radius;
    final first = slots.first.$1, last = slots.last.$1;
    final forward = last.dx > first.dx ? 1.0 : -1.0;
    final path = Path()
      ..moveTo(first.dx - forward * r * 2, first.dy)
      ..lineTo(first.dx, first.dy);
    for (var i = 1; i < slots.length; i++) {
      final p0 = slots[i - 1].$1, p1 = slots[i].$1;
      final mid = Offset((p0.dx + p1.dx) / 2, (p0.dy + p1.dy) / 2);
      final sign = i.isOdd ? 1.0 : -1.0;
      final q = mid + Offset(0, sign * r * 0.9);
      path.quadraticBezierTo(q.dx, q.dy, p1.dx, p1.dy);
      final at = Offset(mid.dx, (mid.dy + q.dy) / 2);
      final degrees = sign > 0 ? 140.0 : 40.0;
      final lit = slots[i - 1].$2 == _RoseState.passed ? 0.45 : 0.25;
      PrayerGarlandPaint.leaf(
        canvas,
        at + Offset(0, sign * 2),
        r * 1.1,
        degrees,
        colors.leaf,
        lit,
      );
      PrayerGarlandPaint.leaf(
        canvas,
        at - Offset(0, sign * 2),
        r * 0.8,
        degrees + 70,
        colors.leaf,
        lit * 0.8,
      );
    }
    path.lineTo(last.dx + forward * r * 2, last.dy);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = colors.leaf.withValues(alpha: colors.leaf.a * 0.35),
    );
    for (final (c, state) in slots) {
      final rotation = (c.dx * 7 + c.dy * 3) % 72;
      switch (state) {
        case _RoseState.next:
          PrayerGarlandPaint.rose(
            canvas,
            c,
            r * 1.15,
            colors,
            alpha: 1,
            glowAlpha: 0.6,
            rotation: rotation,
          );
        case _RoseState.passed:
          PrayerGarlandPaint.rose(
            canvas,
            c,
            r * 0.95,
            colors,
            alpha: 0.5,
            rotation: rotation,
          );
        case _RoseState.future:
          PrayerGarlandPaint.rose(
            canvas,
            c,
            r * 0.95,
            colors,
            alpha: 0.32,
            bloom: 0.42,
            rotation: rotation,
          );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _VinePainter old) =>
      old.colors != colors || old.radius != radius;
}

class _PlatePainter extends CustomPainter {
  const _PlatePainter(this.colors, this.light, this.near);

  final PrayerWidgetColors colors;
  final Offset light;
  final double near;

  @override
  void paint(Canvas canvas, Size size) =>
      PrayerPlate.paint(canvas, size, colors, light: light, near: near);

  @override
  bool shouldRepaint(covariant _PlatePainter old) =>
      old.colors != colors || old.light != light || old.near != near;
}

class _LeaderPainter extends CustomPainter {
  const _LeaderPainter(this.color, this.style);

  final Color color;
  final TextStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    final line = TextPainter(
      text: TextSpan(text: ' ', style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    final baseline = line.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    line.dispose();
    final y = baseline - (style.fontSize ?? 12) * 0.08 - 1;
    final paint = Paint()..color = color;
    for (var x = 0.0; x < size.width; x += 3) {
      canvas.drawRect(Rect.fromLTWH(x, y, 1, 1), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _LeaderPainter old) =>
      old.color != color || old.style != style;
}

/// The design picker's icons: a small wreath ("Next prayer") or five roses on
/// a vine ("The day").
class PrayerDesignIcon extends StatelessWidget {
  const PrayerDesignIcon({
    super.key,
    required this.design,
    required this.colors,
  });

  final PrayerWidgetDesign design;
  final PrayerWidgetColors colors;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 56,
    height: 44,
    child: CustomPaint(
      painter: _DesignIconPainter(
        design: design,
        colors: colors,
        rtl: Directionality.of(context) == TextDirection.rtl,
      ),
    ),
  );
}

class _DesignIconPainter extends CustomPainter {
  const _DesignIconPainter({
    required this.design,
    required this.colors,
    required this.rtl,
  });

  final PrayerWidgetDesign design;
  final PrayerWidgetColors colors;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas
      ..save()
      ..clipRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(size.height * 0.24)),
      );
    PrayerPlate.paint(canvas, size, colors, light: rect.center, near: 0.6);
    canvas.restore();
    if (design == PrayerWidgetDesign.hero) {
      PrayerGarlandPaint.garland(
        canvas,
        rect.center,
        size.height * 0.32,
        10,
        0.66,
        colors,
        rtl: rtl,
        roseScale: 1.3,
      );
      return;
    }
    final cy = size.height * 0.5;
    final step = size.width / 5;
    for (var i = 0; i < 5; i++) {
      final x = step * (i + 0.5);
      final c = Offset(rtl ? size.width - x : x, cy);
      final state = i < 2 ? 0.5 : (i == 2 ? 1.0 : 0.32);
      PrayerGarlandPaint.rose(
        canvas,
        c,
        i == 2 ? 6 : 4.5,
        colors,
        alpha: state,
        bloom: i > 2 ? 0.42 : 1,
        rotation: i * 17.0,
        glowAlpha: i == 2 ? 0.5 : 0,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DesignIconPainter old) =>
      old.design != design || old.colors != colors || old.rtl != rtl;
}
