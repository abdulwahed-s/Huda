import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/data/models/counseling_response_model.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/huda_ai/huda_ai_share_card.dart';
import 'package:huda/presentation/widgets/share/huda_share_sheet.dart';
import 'package:huda/presentation/widgets/share/share_style.dart';
import 'package:huda/presentation/widgets/share/shared_text.dart';
import 'package:share_plus/share_plus.dart';

Future<void> shareHudaAiAnswer(
  BuildContext context, {
  required String answer,
  String? question,
}) {
  final l10n = AppLocalizations.of(context)!;
  return _open(
    context,
    content: hudaAiAnswerContent(l10n, answer: answer, question: question),
    text: hudaAiAnswerText(l10n, answer: answer, question: question),
    fileName: 'huda_ai_answer',
  );
}

Future<void> shareHudaAiCounsel(
  BuildContext context, {
  required CounselingResponse response,
  String? feeling,
}) {
  final l10n = AppLocalizations.of(context)!;
  return _open(
    context,
    content: hudaAiCounselContent(l10n, response, feeling: feeling),
    text: hudaAiCounselText(context.hudaFormat, response),
    fileName: 'huda_ai_counsel',
  );
}

String hudaAiAnswerText(
  AppLocalizations l10n, {
  required String answer,
  String? question,
}) => [
  if (question != null && question.trim().isNotEmpty) question.trim(),
  answer.trim(),
  l10n.aiGeneratedDisclaimer,
  l10n.shareDownload,
].join('\n\n');

String hudaAiCounselText(HudaFormat format, CounselingResponse r) {
  final l10n = format.l10n;
  String section(String title, List<String> lines) {
    final body = lines.where((line) => line.trim().isNotEmpty).join('\n');
    return body.isEmpty ? '' : '◆ $title\n$body';
  }

  return [
    section(l10n.guidance, [r.counselingText.trim()]),
    section(l10n.quranicWisdom, [
      if (r.ayah.trim().isNotEmpty) sharedAyah(r.ayah),
      if (r.ayahTranslation.trim().isNotEmpty) '"${r.ayahTranslation.trim()}"',
      if (r.ayahReference.trim().isNotEmpty) '— ${sharedReference(format, r.ayahReference.trim())}',
    ]),
    section(l10n.duaa, [
      r.duaa.trim(),
      if (r.duaaTranslation.trim().isNotEmpty) '"${r.duaaTranslation.trim()}"',
    ]),
    l10n.shareDownload,
  ].where((part) => part.isNotEmpty).join('\n\n');
}

Future<void> _open(
  BuildContext context, {
  required HudaAiShareContent content,
  required String text,
  required String fileName,
}) {
  final l10n = AppLocalizations.of(context)!;
  final name = '${fileName}_${DateTime.now().millisecondsSinceEpoch}';
  return showQuickShareSheet(
    context: context,
    title: l10n.hudaAiShareAnswer,
    builder: (sheet) => HudaShareSheetBody(
      captureContext: context,
      content: content,
      style: const HudaAiShareStyle(),
      catalogue: true,
      fileName: name,
      imageText: l10n.shareDownload,
      previewLabel: l10n.hudaAiShareAnswer,
      onShareText: () {
        final size = MediaQuery.sizeOf(sheet);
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
      },
    ),
  );
}
