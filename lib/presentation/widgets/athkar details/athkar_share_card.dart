import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/capitals.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/athkar/athkar_identity.dart';
import 'package:huda/presentation/widgets/design/ornament/ornaments.dart';
import 'package:huda/presentation/widgets/share/share_image_frame.dart';
import 'package:huda/presentation/widgets/share/share_pagination.dart';
import 'package:huda/presentation/widgets/share/share_style.dart';

/// The Athkar share look (interim, phase 1): the pointed arch fills the
/// page, the rising sun sits in the arch head, the chapter title sits
/// inside under the spring line, and the ×N medallion straddles the arch
/// base between the page number and the gilt Huda mark. Square drops the
/// eyebrow. In a Story the text room ends on the 400 px line and the foot
/// rests in the bottom overlay zone.
class AthkarShareStyle extends ShareStyle {
  const AthkarShareStyle();

  @override
  String get id => 'athkar-arch';

  @override
  bool fits(ShareContent content) => content is AthkarShareContent;

  /// Space between the dhikr and its translation (the petal divider).
  static const double blockGap = 14 + 16 + 12;

  static const _medallion = 56.0;
  static const _side = 16.0;
  static const _inner = 18.0;

  /// The arch's inner padding under the text (room for the medallion).
  static const _archFoot = _medallion / 2 + 8;

  /// The foot under the arch base: half the medallion and the source line.
  static const _footHeight = _medallion / 2 + 3 + 16;

  @override
  ShareBlock block(
    BuildContext context,
    ShareFormat format,
    ShareContent content,
    int index,
  ) {
    final tokens = context.tokens;
    final text = content.texts[index];
    final role = shareRoleOf(text);
    if (role == ShareTextRole.sacred) {
      final dhikr = shareResolve(context, context.type.dhikr);
      return ShareBlock(
        role: role,
        text: text.text,
        direction: TextDirection.rtl,
        range: ShareTypeScale.of(format, role),
        gapBefore: blockGap,
        style: (s) => dhikr.copyWith(fontSize: s, color: tokens.onChrome),
      );
    }
    final body = shareResolve(context, Theme.of(context).textTheme.bodyMedium);
    return ShareBlock(
      role: role,
      text: text.text,
      direction: text.direction,
      range: ShareTypeScale.of(format, role),
      gapBefore: blockGap,
      style: (s) => body.copyWith(
        fontSize: s,
        color: tokens.onChromeMuted,
        height: role == ShareTextRole.arabicProse ? 1.8 : 1.55,
      ),
    );
  }

  @override
  Widget separator(
    BuildContext context,
    ShareContent content,
    int index,
    double height,
  ) => const Padding(
    padding: EdgeInsets.only(top: 14, bottom: 12),
    child: _PetalDivider(),
  );

  @override
  Widget page(BuildContext context, SharePageSpec spec, Widget text) {
    final content = spec.content as AthkarShareContent;
    final format = spec.format;
    final square = format == ShareFormat.square;
    final story = format == ShareFormat.story;
    final head = story ? 0.2 : (square ? 0.12 : 0.16);
    final top = story ? 24.0 : (square ? 12.0 : 16.0);
    final sun = square ? 34.0 : (story ? 50.0 : 44.0);
    final bottom = story
        ? format.safeBottom - _footHeight - _archFoot
        : (square ? 8.0 : 12.0);
    final tokens = context.tokens;
    final gilt = OrnamentStyle.of(context, onChrome: true);
    final l10n = AppLocalizations.of(context)!;
    final header = [
      if (!square) ...[
        Text(
          context.capitals(l10n.athkar),
          textAlign: TextAlign.center,
          style: context.type.eyebrow.copyWith(color: tokens.gilt),
        ),
        const SizedBox(height: 2),
      ],
      Text(
        content.chapter,
        key: const ValueKey('athkar_share_title'),
        textAlign: TextAlign.center,
        textDirection: shareTextDirection(content.chapter),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(
          context,
        ).textTheme.titleSmall?.copyWith(color: tokens.onChrome),
      ),
    ];
    final arch = LayoutBuilder(
      builder: (context, c) {
        final s = gilt.stroke;
        final headH = math.min(
          (c.maxWidth - 2 * s) * head,
          (c.maxHeight - 2 * s) * 0.38,
        );
        return CustomPaint(
          painter: _ArchPanelPainter(
            fill: tokens.onChrome.withValues(alpha: 0.05),
            style: gilt,
            head: head,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(_inner, 0, _inner, _archFoot),
            child: Column(
              children: [
                // The rising sun rests on the spring line, inside the head.
                SizedBox(
                  height: s + headH,
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: SizedBox(
                      height: sun / 2 + 2,
                      child: ClipRect(
                        child: OverflowBox(
                          alignment: Alignment.topCenter,
                          maxHeight: sun,
                          child: SizedBox.square(
                            dimension: sun,
                            child: Ornament(
                              painter: AthkarSunPainter(style: gilt),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Container(height: tokens.stroke.fine, color: tokens.gilt),
                SizedBox(height: square ? 6 : 8),
                ...header,
                SizedBox(height: square ? 8 : 10),
                Expanded(child: Center(child: text)),
              ],
            ),
          ),
        );
      },
    );
    // Below the arch base: the medallion straddles the base with the
    // source inscribed under it; the page number sits at the start, the
    // gilt Huda mark at the end.
    final foot = SizedBox(
      height: _footHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: -_medallion / 2,
            left: 0,
            right: 0,
            child: Center(
              child: _RepetitionMedallion(
                times: content.showRepeat ? content.repeatCount : null,
              ),
            ),
          ),
          Positioned(
            top: _medallion / 2 + 3,
            left: 0,
            right: 0,
            child: Text(
              l10n.athkarSource,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.labelSmall?.copyWith(color: tokens.onChromeMuted),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (spec.count > 1)
            PositionedDirectional(
              top: 9,
              start: 2,
              child: SharePageMark(
                index: spec.index,
                count: spec.count,
                color: tokens.onChrome,
                line: tokens.gilt.withValues(alpha: 0.7),
              ),
            ),
          PositionedDirectional(
            top: 8,
            end: 2,
            child: _BrandMark(color: tokens.gilt, logo: 18),
          ),
        ],
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(gradient: tokens.chromeGradient),
      child: Stack(
        children: [
          Positioned.fill(
            child: Ornament(
              painter: StarFieldPainter(
                style: gilt.copyWith(
                  color: tokens.gilt.withValues(alpha: 0.1),
                  stroke: tokens.stroke.hairline,
                  render: OrnamentRender.line,
                ),
                module: 40,
              ),
            ),
          ),
          if (story) ..._storyLight(context),
          Padding(
            padding: EdgeInsets.fromLTRB(_side, top, _side, bottom),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: arch),
                foot,
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Story only: the overlay zones carry no text, just soft lantern light
  /// at the arch head and five-petal rosettes resting in the bottom zone.
  List<Widget> _storyLight(BuildContext context) {
    final glow = context.tokens.gilt;
    return [
      Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(0, -0.92),
              radius: 0.55,
              colors: [glow.withValues(alpha: 0.18), glow.withValues(alpha: 0)],
            ),
          ),
        ),
      ),
      Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(0, 1.1),
              radius: 0.55,
              colors: [glow.withValues(alpha: 0.1), glow.withValues(alpha: 0)],
            ),
          ),
        ),
      ),
      const Positioned(
        left: 0,
        right: 0,
        bottom: 12,
        child: Center(child: _RosetteRow()),
      ),
    ];
  }
}

class _RosetteRow extends StatelessWidget {
  const _RosetteRow();

  @override
  Widget build(BuildContext context) {
    final gilt = context.tokens.gilt;
    Widget rosette(double s, double a) => SizedBox.square(
      dimension: s,
      child: Ornament(
        painter: RosettePainter(
          style: OrnamentStyle(
            color: gilt.withValues(alpha: a),
            render: OrnamentRender.line,
            stroke: 1,
          ),
          count: 5,
          rings: 1,
        ),
      ),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        rosette(10, 0.35),
        const SizedBox(width: 14),
        rosette(18, 0.55),
        const SizedBox(width: 14),
        rosette(10, 0.35),
      ],
    );
  }
}

class _ArchPanelPainter extends CustomPainter {
  const _ArchPanelPainter({
    required this.fill,
    required this.style,
    required this.head,
  });

  final Color fill;
  final OrnamentStyle style;
  final double head;

  @override
  void paint(Canvas canvas, Size size) {
    final s = style.stroke;
    final outer = Rect.fromLTRB(s, s, size.width - s, size.height - s);
    final inner = outer.deflate(7);
    double spring(Rect r) =>
        1 - math.min(r.width * head, r.height * 0.38) / r.height;
    final body = OrnamentGeometry.pointedArch(outer, springRatio: spring(outer))
      ..close();
    canvas.drawPath(body, Paint()..color = fill);
    style.draw(
      canvas,
      OrnamentGeometry.pointedArch(outer, springRatio: spring(outer)),
      closed: false,
    );
    style.draw(
      canvas,
      OrnamentGeometry.pointedArch(inner, springRatio: spring(inner)),
      closed: false,
    );
    style.draw(
      canvas,
      Path()
        ..moveTo(outer.left, outer.bottom)
        ..lineTo(outer.right, outer.bottom),
      closed: false,
    );
  }

  @override
  bool shouldRepaint(_ArchPanelPainter old) =>
      old.fill != fill || old.style != style || old.head != head;
}

class _PetalDivider extends StatelessWidget {
  const _PetalDivider();

  @override
  Widget build(BuildContext context) {
    final color = context.tokens.gilt;
    final line = Expanded(
      child: Container(height: 1, color: color.withValues(alpha: 0.45)),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 36),
      child: Row(
        children: [
          line,
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: SizedBox.square(
              dimension: 16,
              child: Ornament(
                painter: RosettePainter(
                  style: OrnamentStyle(
                    color: color,
                    render: OrnamentRender.line,
                    stroke: 1,
                  ),
                  count: athkarPetals,
                  rings: 0,
                ),
              ),
            ),
          ),
          line,
        ],
      ),
    );
  }
}

class _RepetitionMedallion extends StatelessWidget {
  const _RepetitionMedallion({required this.times});

  final int? times;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final gilt = OrnamentStyle(
      color: tokens.gilt,
      render: OrnamentRender.line,
      stroke: tokens.stroke.fine,
    );
    return SizedBox.square(
      dimension: AthkarShareStyle._medallion,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: tokens.chrome,
              ),
            ),
          ),
          Positioned.fill(
            child: Ornament(painter: _StarMedallionPainter(style: gilt)),
          ),
          if (times case final count?)
            Text(
              '×${context.hudaFormat.number(math.max(1, count))}',
              key: const ValueKey('athkar_share_repeat'),
              textDirection: TextDirection.ltr,
              style: context.hudaFormat.style(
                Theme.of(
                  context,
                ).textTheme.labelLarge!.copyWith(color: tokens.onChrome),
              ),
            )
          else
            SizedBox.square(
              dimension: 28,
              child: Ornament(
                painter: RosettePainter(
                  style: gilt,
                  count: athkarPetals,
                  rings: 0,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _StarMedallionPainter extends CustomPainter {
  const _StarMedallionPainter({required this.style});

  final OrnamentStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    style.draw(
      canvas,
      OrnamentGeometry.star(c, r - 1, points: 12, innerRatio: 0.86),
    );
    style.draw(
      canvas,
      Path()..addOval(Rect.fromCircle(center: c, radius: r * 0.72)),
    );
  }

  @override
  bool shouldRepaint(_StarMedallionPainter old) => old.style != style;
}

class _BrandMark extends StatelessWidget {
  const _BrandMark({required this.color, required this.logo});

  final Color color;
  final double logo;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      _GiltLogo(color: color, height: logo),
      SizedBox(height: logo / 5),
      Text(
        BrandedShareFrame.markName(context),
        key: const ValueKey('athkar_share_attribution'),
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
          letterSpacing: Directionality.of(context) == TextDirection.rtl
              ? 0
              : 1.2,
          height: 1,
        ),
      ),
    ],
  );
}

class _GiltLogo extends StatelessWidget {
  const _GiltLogo({required this.color, required this.height});

  final Color color;
  final double height;

  static const _glyphWidth = 830 / 1024;
  static const _glyphHeight = 448 / 1024;

  @override
  Widget build(BuildContext context) {
    final side = height / _glyphHeight;
    final light = Color.lerp(color, Colors.white, 0.45)!;
    Widget glyph() => ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (bounds) => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [light, color, Color.lerp(color, Colors.black, 0.12)!],
        stops: const [0.3, 0.55, 0.72],
      ).createShader(bounds),
      child: Image.asset(
        BrandedShareFrame.logoAsset,
        width: side,
        height: side,
        filterQuality: FilterQuality.medium,
      ),
    );
    return SizedBox(
      key: const ValueKey('athkar_share_logo'),
      width: side * _glyphWidth,
      height: height,
      child: OverflowBox(
        maxWidth: side,
        maxHeight: side,
        child: Stack(
          children: [
            Opacity(
              opacity: 0.55,
              child: ImageFiltered(
                imageFilter: ui.ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                child: glyph(),
              ),
            ),
            glyph(),
          ],
        ),
      ),
    );
  }
}
