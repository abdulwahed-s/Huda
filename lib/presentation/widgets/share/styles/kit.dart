import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/presentation/widgets/share/share_image_frame.dart';

TextStyle font(
  String family, {
  required double size,
  required Color color,
  double? height,
  double? weight,
  double letterSpacing = 0,
  FontStyle? style,
  bool inherit = true,
}) => TextStyle(
  inherit: inherit,
  fontFamily: family,
  fontFamilyFallback: const ['Amiri', 'HudaBengaliDigits'],
  fontSize: size,
  height: height,
  color: color,
  letterSpacing: letterSpacing,
  fontStyle: style,
  fontWeight: weight == null
      ? null
      : FontWeight.values[((weight / 100).round() - 1).clamp(0, 8)],
  fontVariations: weight == null ? null : [FontVariation('wght', weight)],
);

String _ar(int n) {
  const d = '٠١٢٣٤٥٦٧٨٩';
  return n.toString().split('').map((c) => d[int.parse(c)]).join();
}

/// "1 / 3" with the app's Numerals (Arabic-Indic in the Arabic UI).
String pageLabel(BuildContext context, int i, int n) {
  final f = context.hudaFormat;
  return '${f.number(i + 1)} / ${f.number(n)}';
}

/// The Huda glyph tinted [color] at [height] (logical).
class HudaGlyph extends StatelessWidget {
  const HudaGlyph({super.key, required this.color, this.height = 14});
  final Color color;
  final double height;

  static const _gw = 830 / 1024;
  static const _gh = 448 / 1024;

  @override
  Widget build(BuildContext context) {
    final side = height / _gh;
    Widget img() => ColorFiltered(
      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
      child: Image.asset(
        BrandedShareFrame.logoAsset,
        width: side,
        height: side,
        filterQuality: FilterQuality.medium,
      ),
    );
    return SizedBox(
      width: side * _gw,
      height: height,
      child: OverflowBox(maxWidth: side, maxHeight: side, child: img()),
    );
  }
}

/// Glyph + the app's name in the app's language, in a row (the quiet brand
/// line most styles use). The glyph leads the name in either direction.
class BrandLine extends StatelessWidget {
  const BrandLine({
    super.key,
    required this.color,
    this.family = 'Amiri',
    this.size = 10.5,
  });
  final Color color;
  final String family;
  final double size;
  @override
  Widget build(BuildContext context) {
    final language = Localizations.localeOf(context).languageCode;
    final rtl = const {'ar', 'ur'}.contains(language);
    final direction = rtl ? TextDirection.rtl : TextDirection.ltr;
    return Row(
      mainAxisSize: MainAxisSize.min,
      textDirection: direction,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        HudaGlyph(color: color, height: size * 1.05),
        SizedBox(width: size * 0.5),
        Text(
          BrandedShareFrame.markName(context),
          textDirection: direction,
          style: font(
            family,
            size: size,
            color: color,
            height: 1,
            // Spacing would pull joined letters apart.
            letterSpacing: rtl ? 0 : 0.8,
          ),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------ geometry helpers

Offset polar(Offset c, double r, double a) =>
    c + Offset(math.cos(a), math.sin(a)) * r;

Paint stroke(Color c, double w) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..color = c
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round
  ..isAntiAlias = true;

Paint fill(Color c) => Paint()
  ..color = c
  ..isAntiAlias = true;

/// A soft radial pool of light.
void glow(Canvas canvas, Offset c, double r, Color color, double alpha) {
  canvas.drawCircle(
    c,
    r,
    Paint()
      ..shader = RadialGradient(
        colors: [
          color.withValues(alpha: alpha),
          color.withValues(alpha: alpha * 0.45),
          color.withValues(alpha: 0),
        ],
        stops: const [0, 0.4, 1],
      ).createShader(Rect.fromCircle(center: c, radius: r)),
  );
}

String arDigits(int n) => _ar(n);
