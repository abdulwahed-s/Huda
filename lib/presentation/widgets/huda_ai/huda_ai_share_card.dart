import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/capitals.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/data/models/counseling_response_model.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/design/ornament/ornaments.dart';
import 'package:huda/presentation/widgets/huda_ai/huda_ai_identity.dart';
import 'package:huda/presentation/widgets/share/share_image_frame.dart';
import 'package:huda/presentation/widgets/share/share_pagination.dart';
import 'package:huda/presentation/widgets/share/share_style.dart';

/// A Huda AI answer as share content: the question, then the answer's
/// markdown as paragraphs, headings and list items.
HudaAiShareContent hudaAiAnswerContent(
  AppLocalizations l10n, {
  required String answer,
  String? question,
}) {
  final asked = question?.trim() ?? '';
  return HudaAiShareContent(
    texts: [
      if (asked.isNotEmpty) ...[
        ShareText(ShareTextKind.label, l10n.hudaAiYouAsked, keepWithNext: true),
        ShareText(
          ShareTextKind.question,
          asked,
          lead: ShareLead.line,
          keepWithNext: true,
        ),
      ],
      ...hudaAiMarkdownTexts(answer),
    ],
  );
}

/// A counselling response as share content: what the person shared, then
/// guidance, Quranic wisdom and a du'a as titled sections.
HudaAiShareContent hudaAiCounselContent(
  AppLocalizations l10n,
  CounselingResponse r, {
  String? feeling,
}) {
  final shared = feeling?.trim() ?? '';
  final sections = <List<ShareText>>[
    if (r.counselingText.trim().isNotEmpty)
      [
        ShareText(ShareTextKind.heading, l10n.guidance, keepWithNext: true),
        ...hudaAiMarkdownTexts(r.counselingText.trim(), lead: ShareLead.line),
      ],
    if (r.ayah.trim().isNotEmpty)
      [
        ShareText(
          ShareTextKind.heading,
          l10n.quranicWisdom,
          keepWithNext: true,
        ),
        ShareText(ShareTextKind.ayah, r.ayah.trim(), lead: ShareLead.line),
        if (r.ayahTranslation.trim().isNotEmpty)
          ShareText(
            ShareTextKind.translation,
            r.ayahTranslation.trim(),
            lead: ShareLead.line,
          ),
        if (r.ayahReference.trim().isNotEmpty)
          ShareText(
            ShareTextKind.label,
            r.ayahReference.trim(),
            lead: ShareLead.line,
          ),
      ],
    if (r.duaa.trim().isNotEmpty)
      [
        ShareText(ShareTextKind.heading, l10n.duaa, keepWithNext: true),
        ShareText(ShareTextKind.dhikr, r.duaa.trim(), lead: ShareLead.line),
        if (r.duaaTranslation.trim().isNotEmpty)
          ShareText(
            ShareTextKind.translation,
            r.duaaTranslation.trim(),
            lead: ShareLead.line,
          ),
      ],
  ];
  return HudaAiShareContent(
    counsel: true,
    texts: [
      if (shared.isNotEmpty) ...[
        ShareText(
          ShareTextKind.label,
          l10n.hudaAiYouShared,
          keepWithNext: true,
        ),
        ShareText(
          ShareTextKind.question,
          shared,
          lead: ShareLead.line,
          keepWithNext: true,
        ),
      ],
      for (var i = 0; i < sections.length; i++)
        for (var j = 0; j < sections[i].length; j++)
          j == 0 && (i > 0 || shared.isNotEmpty)
              ? _withLead(
                  sections[i][j],
                  i > 0 ? ShareLead.divider : ShareLead.paragraph,
                )
              : sections[i][j],
    ],
  );
}

ShareText _withLead(ShareText t, ShareLead lead) => ShareText(
  t.kind,
  t.text,
  runs: t.runs,
  lead: lead,
  marker: t.marker,
  quiet: t.quiet,
  keepWithNext: t.keepWithNext,
);

/// Markdown (as Huda AI writes it) to share texts: paragraphs, headings and
/// list items, with bold and italic runs. Links keep their text; code
/// keeps its characters.
List<ShareText> hudaAiMarkdownTexts(
  String data, {
  ShareLead lead = ShareLead.paragraph,
}) {
  final out = <ShareText>[];
  final paragraph = <String>[];
  var list = false;
  var code = false;
  ShareLead next() => out.isEmpty ? lead : ShareLead.paragraph;
  void flush() {
    if (paragraph.isEmpty) return;
    out.add(
      ShareText(
        ShareTextKind.prose,
        '',
        runs: _inline(paragraph.join(' ')),
        lead: next(),
      ),
    );
    paragraph.clear();
    list = false;
  }

  final heading = RegExp(r'^#{1,6}\s+(.*?)\s*#*$');
  final bullet = RegExp(r'^[-*+•]\s+(.*)$');
  final numbered = RegExp(r'^(\d+)[.)]\s+(.*)$');
  final quote = RegExp(r'^>\s?(.*)$');
  final rule = RegExp(r'^(?:-{3,}|\*{3,}|_{3,})$');
  for (final raw in data.replaceAll('\r\n', '\n').split('\n')) {
    final line = raw.trim();
    if (line.startsWith('```')) {
      flush();
      code = !code;
      continue;
    }
    if (code) {
      if (line.isNotEmpty) paragraph.add(line);
      continue;
    }
    if (line.isEmpty || rule.hasMatch(line)) {
      flush();
      continue;
    }
    if (heading.firstMatch(line) case final m?) {
      flush();
      out.add(
        ShareText(
          ShareTextKind.heading,
          '',
          runs: _inline(m.group(1)!),
          lead: next(),
          keepWithNext: true,
        ),
      );
      continue;
    }
    final item = bullet.firstMatch(line);
    final number = item == null ? numbered.firstMatch(line) : null;
    if (item != null || number != null) {
      final wasList = list;
      flush();
      out.add(
        ShareText(
          ShareTextKind.prose,
          '',
          runs: _inline(item?.group(1) ?? number!.group(2)!),
          lead: wasList ? ShareLead.line : next(),
          marker: item != null ? '•' : '${number!.group(1)}.',
        ),
      );
      list = true;
      continue;
    }
    if (list && raw.startsWith(RegExp(r'\s{2,}')) && out.isNotEmpty) {
      // A list item's continuation line.
      final last = out.removeLast();
      out.add(
        ShareText(
          last.kind,
          '',
          runs: [...last.runs!, const ShareTextRun(' '), ..._inline(line)],
          lead: last.lead,
          marker: last.marker,
        ),
      );
      continue;
    }
    list = false;
    paragraph.add(quote.firstMatch(line)?.group(1) ?? line);
  }
  flush();
  return out;
}

final _inlinePattern = RegExp(
  r'\*\*(.+?)\*\*|__(.+?)__|(?<![\w*])\*(?!\s)(.+?)(?<!\s)\*(?!\w)|`([^`]+)`|\[([^\]]+)\]\([^)]*\)',
);

List<ShareTextRun> _inline(String text) {
  final runs = <ShareTextRun>[];
  var at = 0;
  for (final m in _inlinePattern.allMatches(text)) {
    if (m.start > at) runs.add(ShareTextRun(text.substring(at, m.start)));
    if (m.group(1) ?? m.group(2) case final strong?) {
      runs.add(ShareTextRun(strong, const {ShareMark.strong}));
    } else if (m.group(3) case final em?) {
      runs.add(ShareTextRun(em, const {ShareMark.emphasis}));
    } else {
      runs.add(ShareTextRun(m.group(4) ?? m.group(5)!));
    }
    at = m.end;
  }
  if (at < text.length) runs.add(ShareTextRun(text.substring(at)));
  return runs.isEmpty ? [ShareTextRun(text)] : runs;
}

/// The Huda AI share look (its house style, kept): a calm page lit by noor
/// motes in the top corner, the gilt eyebrow, the question, the answer, and
/// the AI disclaimer with the Huda mark at the foot.
class HudaAiShareStyle extends ShareStyle {
  const HudaAiShareStyle();

  @override
  String get id => 'huda-ai-noor';

  @override
  bool fits(ShareContent content) => content is HudaAiShareContent;

  static const _margin = 28.0;

  /// The question column leaves the top corner to the noor.
  static const _questionEnd = 76.0;
  static const _listIndent = 22.0;
  static const _sacredMax = 26.0;
  static const _foot = 40.0;

  double _gap(ShareContent content, int index) {
    final text = content.texts[index];
    if (index > 0 && content.texts[index - 1].kind == ShareTextKind.question) {
      return 22;
    }
    return switch (text.lead) {
      ShareLead.divider => 18 + 14 + 18,
      ShareLead.paragraph => text.kind == ShareTextKind.heading ? 16 : 12,
      ShareLead.line => switch (text.kind) {
        ShareTextKind.question => 4,
        _ when text.marker != null => 6,
        _ => 10,
      },
    };
  }

  @override
  ShareBlock block(
    BuildContext context,
    ShareFormat format,
    ShareContent content,
    int index,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final type = theme.textTheme;
    final text = content.texts[index];
    final role = shareRoleOf(text);
    final rtl = text.direction == TextDirection.rtl;
    TextStyle? mark(Set<ShareMark> marks) => marks.isEmpty
        ? null
        : TextStyle(
            fontWeight: marks.contains(ShareMark.strong)
                ? FontWeight.w700
                : null,
            fontStyle: marks.contains(ShareMark.emphasis) && !rtl
                ? FontStyle.italic
                : null,
          );
    final runs = text.runs == null
        ? null
        : [for (final r in text.runs!) ShareRun(r.text, mark(r.marks))];
    ShareBlock fixed(
      TextStyle? style, {
      double insetEnd = 0,
      TextAlign? align,
    }) {
      final resolved = shareResolve(context, style);
      return ShareBlock(
        role: role,
        text: text.text,
        runs: runs,
        direction: text.direction,
        textAlign: align ?? TextAlign.start,
        range: SizeRange.fixed(resolved.fontSize ?? 14),
        gapBefore: _gap(content, index),
        keepWithNext: text.keepWithNext,
        insetEnd: insetEnd,
        style: (s) => resolved.copyWith(fontSize: s),
      );
    }

    final counsel = (content as HudaAiShareContent).counsel;
    switch (text.kind) {
      case ShareTextKind.label
          when index + 1 < content.texts.length &&
              content.texts[index + 1].kind == ShareTextKind.question:
        return fixed(
          type.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
          insetEnd: _questionEnd,
        );
      case ShareTextKind.label:
        return fixed(
          type.labelMedium?.copyWith(color: scheme.tertiary),
          align: TextAlign.center,
        );
      case ShareTextKind.question:
        return fixed(
          type.titleMedium?.copyWith(color: scheme.onSurface),
          insetEnd: _questionEnd,
        );
      case ShareTextKind.heading:
        return fixed(
          counsel
              ? type.labelLarge?.copyWith(color: scheme.primary)
              : type.titleSmall?.copyWith(color: scheme.onSurface),
        );
      case ShareTextKind.ayah || ShareTextKind.dhikr || ShareTextKind.hadith:
        final arabic = shareResolve(
          context,
          context.type.hadith.copyWith(height: 2, color: scheme.onSurface),
        );
        final scale = ShareTypeScale.of(format, ShareTextRole.sacred);
        return ShareBlock(
          role: ShareTextRole.sacred,
          text: text.text,
          direction: TextDirection.rtl,
          range: SizeRange(scale.min, math.min(scale.max, _sacredMax)),
          gapBefore: _gap(content, index),
          style: (s) => arabic.copyWith(fontSize: s),
        );
      default:
        final translation = text.kind == ShareTextKind.translation;
        final body = shareResolve(
          context,
          type.bodyMedium?.copyWith(
            height: role == ShareTextRole.arabicProse ? 1.8 : 1.55,
            color: translation ? scheme.onSurfaceVariant : scheme.onSurface,
          ),
        );
        return ShareBlock(
          role: role,
          text: text.text,
          runs: runs,
          direction: text.direction,
          textAlign: translation ? TextAlign.center : TextAlign.start,
          range: ShareTypeScale.of(format, role),
          gapBefore: _gap(content, index),
          keepWithNext: text.keepWithNext,
          insetStart: text.marker == null ? 0 : _listIndent,
          noCutAt: shareLeadNoCut(text),
          style: (s) => body.copyWith(fontSize: s),
        );
    }
  }

  @override
  Widget separator(
    BuildContext context,
    ShareContent content,
    int index,
    double height,
  ) => content.texts[index].lead == ShareLead.divider
      ? const Center(child: HudaAiMoteDivider())
      : const SizedBox.shrink();

  @override
  Widget marker(
    BuildContext context,
    ShareBlock block,
    double size,
    String marker,
  ) => Text(
    marker,
    textScaler: TextScaler.noScaling,
    style: block
        .style(size)
        .copyWith(
          color: marker == '•' ? context.tokens.ornament : null,
          fontWeight: marker == '•' ? null : FontWeight.w700,
        ),
  );

  @override
  Widget page(BuildContext context, SharePageSpec spec, Widget text) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = context.tokens;
    final l10n = AppLocalizations.of(context)!;
    final dark = theme.brightness == Brightness.dark;
    final format = spec.format;
    final counsel = (spec.content as HudaAiShareContent).counsel;
    final eyebrow = counsel
        ? '${l10n.hudaAI} · ${l10n.counseling}'
        : l10n.hudaAI;
    final page = dark
        ? scheme.surfaceContainerLow
        : scheme.surfaceContainerLowest;
    final square = format == ShareFormat.square;
    // The full noor only where the question column leaves its corner free
    // (the first page of an answer with a question); later pages start
    // with full-width text, so the light draws back into the corner.
    final texts = spec.content.texts;
    final corner =
        spec.index == 0 &&
        texts.length > 1 &&
        texts[1].kind == ShareTextKind.question;
    final noor = corner ? 250.0 : 150.0;
    // Story: the eyebrow starts below the 250 px line, and the foot (with
    // the AI disclaimer, which must stay readable) ends on the 400 px line.
    final top = math.max(square ? 24.0 : 32.0, format.safeTop);
    final bottom = math.max(square ? 18.0 : 24.0, format.safeBottom);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: page,
        gradient: RadialGradient(
          center: AlignmentDirectional.topEnd.resolve(
            Directionality.of(context),
          ),
          radius: 1.1,
          colors: [
            Color.alphaBlend(
              tokens.ornament.withValues(alpha: dark ? 0.12 : 0.08),
              page,
            ),
            page,
          ],
        ),
      ),
      child: Stack(
        children: [
          PositionedDirectional(
            top: corner ? -96 : -78,
            end: corner ? -96 : -78,
            child: Ornament(
              size: Size.square(noor),
              painter: HudaAiNoorPainter(style: OrnamentStyle.of(context)),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(_margin, top, _margin, bottom),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  context.capitals(eyebrow),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.eyebrow.copyWith(color: scheme.tertiary),
                ),
                SizedBox(height: square ? 14 : 20),
                Expanded(
                  child: Align(alignment: Alignment.topCenter, child: text),
                ),
                SizedBox(height: square ? 14 : 20),
                SizedBox(
                  height: _foot,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (spec.count > 1) ...[
                        SharePageMark(
                          index: spec.index,
                          count: spec.count,
                          color: scheme.onSurfaceVariant,
                          line: tokens.ornament.withValues(alpha: 0.7),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: Text(
                          l10n.aiGeneratedDisclaimer,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      _Logo(ink: scheme.primary),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo({required this.ink});

  final Color ink;

  static const _glyphWidth = 830 / 1024;
  static const _glyphHeight = 448 / 1024;
  static const _height = 16.0;

  @override
  Widget build(BuildContext context) {
    const side = _height / _glyphHeight;
    return Column(
      key: const ValueKey('huda_ai_share_logo'),
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: side * _glyphWidth,
          height: _height,
          child: OverflowBox(
            maxWidth: side,
            maxHeight: side,
            child: ColorFiltered(
              colorFilter: ColorFilter.mode(ink, BlendMode.srcIn),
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
          style: Theme.of(context).textTheme.labelSmall?.copyWith(color: ink),
        ),
      ],
    );
  }
}
