import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/presentation/widgets/design/ornament/ornaments.dart';
import 'package:huda/presentation/widgets/quran_home/quran_identity.dart';
import 'package:huda/presentation/widgets/quran_home/quran_surah_headers.dart';
import 'package:huda/presentation/widgets/share/share_image_frame.dart';
import 'package:huda/presentation/widgets/share/share_pagination.dart';
import 'package:huda/presentation/widgets/share/share_style.dart';

/// The Quran share look (interim, phase 1): illuminated gold bands around a
/// vellum page with the surah headpiece, the ayah in the reader's Quran
/// font with its rosette, then the translation and tafsir. The reference
/// sits at the foot with the Huda mark; a series' page number rides the
/// frame's bottom border.
class QuranShareStyle extends ShareStyle {
  const QuranShareStyle({this.quranFontFamily});

  /// The reader's Quran font (Settings), as today's card used.
  final String? quranFontFamily;

  @override
  String get id => 'quran-illuminated';

  @override
  bool fits(ShareContent content) => content is QuranShareContent;

  /// Space between the ayah, translation and tafsir (the rosette rule).
  static const double blockGap = 12 + 12 + 12;

  static const _band = 20.0;
  static const _inset = 20.0;
  static const _foot = 34.0;

  static Color _vellum(HudaTokens tokens) =>
      Color.lerp(Colors.white, tokens.gilt, 0.08)!;

  static Color _ink(HudaTokens tokens) =>
      Color.lerp(tokens.chrome, Colors.black, 0.35)!;

  @override
  ShareBlock block(
    BuildContext context,
    ShareFormat format,
    ShareContent content,
    int index,
  ) {
    final tokens = context.tokens;
    final ink = _ink(tokens);
    final text = content.texts[index];
    final role = shareRoleOf(text);
    if (text.kind == ShareTextKind.ayah) {
      final ayah = shareResolve(
        context,
        context.type.ayah.copyWith(
          fontFamily: quranFontFamily,
          height: 2.1,
          color: ink,
        ),
      );
      return ShareBlock(
        role: ShareTextRole.sacred,
        text: text.text,
        direction: TextDirection.rtl,
        range: ShareTypeScale.of(format, ShareTextRole.sacred),
        gapBefore: blockGap,
        style: (s) => ayah.copyWith(fontSize: s),
        endMark: (s) => (s * 1.15).roundToDouble(),
      );
    }
    final body = shareResolve(context, Theme.of(context).textTheme.bodyLarge);
    return ShareBlock(
      role: role,
      text: text.text,
      direction: text.direction,
      range: ShareTypeScale.of(format, role),
      gapBefore: blockGap,
      style: (s) => body.copyWith(
        fontSize: s,
        height: role == ShareTextRole.arabicProse ? 1.75 : 1.55,
        color: ink.withValues(alpha: 0.86),
      ),
    );
  }

  @override
  Widget separator(
    BuildContext context,
    ShareContent content,
    int index,
    double height,
  ) {
    final gold = HudaTokensGold.onPaper(
      Theme.of(context).colorScheme,
      context.tokens,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: _Divider(color: gold),
    );
  }

  @override
  Widget endMark(
    BuildContext context,
    ShareContent content,
    int index,
    double side,
  ) {
    final tokens = context.tokens;
    return QuranAyahRosette(
      number: (content as QuranShareContent).ayah,
      size: side,
      color: HudaTokensGold.onPaper(Theme.of(context).colorScheme, tokens),
      background: _vellum(tokens),
      mushafDigits: true,
    );
  }

  @override
  Widget page(BuildContext context, SharePageSpec spec, Widget text) {
    final content = spec.content as QuranShareContent;
    final format = spec.format;
    final tokens = context.tokens;
    final scheme = Theme.of(context).colorScheme;
    final vellum = _vellum(tokens);
    final ink = _ink(tokens);
    final gold = HudaTokensGold.onPaper(scheme, tokens);
    final square = format == ShareFormat.square;
    final headpiece = square ? 44.0 : 54.0;
    const top = _band + 14;
    const bottom = 12 + _foot + 14 + _band;
    // Story: the headpiece starts below the 250 px line and the text room
    // ends on the 400 px line; the foot rests in the bottom zone.
    final storyTop = format == ShareFormat.story
        ? math.max(0.0, format.safeTop - top)
        : 0.0;
    final storyBottom = format == ShareFormat.story
        ? math.max(0.0, format.safeBottom - bottom)
        : 0.0;
    final reference = content.reference;
    return DecoratedBox(
      decoration: BoxDecoration(gradient: tokens.chromeGradient),
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _IlluminatedBandPainter(gold: tokens.gilt, band: _band),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(_band),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: vellum,
                border: Border.all(color: gold, width: 1.2),
              ),
              child: Padding(
                padding: EdgeInsets.fromLTRB(_inset, 14 + storyTop, _inset, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: headpiece,
                      child: QuranHeadpiece(
                        surah: content.surah,
                        style: QuranHeadpieceStyle.finials,
                        colors: QuranHeadpieceColors(
                          accent: gold,
                          page: vellum,
                          ink: ink,
                          muted: ink.withValues(alpha: 0.72),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Expanded(child: Center(child: text)),
                    SizedBox(height: 12 + storyBottom),
                    SizedBox(
                      height: _foot,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Text(
                              reference,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textDirection: shareTextDirection(reference),
                              style: Theme.of(
                                context,
                              ).textTheme.labelMedium?.copyWith(color: ink),
                            ),
                          ),
                          _QuranLogo(gold: gold),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // The page number rides the frame's foot like a small tab.
          if (spec.count > 1)
            Positioned(
              left: 0,
              right: 0,
              bottom: _band - 12,
              child: Center(
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: vellum,
                    shape: const StadiumBorder(),
                  ),
                  child: SharePageMark(
                    index: spec.index,
                    count: spec.count,
                    color: ink,
                    line: gold,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

abstract final class HudaTokensGold {
  static Color onPaper(ColorScheme scheme, HudaTokens tokens) =>
      scheme.brightness == Brightness.light
      ? scheme.tertiary
      : Color.lerp(tokens.gilt, Colors.black, 0.35)!;
}

class _QuranLogo extends StatelessWidget {
  const _QuranLogo({required this.gold});

  final Color gold;

  @override
  Widget build(BuildContext context) => Column(
    key: const ValueKey('quran_share_logo'),
    mainAxisSize: MainAxisSize.min,
    children: [
      SizedBox(
        width: 34,
        height: 16,
        child: OverflowBox(
          maxWidth: 38,
          maxHeight: 38,
          child: ColorFiltered(
            colorFilter: ColorFilter.mode(gold, BlendMode.srcIn),
            child: Image.asset(
              BrandedShareFrame.logoAsset,
              width: 38,
              height: 38,
              filterQuality: FilterQuality.medium,
            ),
          ),
        ),
      ),
      const SizedBox(height: 2),
      Text(
        BrandedShareFrame.markName(context),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: gold),
      ),
    ],
  );
}

class _Divider extends StatelessWidget {
  const _Divider({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    Widget rule(bool fadeStart) => Expanded(
      child: Container(
        height: 1,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: fadeStart
                ? [color.withValues(alpha: 0), color]
                : [color, color.withValues(alpha: 0)],
          ),
        ),
      ),
    );
    return Row(
      children: [
        rule(true),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: CustomPaint(
            size: const Size.square(12),
            painter: QuranRosettePainter(
              color: color,
              fill: color.withValues(alpha: 0.2),
              stroke: 1,
            ),
          ),
        ),
        rule(false),
      ],
    );
  }
}

class _IlluminatedBandPainter extends CustomPainter {
  const _IlluminatedBandPainter({required this.gold, required this.band});

  final Color gold;
  final double band;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = gold.withValues(alpha: 0.85);
    final outer = (Offset.zero & size).deflate(4);
    final inner = (Offset.zero & size).deflate(band - 3);
    canvas.drawRect(outer, line);
    canvas.drawRect(inner, line);
    final style = OrnamentStyle(
      color: gold.withValues(alpha: 0.7),
      render: OrnamentRender.line,
      stroke: 0.9,
    );
    final mid = band / 2 + 0.5;
    final strip = band - 12;
    void run(Offset from, double length, double angle) {
      canvas.save();
      canvas.translate(from.dx, from.dy);
      canvas.rotate(angle);
      ArabesqueBorderPainter(
        style: style,
        module: 18,
      ).paint(canvas, Size(length, strip));
      canvas.restore();
    }

    final h = size.height;
    final w = size.width;
    final corner = band + 4;
    run(Offset(corner, mid - strip / 2), w - corner * 2, 0);
    run(Offset(corner, h - mid - strip / 2), w - corner * 2, 0);
    run(Offset(mid + strip / 2, corner), h - corner * 2, math.pi / 2);
    run(Offset(w - mid + strip / 2, corner), h - corner * 2, math.pi / 2);
    for (final c in [
      Offset(mid, mid),
      Offset(w - mid, mid),
      Offset(mid, h - mid),
      Offset(w - mid, h - mid),
    ]) {
      final r = band / 2 - 2;
      canvas.drawPath(
        QuranGeometry.lobedCircle(c, r),
        Paint()..color = gold.withValues(alpha: 0.25),
      );
      canvas.drawPath(QuranGeometry.lobedCircle(c, r), line);
      canvas.drawCircle(c, r * 0.3, Paint()..color = gold);
    }
  }

  @override
  bool shouldRepaint(_IlluminatedBandPainter old) =>
      old.gold != gold || old.band != band;
}
