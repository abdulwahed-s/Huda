import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/hadith/hadith_refs.dart';
import 'package:huda/presentation/widgets/hadith_details/hadith_share_card.dart';
import 'package:huda/presentation/widgets/hadith_details/hadith_text.dart';
import 'package:huda/presentation/widgets/share/huda_share_sheet.dart';
import 'package:huda/presentation/widgets/share/share_style.dart';
import 'package:huda/presentation/widgets/share/styles/catalogue.dart';
import 'package:huda/presentation/widgets/share/shared_text.dart';
import 'package:share_plus/share_plus.dart';

final _marks = RegExp('[\u064B-\u065F\u0670\u06D6-\u06ED\u0640]');
final _transmission = RegExp(
  r'(?:^|\s)(?:قال\s+(?:رسول الله|النبي)(?:\s*(?:ﷺ|صلى الله عليه وسلم))?|يقول)\s*[:،]?\s*$',
);

int _narrationStart(HadithEntry entry) {
  if (!entry.unmarkedChain) return 0;
  var offset = 0;
  for (final run in entry.arabic) {
    if (run.matn) return offset;
    offset += run.text.length;
  }
  final text = entry.arabicText;
  final quote = text.indexOf('«');
  if (quote < 1 || text.indexOf('»', quote) < 0) return 0;
  final prefix = text.substring(0, quote).replaceAll(_marks, '');
  return _transmission.hasMatch(prefix) ? quote : 0;
}

/// Only a source boundary or a clear transmission ending can make text
/// eligible for the quieter, Arabic-only chain.
Iterable<ShareText> hadithImageArabic(
  HadithEntry entry, {
  required bool arabicUi,
}) sync* {
  final chain = hadithShareRuns(entry.isnad);
  var body = hadithShareRuns(entry.arabic);
  final start = _narrationStart(entry);
  if (start > 0) {
    final narration = <ShareTextRun>[];
    var offset = 0;
    for (final run in body) {
      final cut = (start - offset).clamp(0, run.text.length);
      if (cut > 0) {
        chain.add(ShareTextRun(run.text.substring(0, cut), run.marks));
      }
      if (cut < run.text.length) {
        narration.add(ShareTextRun(run.text.substring(cut), run.marks));
      }
      offset += run.text.length;
    }
    body = narration;
  }
  if (arabicUi && chain.isNotEmpty) {
    yield ShareText(ShareTextKind.hadith, '', runs: chain, quiet: true);
  }
  if (body.isNotEmpty) {
    yield ShareText(ShareTextKind.hadith, '', runs: body);
  }
}

// Quoted headings need wrapping and the same minimum as the narration.
// Older records sometimes have only the introductory formula or braces.
ShareText? hadithSacredHeading(HadithEntry entry, bool arabicUi, String? title) {
  if (title == null) return null;
  final runs = entry.babRuns(arabicUi: arabicUi);
  if (!runs.any((r) => r.quran) &&
      !RegExp(r'قول الله|قوله تعالى|[﴿{]').hasMatch(title.replaceAll(_marks, ''))) {
    return null;
  }
  return ShareText(
    ShareTextKind.hadith,
    title,
    runs: runs.isEmpty ? null : hadithShareRuns(runs),
    keepWithNext: true,
  );
}

Future<void> shareHadith(
  BuildContext context, {
  required HadithEntry entry,
  required HadithCollectionRef collection,
  required HadithBookRef book,
}) {
  final l10n = AppLocalizations.of(context)!;
  return showQuickShareSheet(
    context: context,
    title: l10n.hadithShare,
    builder: (_) => HadithShareSheet(
      screenContext: context,
      entry: entry,
      collection: collection,
      book: book,
    ),
  );
}

class HadithShareSheet extends StatefulWidget {
  const HadithShareSheet({
    super.key,
    required this.screenContext,
    required this.entry,
    required this.collection,
    required this.book,
  });

  final BuildContext screenContext;
  final HadithEntry entry;
  final HadithCollectionRef collection;
  final HadithBookRef book;

  @override
  State<HadithShareSheet> createState() => _HadithShareSheetState();
}

class _HadithShareSheetState extends State<HadithShareSheet> {
  bool? _withTranslation;

  HadithEntry get _entry => widget.entry;

  bool get _arabicUi => Localizations.localeOf(context).languageCode == 'ar';

  bool get _canChoose =>
      _entry.arabic.isNotEmpty && _entry.translation.isNotEmpty;

  bool get _showTranslation => _entry.arabic.isEmpty
      ? true
      : _canChoose && (_withTranslation ?? !_arabicUi);

  String? get _rubric =>
      _entry.bab(arabicUi: _arabicUi) ??
      (widget.book.title.isEmpty ? null : widget.book.title);

  HadithShareContent _content(ShareText? heading) => HadithShareContent(
    collection: widget.collection.title,
    collectionArabic: widget.collection.arabicTitle,
    number: _entry.number,
    rubric: heading == null ? _rubric : null,
    narrators: _entry.narrators,
    grade: _entry.grade,
    gradedBy: _entry.gradedBy,
    texts: [
      ?heading,
      ...hadithImageArabic(_entry, arabicUi: _arabicUi),
      if (_showTranslation && _entry.translation.isNotEmpty)
        ShareText(
          ShareTextKind.translation,
          '',
          runs: hadithShareRuns(_entry.translation),
        ),
    ],
  );

  String get _citation {
    final collection = widget.collection;
    final title = _arabicUi && (collection.arabicTitle?.trim().isNotEmpty ?? false)
        ? collection.arabicTitle! : collection.title;
    return [
      title.trim(),
      sharedReference(context.hudaFormat, _entry.number.trim()),
    ].where((s) => s.isNotEmpty).join(' ');
  }

  String get _text {
    final l10n = AppLocalizations.of(context)!;
    final grade = _entry.grade?.trim();
    final grader = hadithGraderName(_entry.gradedBy, arabic: _arabicUi);
    final arabic = hadithImageArabic(_entry, arabicUi: _arabicUi)
        .map((t) => t.text)
        .join(_entry.isnad.isEmpty ? '' : ' ')
        .trim();
    final citation = _citation;
    final grading = [
      if (grade != null && grade.isNotEmpty) hadithGradeLabel(l10n, grade),
      if (grader != null && grader.isNotEmpty) grader,
    ].join(_arabicUi ? '، ' : ', ');
    return [
      ?_rubric,
      if (arabic.isNotEmpty) arabic,
      if (_showTranslation && _entry.translationText.isNotEmpty)
        _entry.translationText,
      if (citation.isNotEmpty || grading.isNotEmpty)
        [if (citation.isNotEmpty) citation, if (grading.isNotEmpty) grading]
            .join(' · '),
      l10n.shareDownload,
    ].join('\n\n');
  }

  String get _fileName => 'hadith_${widget.collection.slug}_${_entry.number}'
      .replaceAll(RegExp(r'[^A-Za-z0-9_]'), '_');

  void _shareText() {
    final size = MediaQuery.sizeOf(context);
    SharePlus.instance.share(
      ShareParams(
        text: _text,
        subject: _citation,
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
    return HudaShareSheetBody(
      captureContext: widget.screenContext,
      content: _content(hadithSacredHeading(_entry, _arabicUi, _rubric)),
      style: ShareCatalogue.fallback(ShareContentKind.hadith),
      catalogue: true,
      fileName: _fileName,
      imageText: '$_citation\n\n${l10n.shareDownload}',
      imageSubject: _citation,
      previewLabel: l10n.hadithShare,
      toggle: !_canChoose
          ? null
          : ShareToggle(
              label: l10n.translation,
              icon: Icons.translate_rounded,
              value: _showTranslation,
              onChanged: (value) => setState(() => _withTranslation = value),
            ),
      onShareText: _shareText,
      onCopyText: () => Clipboard.setData(ClipboardData(text: _text)),
    );
  }
}
