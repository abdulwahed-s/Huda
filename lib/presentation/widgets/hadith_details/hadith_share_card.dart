import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:huda/core/theme/huda_theme.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/core/utils/hadith_text_formatter.dart';
import 'package:huda/cubit/theme/theme_cubit.dart';
import 'package:huda/presentation/widgets/design/ornament/ornaments.dart';
import 'package:huda/presentation/widgets/hadith/hadith_identity.dart';
import 'package:huda/presentation/widgets/hadith_details/hadith_text.dart';
import 'package:huda/presentation/widgets/share/share_image_frame.dart';
import 'package:huda/presentation/widgets/share/share_pagination.dart';
import 'package:huda/presentation/widgets/share/share_style.dart';

/// A hadith's runs as share text runs (narrators, Quran quotes, bold).
List<ShareTextRun> hadithShareRuns(List<HadithTextRun> runs) => [
  for (final run in runs)
    ShareTextRun(run.text, {
      if (run.bold && !run.matn) ShareMark.strong,
      if (run.italic) ShareMark.emphasis,
      if (run.narrator) ShareMark.narrator,
      if (run.quran) ShareMark.quran,
    }),
];

/// The Hadith share look (interim, phase 1): a ruled paper page, the
/// collection and chapter at the head, the chain-of-narrators ornament,
/// the text, the grade colophon, and the collection's seal with the Huda
/// mark at the foot. Always on light paper, as today.
class HadithShareStyle extends ShareStyle {
  const HadithShareStyle();

  @override
  String get id => 'hadith-paper';

  @override
  bool fits(ShareContent content) => content is HadithShareContent;

  /// Space between the Arabic and the translation (the rule band).
  static const double blockGap = 14 + 10 + 14;

  static const _sacredMax = 28.0;

  static ThemeData _paper(BuildContext context) {
    final theme = Theme.of(context);
    if (theme.brightness == Brightness.light) return theme;
    try {
      final state = context.read<ThemeCubit>().state;
      return HudaTheme.build(
        colorTheme: state.colorTheme,
        details: state.savedDetails,
        brightness: Brightness.light,
        fontFamily: state.fontFamily,
      );
    } catch (_) {
      return theme;
    }
  }

  @override
  Widget scope(BuildContext context, Widget child) => Theme(
    data: _paper(context),
    child: DefaultTextStyle(
      style: _paper(context).textTheme.bodyMedium!,
      child: child,
    ),
  );

  @override
  ShareBlock block(
    BuildContext context,
    ShareFormat format,
    ShareContent content,
    int index,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = context.tokens;
    final text = content.texts[index];
    final role = shareRoleOf(text);
    TextStyle? mark(Set<ShareMark> marks) => marks.isEmpty
        ? null
        : TextStyle(
            fontWeight:
                marks.contains(ShareMark.strong) ||
                    marks.contains(ShareMark.quran)
                ? FontWeight.w700
                : null,
            fontStyle: marks.contains(ShareMark.emphasis)
                ? FontStyle.italic
                : null,
            color: marks.contains(ShareMark.narrator)
                ? scheme.primary
                : marks.contains(ShareMark.quran)
                ? tokens.ornament
                : null,
          );
    final runs = text.runs == null
        ? null
        : [for (final r in text.runs!) ShareRun(r.text, mark(r.marks))];
    final TextStyle base;
    final SizeRange range;
    if (text.kind == ShareTextKind.hadith) {
      base = shareResolve(
        context,
        text.quiet
            ? context.type.hadith.copyWith(
                height: 1.9,
                color: scheme.onSurfaceVariant,
              )
            : context.type.hadith.copyWith(height: 2, color: scheme.onSurface),
      );
      final scale = ShareTypeScale.of(format, role);
      range = SizeRange(
        scale.min,
        role == ShareTextRole.sacred
            ? math.min(scale.max, _sacredMax)
            : scale.max,
      );
    } else {
      base = shareResolve(
        context,
        theme.textTheme.bodyMedium!.copyWith(
          height: role == ShareTextRole.arabicProse ? 1.8 : 1.55,
          color: scheme.onSurface,
        ),
      );
      range = ShareTypeScale.of(format, role);
    }
    return ShareBlock(
      role: role,
      text: text.text,
      runs: runs,
      direction: text.kind == ShareTextKind.hadith
          ? TextDirection.rtl
          : text.direction,
      textAlign: TextAlign.start,
      range: range,
      gapBefore: blockGap,
      style: (s) => base.copyWith(fontSize: s),
    );
  }

  @override
  Widget separator(
    BuildContext context,
    ShareContent content,
    int index,
    double height,
  ) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 14),
    child: Center(
      child: SizedBox(
        width: 110,
        height: 10,
        child: Ornament(
          painter: RuleBandPainter(
            style: _gilt(context),
            textDirection: TextDirection.ltr,
            points: 4,
          ),
        ),
      ),
    ),
  );

  static OrnamentStyle _gilt(BuildContext context) => OrnamentStyle(
    color: context.tokens.ornament.withValues(alpha: 0.8),
    render: OrnamentRender.line,
    stroke: context.tokens.stroke.fine,
  );

  @override
  Widget page(BuildContext context, SharePageSpec spec, Widget text) {
    final content = spec.content as HadithShareContent;
    final format = spec.format;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = context.tokens;
    final ink = scheme.primary;
    final paper = Color.lerp(scheme.surfaceContainerLowest, tokens.gilt, 0.07)!;
    final square = format == ShareFormat.square;
    final compact = square || format == ShareFormat.post;
    final margin = square ? 12.0 : 16.0;
    final inset = square ? 20.0 : 24.0;
    final seal = square ? 56.0 : (compact ? 64.0 : 76.0);
    final topPad = square ? 18.0 : 24.0;
    const bottomPad = 16.0;
    const gap = 14.0;
    final grade = content.grade;
    final gradeHeight = grade == null ? 0.0 : 24.0 + 10;
    final storyTop = format == ShareFormat.story
        ? math.max(0.0, format.safeTop - margin - topPad)
        : 0.0;
    final storyBottom = format == ShareFormat.story
        ? math.max(
            0.0,
            format.safeBottom - (gap + gradeHeight + seal + bottomPad + margin),
          )
        : 0.0;
    final rubric = content.rubric;
    final head = [
      Text(
        content.collection,
        key: const ValueKey('hadith_share_collection'),
        textAlign: TextAlign.center,
        textDirection: shareTextDirection(content.collection),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: context.type.eyebrow.copyWith(color: scheme.tertiary),
      ),
      if (rubric != null) ...[
        const SizedBox(height: 6),
        Text(
          rubric,
          key: const ValueKey('hadith_share_rubric'),
          textAlign: TextAlign.center,
          textDirection: shareTextDirection(rubric),
          maxLines: square ? 1 : 2,
          overflow: TextOverflow.ellipsis,
          style: RegExp(r'[؀-ۿ]').hasMatch(rubric)
              ? context.type.arabicTitle.copyWith(
                  fontSize: 16,
                  height: 1.5,
                  color: ink,
                )
              : theme.textTheme.titleSmall?.copyWith(color: ink),
        ),
      ],
      if (content.narrators > 0 && !square) ...[
        const SizedBox(height: 10),
        Center(
          child: SizedBox(
            width: HadithChainPainter.widthFor(content.narrators),
            height: 14,
            child: Ornament(
              painter: HadithChainPainter(
                style: OrnamentStyle(
                  color: ink.withValues(alpha: 0.8),
                  render: OrnamentRender.line,
                  stroke: tokens.stroke.fine,
                ),
                nodes: content.narrators,
                textDirection: TextDirection.rtl,
              ),
            ),
          ),
        ),
      ],
    ];
    final foot = SizedBox(
      height: seal,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Transform.rotate(
            angle: -0.12,
            child: HadithSeal(
              key: const ValueKey('hadith_share_seal'),
              size: seal,
              color: ink,
              child: Padding(
                padding: EdgeInsets.all(seal * 0.17),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        content.collectionArabic ?? content.collection,
                        textDirection: shareTextDirection(
                          content.collectionArabic ?? content.collection,
                        ),
                        style: context.type.arabicLabel.copyWith(
                          fontSize: 12,
                          height: 1.3,
                          fontWeight: FontWeight.w700,
                          color: ink,
                        ),
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        content.number,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: ink,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: spec.count > 1
                ? Center(
                    child: SharePageMark(
                      index: spec.index,
                      count: spec.count,
                      color: ink,
                      line: tokens.ornament.withValues(alpha: 0.7),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          _Mark(color: ink),
        ],
      ),
    );
    return ColoredBox(
      color: paper,
      child: Padding(
        padding: EdgeInsets.all(margin),
        child: CustomPaint(
          painter: RuledFramePainter(
            style: _gilt(context),
            rules: const [0, 4, 10],
            corners: CornerMark.square,
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              inset,
              topPad + storyTop,
              inset,
              bottomPad,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ...head,
                const SizedBox(height: gap),
                Expanded(child: Center(child: text)),
                SizedBox(height: gap + storyBottom),
                if (grade != null) ...[
                  SizedBox(
                    height: 24,
                    child: Center(
                      child: HadithGrade(
                        key: const ValueKey('hadith_share_grade'),
                        grade: grade,
                        gradedBy: content.gradedBy,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                foot,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Mark extends StatelessWidget {
  const _Mark({required this.color});

  final Color color;

  static const _glyphWidth = 830 / 1024;
  static const _glyphHeight = 448 / 1024;
  static const _height = 16.0;

  @override
  Widget build(BuildContext context) {
    const side = _height / _glyphHeight;
    return Column(
      key: const ValueKey('hadith_share_logo'),
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: side * _glyphWidth,
          height: _height,
          child: OverflowBox(
            maxWidth: side,
            maxHeight: side,
            child: ColorFiltered(
              colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
              child: Image.asset(
                BrandedShareFrame.logoAsset,
                width: side,
                height: side,
                filterQuality: FilterQuality.medium,
              ),
            ),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          BrandedShareFrame.markName(context),
          style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color),
        ),
      ],
    );
  }
}
