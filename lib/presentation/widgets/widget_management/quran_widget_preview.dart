import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:huda/core/services/quran_widget_catalog.dart';
import 'package:huda/core/services/quran_widget_service.dart';
import 'package:huda/core/services/quran_widget_style.dart';
import 'package:huda/core/theme/app_colors.dart';
import 'package:huda/core/theme/capitals.dart';
import 'package:huda/core/theme/huda_tokens.dart';

/// The Quran verse widget as the home screen shows it (medium), redrawn in
/// Flutter for Settings › Widgets. It mirrors `HudaWidget.swift` and
/// `QuranWidgetRenderer.kt`: the surah's pattern as gilt strapwork, the ayah
/// in the 12-lobed medallion ending in its rosette, the surah's name in the
/// cartouche on the crown. Keep the three in step.
class QuranWidgetPreview extends StatelessWidget {
  const QuranWidgetPreview({
    super.key,
    required this.settings,
    required this.palette,
    this.details,
    required this.language,
  });

  final QuranWidgetSettings settings;

  /// The palette the widget paints with (its own choice, or the app's).
  final AppColorTheme palette;

  /// The app's "Details" choice.
  final HudaDetails? details;

  /// The translation language, or null when the ayah stands alone.
  final String? language;

  /// The verse the preview shows (Ash-Sharh 94:5, eligible at every size).
  static const _verseId = '94:5';
  static const _size = Size(364, 170);

  static final _catalog = QuranWidgetCatalog.load();

  /// The verse catalog the preview reads (loaded once).
  static Future<QuranWidgetCatalog> get catalog => _catalog;
  static final _colors =
      <(AppColorTheme, Brightness, HudaDetails?), QuranWidgetColors>{};

  static QuranWidgetColors colorsFor(
    AppColorTheme palette,
    Brightness b, [
    HudaDetails? details,
  ]) => _colors.putIfAbsent((
    palette,
    b,
    details,
  ), () => QuranWidgetColors.of(palette, b, details));

  /// The pattern the medium widget gives this ayah in its rotation.
  static QuranWidgetPattern _patternFor(
    QuranWidgetCatalog? catalog,
    QuranWidgetVerse? verse,
  ) {
    final eligible = [
      for (final v in catalog?.verses ?? const <QuranWidgetVerse>[])
        if (v.widgetSizes.contains(QuranWidgetSize.medium)) v,
    ];
    final position = verse == null ? 0 : eligible.indexOf(verse);
    return QuranWidgetGeometry.patternAt(
      math.max(position, 0),
      math.max(eligible.length, 1),
    );
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final colors = colorsFor(palette, brightness, details);
    final appLanguage = Localizations.localeOf(context).languageCode;
    return MediaQuery.withNoTextScaling(
      child: FutureBuilder<QuranWidgetCatalog>(
        future: _catalog,
        builder: (context, snapshot) {
          final catalog = snapshot.data;
          final verse = catalog?.verses.firstWhere(
            (v) => v.id == _verseId,
            orElse: () => catalog.verses.first,
          );
          final name = verse == null
              ? null
              : catalog!.surahs[verse.surah]?.displayNameFor(
                  appLanguage == 'ar' ? 'ar' : appLanguage,
                );
          return Center(
            child: FittedBox(
              child: SizedBox.fromSize(
                size: _size,
                child: _QuranWidgetFace(
                  colors: colors,
                  pattern: _patternFor(catalog, verse),
                  ayah: verse?.ayah ?? 5,
                  arabic: verse?.arabic ?? 'فَإِنَّ مَعَ ٱلۡعُسۡرِ يُسۡرًا',
                  translation: verse?.translationFor(language),
                  translationRtl: language == 'ur',
                  name: name,
                  arabicName: appLanguage == 'ar',
                  settings: settings,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _QuranWidgetFace extends StatelessWidget {
  const _QuranWidgetFace({
    required this.colors,
    required this.pattern,
    required this.ayah,
    required this.arabic,
    required this.translation,
    required this.translationRtl,
    required this.name,
    required this.arabicName,
    required this.settings,
  });

  final QuranWidgetColors colors;
  final QuranWidgetPattern pattern;
  final int ayah;
  final String arabic;
  final String? translation;
  final bool translationRtl;
  final String? name;
  final bool arabicName;
  final QuranWidgetSettings settings;

  @override
  Widget build(BuildContext context) {
    const size = QuranWidgetPreview._size;
    final frame = QuranWidgetGeometry.frame(size, QuranWidgetFamily.medium);
    final type = context.type;
    final system = Typography.material2021(
      platform: Theme.of(context).platform,
    ).black;
    final ayahSize = 24 * settings.ayahTextSize / 100;
    final translationSize = 12 * settings.translationTextSize / 100;
    final nameStyle = arabicName
        ? type.arabicTitle.copyWith(
            fontSize: 12.5,
            height: 1,
            color: colors.name,
          )
        : system.labelSmall!.copyWith(
            fontSize: 9.5,
            height: 1,
            letterSpacing: 9.5 * 0.17,
            fontWeight: FontWeight.w700,
            color: colors.name,
          );
    final translation = this.translation;
    return Semantics(
      label: [arabic, ?translation, ?name].join('. '),
      child: ExcludeSemantics(
        child: CustomPaint(
          painter: _FacePainter(
            colors: colors,
            frame: frame,
            pattern: pattern,
            name: name == null
                ? null
                : TextSpan(
                    text: arabicName ? name : context.capitals(name!),
                    style: nameStyle,
                  ),
            nameRtl: arabicName,
          ),
          child: Stack(
            children: [
              Positioned.fromRect(
                rect: frame.text,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(
                    width: frame.text.width,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(text: '$arabic '),
                              WidgetSpan(
                                alignment: PlaceholderAlignment.middle,
                                child: QuranAyahRosette(
                                  number: ayah,
                                  size: ayahSize * 1.12,
                                  color: colors.rosette,
                                ),
                              ),
                            ],
                          ),
                          textAlign: TextAlign.center,
                          textDirection: TextDirection.rtl,
                          style: type.dhikr.copyWith(
                            fontSize: ayahSize,
                            height: 1.72,
                            color: colors.ayah,
                            fontWeight: settings.ayahBold
                                ? FontWeight.w700
                                : FontWeight.w400,
                          ),
                        ),
                        if (translation != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            translation,
                            textAlign: TextAlign.center,
                            textDirection: translationRtl
                                ? TextDirection.rtl
                                : TextDirection.ltr,
                            style: system.bodySmall!.copyWith(
                              fontSize: translationSize,
                              height: 1.36,
                              color: colors.translation,
                              fontWeight: settings.translationBold
                                  ? FontWeight.w700
                                  : FontWeight.w400,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FacePainter extends CustomPainter {
  _FacePainter({
    required this.colors,
    required this.frame,
    required this.pattern,
    required this.name,
    required this.nameRtl,
  });

  final QuranWidgetColors colors;
  final QuranWidgetFrame frame;
  final QuranWidgetPattern pattern;
  final TextSpan? name;
  final bool nameRtl;

  static Path _closed(List<Offset> points) => Path()..addPolygon(points, true);

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    final shape = RRect.fromRectAndRadius(bounds, const Radius.circular(22));
    canvas.save();
    canvas.clipRRect(shape);
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [colors.field, colors.fieldEnd],
        ).createShader(bounds),
    );

    final medallion = _closed(QuranWidgetGeometry.medallion(frame));
    final outer = _closed(
      QuranWidgetGeometry.medallion(frame, QuranWidgetGeometry.outerScale),
    );

    // The strapwork: a gilt edge, then the band over it.
    final segments = pattern.segments(
      frame.unit,
      size,
      size.center(Offset.zero),
    );
    final straps = Path();
    for (var i = 0; i < segments.length; i += 4) {
      straps
        ..moveTo(segments[i], segments[i + 1])
        ..lineTo(segments[i + 2], segments[i + 3]);
    }
    canvas.save();
    canvas.clipPath(
      Path.combine(PathOperation.difference, Path()..addRect(bounds), outer),
    );
    final strap = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
      straps,
      strap
        ..color = colors.strapEdge
        ..strokeWidth = frame.strap + 1.6,
    );
    canvas.drawPath(
      straps,
      strap
        ..color = colors.strapFill
        ..strokeWidth = frame.strap,
    );
    canvas.restore();

    canvas.drawPath(
      outer,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = colors.strapEdge,
    );
    // An elliptical glow on the medallion's box: centre (.5, .55), r .6.
    canvas.drawPath(
      medallion,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset.zero,
          1.2 * frame.radiusX,
          [colors.medallion, colors.medallionEnd],
          null,
          TileMode.clamp,
          (Matrix4.translationValues(
            frame.center.dx,
            frame.center.dy + 0.1 * frame.radiusY,
            0,
          )..scaleByDouble(1, frame.radiusY / frame.radiusX, 1, 1)).storage,
        ),
    );
    canvas.drawPath(
      medallion,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..color = colors.rim,
    );

    // The name, once, in the cartouche on the crown.
    final name = this.name;
    if (name != null) {
      final text = TextPainter(
        text: name,
        textDirection: nameRtl ? TextDirection.rtl : TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: frame.radiusX * 1.4);
      final pill = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: frame.crown,
          width: text.width + 24,
          height: text.height + 10,
        ),
        const Radius.circular(999),
      );
      canvas.drawRRect(pill.inflate(3.4), Paint()..color = colors.cartouche);
      canvas.drawRRect(
        pill.inflate(3.4),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = colors.strapEdge,
      );
      canvas.drawRRect(
        pill,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = colors.strapEdge,
      );
      text.paint(
        canvas,
        frame.crown - Offset(text.width / 2, text.height / 2 - 0.5),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FacePainter old) =>
      old.colors != colors ||
      old.pattern != pattern ||
      old.name?.text != name?.text ||
      old.name?.style != name?.style;
}

/// Quran's 12-lobed ayah rosette carrying the ayah number, always in
/// Arabic-Indic digits (it is part of the Quran text).
class QuranAyahRosette extends StatelessWidget {
  const QuranAyahRosette({
    super.key,
    required this.number,
    required this.size,
    required this.color,
  });

  final int number;
  final double size;
  final Color color;

  static String arabicDigits(int value) => value
      .toString()
      .split('')
      .map((d) => String.fromCharCode(0x0660 + int.parse(d)))
      .join();

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _RosettePainter(color),
        child: Center(
          child: Padding(
            padding: EdgeInsets.only(top: size * 0.12),
            child: Text(
              arabicDigits(number),
              textDirection: TextDirection.rtl,
              style: context.type.arabicTitle.copyWith(
                fontSize: math.max(7, size * 0.44),
                height: 1,
                color: color,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RosettePainter extends CustomPainter {
  const _RosettePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 0.6, inner = r * 0.80, lobe = (r - inner) * 1.25;
    final path = Path();
    for (var k = 0; k < 12; k++) {
      final a0 = (k - 0.5) * 2 * math.pi / 12,
          a1 = (k + 0.5) * 2 * math.pi / 12;
      final p0 = c + Offset(math.cos(a0), math.sin(a0)) * inner;
      final p1 = c + Offset(math.cos(a1), math.sin(a1)) * inner;
      if (k == 0) {
        path.moveTo(p0.dx, p0.dy);
      } else {
        path.lineTo(p0.dx, p0.dy);
      }
      path.arcToPoint(p1, radius: Radius.circular(lobe));
    }
    path.close();
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = color,
    );
    canvas.drawCircle(
      c,
      inner * 0.8,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.6
        ..color = color.withValues(alpha: 0.5),
    );
  }

  @override
  bool shouldRepaint(_RosettePainter old) => old.color != color;
}
