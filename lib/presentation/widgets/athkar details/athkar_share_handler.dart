import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/data/models/athkar_detail_model.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/athkar%20details/athkar_count_notes.dart';
import 'package:huda/presentation/widgets/share/huda_share_sheet.dart';
import 'package:huda/presentation/widgets/share/share_style.dart';
import 'package:huda/presentation/widgets/share/styles/catalogue.dart';
import 'package:share_plus/share_plus.dart';

// Pair ordinary parentheses first. Only adjacent pairs with matching depths
// form a Hisn quotation. Some records also contain an orphan double delimiter.
String _quoted(String text) {
  final stack = <int>[];
  final pairs = <int, int>{};
  for (var i = 0; i < text.length; i++) {
    if (text[i] == '(') stack.add(i);
    if (text[i] == ')' && stack.isNotEmpty) {
      final open = stack.removeLast();
      pairs[open] = i;
      pairs[i] = open;
    }
  }
  final result = StringBuffer();
  final closes = <int>{};
  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if (closes.contains(i)) {
      result.write('»');
      i++;
      continue;
    }
    if ((c == '(' || c == ')') && i + 1 < text.length && text[i + 1] == c) {
      final end = pairs[i];
      if (end == null && pairs[i + 1] == null) {
        i++;
        continue;
      }
      if (c == '(' && end != null && pairs[i + 1] == end - 1) {
        result.write('«');
        closes.add(end - 1);
        i++;
        continue;
      }
    }
    result.write(c);
  }
  return result.toString();
}

AthkarShareContent athkarImageContent({
  required String chapter,
  required String arabic,
  required String translation,
  required bool showTranslation,
  required int repeat,
}) {
  // Decide on both original texts before changing the quote delimiters.
  final image = AthkarCountNotes.decide([arabic, translation], repeat: repeat);
  return AthkarShareContent(
    chapter: chapter,
    repeatCount: repeat,
    showRepeat: image.showRepeat,
    texts: [
      ShareText(ShareTextKind.dhikr, _quoted(image.texts.first)),
      if (showTranslation)
        ShareText(ShareTextKind.translation, _quoted(image.texts[1])),
    ],
  );
}

Future<void> shareAthkar(
  BuildContext context, {
  required AthkarDetailModel dhikr,
  required int index,
  required String title,
  required String titleEn,
}) {
  final l10n = AppLocalizations.of(context)!;
  return showQuickShareSheet(
    context: context,
    title: l10n.shareDhikr,
    builder: (_) => AthkarShareSheet(
      screenContext: context,
      dhikr: dhikr,
      index: index,
      title: title,
      titleEn: titleEn,
    ),
  );
}

class AthkarShareSheet extends StatefulWidget {
  const AthkarShareSheet({
    super.key,
    required this.screenContext,
    required this.dhikr,
    required this.index,
    required this.title,
    required this.titleEn,
  });

  final BuildContext screenContext;
  final AthkarDetailModel dhikr;
  final int index;
  final String title;
  final String titleEn;

  @override
  State<AthkarShareSheet> createState() => _AthkarShareSheetState();
}

class _AthkarShareSheetState extends State<AthkarShareSheet> {
  bool? _withTranslation;

  String get _translation => (widget.dhikr.translatedText ?? '').trim();

  bool get _arabicUi => Localizations.localeOf(context).languageCode == 'ar';

  bool get _showTranslation =>
      _translation.isNotEmpty && (_withTranslation ?? !_arabicUi);

  String get _chapter => _arabicUi || widget.titleEn.trim().isEmpty
      ? widget.title
      : widget.titleEn;

  /// The image drops repeat-count notes («(ثلاث مرات)», "(three times)")
  /// only where the ×N medallion says the same; shared and copied text keep
  /// them.
  AthkarShareContent get _content => athkarImageContent(
    chapter: _chapter,
    arabic: widget.dhikr.arabicText ?? '',
    translation: _translation,
    showTranslation: _showTranslation,
    repeat: widget.dhikr.repeat ?? 1,
  );

  String _text({required bool showRepeat}) {
    final l10n = AppLocalizations.of(context)!;
    final original = [widget.dhikr.arabicText ?? '', if (_showTranslation) _translation];
    // The image can replace a trailing note with a badge. Text keeps the
    // note and only needs a generated count if no visible note replaced it.
    final decision = AthkarCountNotes.decide(
      original,
      repeat: widget.dhikr.repeat ?? 1,
    );
    return [
      ...original,
      if (showRepeat && listEquals(original, decision.texts))
        context.hudaFormat.localize(
          l10n.athkarShareRepeatCount(widget.dhikr.repeat ?? 0),
        ),
      l10n.shareDownload,
    ].join('\n\n');
  }

  void _shareText(String text) {
    final size = MediaQuery.sizeOf(context);
    SharePlus.instance.share(
      ShareParams(
        text: text,
        sharePositionOrigin: Rect.fromCenter(
          center: Offset(size.width / 2, size.height / 2),
          width: 1,
          height: 1,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final toggle = _translation.isEmpty
        ? null
        : ShareToggle(
            label: l10n.translation,
            icon: Icons.translate_rounded,
            value: _showTranslation,
            onChanged: (value) => setState(() => _withTranslation = value),
          );
    final content = _content;
    final text = _text(showRepeat: content.showRepeat);
    return HudaShareSheetBody(
      captureContext: widget.screenContext,
      content: content,
      style: ShareCatalogue.fallback(ShareContentKind.athkar),
      catalogue: true,
      fileName: 'athkar_${widget.index}',
      imageText: '$_chapter\n\n${l10n.shareDownload}',
      previewLabel: l10n.shareDhikr,
      toggle: toggle,
      onShareText: () => _shareText(text),
      onCopyText: () => Clipboard.setData(ClipboardData(text: text)),
    );
  }
}
