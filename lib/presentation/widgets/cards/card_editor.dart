import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:huda/core/services/share_font_service.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/data/models/cards/card_wording.dart';
import 'package:huda/data/models/cards/sent_cards.dart';
import 'package:huda/l10n/app_localizations.dart';
import '../design/huda_motion.dart';
import '../share/huda_share_sheet.dart';
import '../share/share_style.dart';
import '../share/shared_text.dart';
import '../share/styles/palette.dart';
import '../share/styles/print_style.dart';
import '../share/video/cards/card_catalog.dart';
import '../share/video/ui/video_job_view.dart';
import '../share/video/ui/video_maker.dart';
import '../share/video/ui/video_studio.dart';

(String, PrintStyle) cardPresentation(AppLocalizations l, String id) {
  final (title, design, mood) = switch (id) {
    '01' => (l.cardsTitle01, Design.sprigs, 0),
    '02' => (l.cardsTitle02, Design.tiles, 0),
    '03' => (l.cardsTitle03, Design.dome, 2),
    '04' => (l.cardsTitle04, Design.mashrabiya, 0),
    '05' => (l.cardsTitle05, Design.dome, 1),
    '06' => (l.cardsTitle06, Design.sprigs, 2),
    '07' => (l.cardsTitle07, Design.mashrabiya, 1),
    '08' => (l.cardsTitle08, Design.tiles, 1),
    '09' => (l.cardsTitle09, Design.plaster, 0),
    '10' => (l.cardsTitle10, Design.garland, 3),
    '11' => (l.cardsTitle11, Design.iznik, 0),
    '12' => (l.cardsTitle12, Design.ebru, 3),
    '13' => (l.cardsTitle13, Design.mashrabiya, 2),
    '14' => (l.cardsTitle14, Design.ebru, 1),
    '15' => (l.cardsTitle15, Design.tiles, 0),
    '16' => (l.cardsTitle16, Design.ebru, 2),
    '17' => (l.cardsTitle17, Design.plaster, 1),
    '18' => (l.cardsTitle18, Design.ebru, 0),
    '19' => (l.cardsTitle19, Design.garland, 1),
    '20' => (l.cardsTitle20, Design.iznik, 2),
    '21' => (l.cardsTitle21, Design.sprigs, 0),
    '22' => (l.cardsTitle22, Design.tiles, 2),
    '23' => (l.cardsTitle23, Design.dome, 1),
    '24' => (l.cardsTitle24, Design.sprigs, 2),
    '25' => (l.cardsTitle25, Design.iznik, 1),
    '26' => (l.cardsTitle26, Design.garland, 0),
    '27' => (l.cardsTitle27, Design.plaster, 1),
    '28' => (l.cardsTitle28, Design.iznik, 2),
    '29' => (l.cardsTitle29, Design.ebru, 2),
    '30' => (l.cardsTitle30, Design.sprigs, 0),
    '31' => (l.cardsTitle31, Design.tiles, 2),
    '32' => (l.cardsTitle32, Design.garland, 1),
    '33' => (l.cardsTitle33, Design.mashrabiya, 0),
    '34' => (l.cardsTitle34, Design.dome, 2),
    '35' => (l.cardsTitle35, Design.iznik, 0),
    '36' => (l.cardsTitle36, Design.ebru, 3),
    '37' => (l.cardsTitle37, Design.garland, 2),
    '38' => (l.cardsTitle38, Design.sprigs, 1),
    '39' => (l.cardsTitle39, Design.mashrabiya, 1),
    '40' => (l.cardsTitle40, Design.plaster, 0),
    '41' => (l.cardsTitle41, Design.iznik, 0),
    '42' => (l.cardsTitle42, Design.tiles, 1),
    '43' => (l.cardsTitle43, Design.ebru, 0),
    '44' => (l.cardsTitle44, Design.paper, 5),
    '45' => (l.cardsTitle45, Design.iznik, 5),
    '46' => (l.cardsTitle46, Design.dome, 2),
    '47' => (l.cardsTitle47, Design.sadu, 1),
    '48' => (l.cardsTitle48, Design.letter, 4),
    '49' => (l.cardsTitle49, Design.garland, 5),
    '50' => (l.cardsTitle50, Design.ebru, 1),
    '51' => (l.cardsTitle51, Design.sprigs, 3),
    '52' => (l.cardsTitle52, Design.asiri, 3),
    '53' => (l.cardsTitle53, Design.dome, 6),
    '54' => (l.cardsTitle54, Design.iznik, 4),
    '55' => (l.cardsTitle55, Design.letter, 5),
    '56' => (l.cardsTitle56, Design.paper, 1),
    '57' => (l.cardsTitle57, Design.sprigs, 6),
    '58' => (l.cardsTitle58, Design.plaster, 1),
    '59' => (l.cardsTitle59, Design.tiles, 3),
    '60' => (l.cardsTitle60, Design.mashrabiya, 3),
    '61' => (l.cardsTitle61, Design.khayamiya, 5),
    '62' => (l.cardsTitle62, Design.garland, 6),
    '63' => (l.cardsTitle63, Design.letter, 7),
    '64' => (l.cardsTitle64, Design.iznik, 2),
    '65' => (l.cardsTitle65, Design.paper, 7),
    '66' => (l.cardsTitle66, Design.paper, 4),
    '67' => (l.cardsTitle67, Design.mashrabiya, 5),
    '68' => (l.cardsTitle68, Design.ebru, 6),
    '69' => (l.cardsTitle69, Design.sprigs, 5),
    '70' => (l.cardsTitle70, Design.sadu, 4),
    '71' => (l.cardsTitle71, Design.dome, 0),
    '72' => (l.cardsTitle72, Design.mashrabiya, 6),
    '73' => (l.cardsTitle73, Design.letter, 3),
    '74' => (l.cardsTitle74, Design.iznik, 1),
    '75' => (l.cardsTitle75, Design.plaster, 5),
    '76' => (l.cardsTitle76, Design.khayamiya, 3),
    '77' => (l.cardsTitle77, Design.sadu, 5),
    '78' => (l.cardsTitle78, Design.sprigs, 1),
    '79' => (l.cardsTitle79, Design.asiri, 4),
    _ => throw ArgumentError.value(id),
  };
  return (title, PrintStyle(design, design.moods[mood]));
}

CardShareContent cardContent(BuildContext context, CardWording wording) {
  if (wording.pendingTranslation) throw ArgumentError.value(wording.id);
  final l = AppLocalizations.of(context)!;
  final lang = Localizations.localeOf(context).languageCode;
  final texts = <ShareText>[];
  for (final w in [wording, ?wording.supporting]) {
    // A card whose message is an ayah shows the ayah alone, as its video.
    final alone =
        w.kind == WordingKind.quran &&
        (cardCatalog[w.cardId]?.reciteIsWording ?? false);
    final meaning = alone ? null : w.meaning(lang);
    final sourced = w.kind != WordingKind.custom;
    texts.add(
      ShareText(
        w.kind == WordingKind.quran ? ShareTextKind.ayah : ShareTextKind.hadith,
        w.passage,
        keepWithNext: meaning == null && sourced,
      ),
    );
    if (meaning != null) {
      texts.add(
        ShareText(ShareTextKind.translation, meaning, keepWithNext: sourced),
      );
    }
    if (sourced) {
      texts.add(
        ShareText(
          ShareTextKind.label,
          sharedReference(context.hudaFormat, _tied(w.attribution(lang))),
        ),
      );
    }
  }
  return CardShareContent(
    wordingId: wording.id,
    paired: wording.supporting != null,
    title: cardPresentation(l, wording.cardId).$1,
    texts: texts,
  );
}

/// The line that says who said the words keeps its last few together, so
/// that none of them is left alone under it.
String _tied(String source) {
  final lines = source.split('\n');
  if (lines.length < 2) return source;
  final words = lines.first.split(' ');
  var end = words.removeLast();
  while (end.length < 14 && words.length > 2) {
    end = '${words.removeLast()}\u00a0$end';
  }
  return [[...words, end].join(' '), ...lines.skip(1)].join('\n');
}

String cardSharedText(CardShareContent card, AppLocalizations l) =>
    [
      card.title,
      for (final t in card.texts)
        t.kind == ShareTextKind.ayah ? sharedAyah(t.text) : t.text,
      l.shareDownload,
    ].join('\n\n');

/// Opens a card ready to send: the finished card, its quiet choices and
/// the send bar (see [showCardSheet]).
Future<void> openCard(
  BuildContext context,
  String id, {
  ShareFontService? fonts,
  String? initialWording,
}) => openCardSheet(
  context,
  CardWording.available(id),
  fonts: fonts,
  initialWording: initialWording,
);

/// Opens [options] (one card's wordings, or a day's across several cards)
/// as one card to send. [choose] lights the Wording chip, for days that
/// ask for a deliberate choice; [label] names each wording there.
Future<void> openCardSheet(
  BuildContext context,
  List<CardWording> options, {
  ShareFontService? fonts,
  String? initialWording,
  String? title,
  bool choose = false,
  String Function(CardWording)? label,
}) {
  final l = AppLocalizations.of(context)!;
  final first = options.firstWhere(
    (w) => w.id == initialWording,
    orElse: () => options.first,
  );
  final sheetTitle = title ?? cardPresentation(l, first.cardId).$1;
  return showCardSheet(
    context: context,
    title: sheetTitle,
    builder: (_) => CardEditor(
      title: sheetTitle,
      captureContext: context,
      id: first.cardId,
      options: options,
      fontService: fonts,
      initialWording: first.id,
      choose: choose,
      label: label,
    ),
  );
}

class CardEditor extends StatefulWidget {
  const CardEditor({
    super.key,
    required this.captureContext,
    required this.id,
    this.options,
    this.fontService,
    this.initialWording,
    this.choose = false,
    this.label,
    this.title,
  });

  /// The sheet's title: with it the sheet draws its own head, with the
  /// Image | Video switch (see [ShareModes]).
  final String? title;
  final String? initialWording;
  final BuildContext captureContext;
  final String id;

  /// The wordings to choose from; the card's own when null.
  final List<CardWording>? options;
  final bool choose;
  final String Function(CardWording)? label;
  final ShareFontService? fontService;
  @override
  State<CardEditor> createState() => _CardEditorState();
}

class _CardEditorState extends State<CardEditor> {
  late final options = widget.options ?? CardWording.available(widget.id);
  late CardWording selected = options.firstWhere(
    (wording) => wording.id == widget.initialWording,
    orElse: () => options.first,
  );

  /// The names as typed, the same in Image and Video.
  final _names = ValueNotifier<(String?, String?)>((null, null));

  @override
  void dispose() {
    _names.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final content = cardContent(context, selected);
    final text = cardSharedText(content, l);
    void shareText() => SharePlus.instance.share(
      ShareParams(
        text: text,
        subject: content.title,
        sharePositionOrigin: Rect.fromCenter(
          center: MediaQuery.sizeOf(context).center(Offset.zero),
          width: 1,
          height: 1,
        ),
      ),
    );
    final image = HudaShareSheetBody(
      captureContext: widget.captureContext,
      content: content,
      catalogue: true,
      style: cardPresentation(l, selected.cardId).$2,
      fontService: widget.fontService,
      fileName: 'huda-card-${selected.id}',
      imageText: text,
      previewLabel: content.title,
      studio: ShareStudio(
        wordsLabel: l.cardsWording,
        chooseFirst: widget.choose && options.length > 1,
        // One wording: nothing to choose, so no Words chip.
        words: options.length < 2
            ? null
            : CardWordings(
                options: options,
                selected: selected,
                label: widget.label,
                onSelected: (w) {
                  if (w != selected) setState(() => selected = w);
                },
              ),
      ),
      onDelivered: () => unawaited(SentCards.add(selected.id)),
      names: _names,
      onCopyText: () => Clipboard.setData(ClipboardData(text: text)),
      onShareText: shareText,
    );
    final title = widget.title;
    if (title == null) return image;
    // The card's world as a film: its wording, the names set on the
    // sheet, recited or silent.
    return ShareModes(
      title: title,
      card: true,
      image: image,
      video: canMakeVideos && cardCatalog.containsKey(selected.cardId)
          ? (context, started) => VideoStudio(
              subject: CardVideoSubject(
                wording: selected,
                title: content.title,
                from: _names.value.$1,
                to: _names.value.$2,
              ),
              names: _names,
              onShareText: shareText,
              onCopyText: () => Clipboard.setData(ClipboardData(text: text)),
              onStarted: started,
            )
          : null,
    );
  }
}

/// The card's wordings, one chosen; each shows its Arabic, meaning and
/// source.
class CardWordings extends StatelessWidget {
  const CardWordings({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
    this.label,
  });
  final List<CardWording> options;
  final CardWording selected;
  final ValueChanged<CardWording> onSelected;

  /// A short name over each wording (a day's choices across cards).
  final String Function(CardWording)? label;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final lang = Localizations.localeOf(context).languageCode;
    final choose = options.length > 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, w) in options.indexed) ...[
          if (i > 0) SizedBox(height: tokens.space.xs),
          Builder(
            builder: (context) {
              final on = w == selected;
              final radius = BorderRadius.circular(tokens.radius.md);
              return Semantics(
                selected: choose && on,
                inMutuallyExclusiveGroup: choose,
                child: Material(
                  key: ValueKey('wording-${w.id}'),
                  color: on && choose
                      ? scheme.primary.withValues(alpha: .08)
                      : scheme.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: radius,
                    side: BorderSide(
                      color: on && choose
                          ? scheme.primary
                          : scheme.outlineVariant,
                      width: on && choose
                          ? tokens.stroke.fine
                          : tokens.stroke.hairline,
                    ),
                  ),
                  child: InkWell(
                    borderRadius: radius,
                    onTap: choose
                        ? () {
                            if (!on) HudaHaptics.selection(context);
                            onSelected(w);
                            // In its own sheet, a pick shows the card again.
                            ShareChoiceSheet.done(context);
                          }
                        : null,
                    child: Padding(
                      padding: EdgeInsets.all(tokens.space.sm),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (label?.call(w) case final name?) ...[
                                  Text(name, style: theme.textTheme.titleSmall),
                                  SizedBox(height: tokens.space.xxs),
                                ],
                                Text(
                                  w.passage,
                                  locale: const Locale('ar'),
                                  textDirection: TextDirection.rtl,
                                  style: context.type.arabicLabel,
                                ),
                                if (w.meaning(lang) case final meaning?) ...[
                                  SizedBox(height: tokens.space.xxs),
                                  Text(
                                    meaning,
                                    maxLines: on ? null : 2,
                                    overflow: on ? null : TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                                SizedBox(height: tokens.space.xxs),
                                Text(
                                  sharedReference(
                                    context.hudaFormat,
                                    w.attribution(lang),
                                  ),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (choose) ...[
                            SizedBox(width: tokens.space.xs),
                            Icon(
                              on
                                  ? Icons.radio_button_checked_rounded
                                  : Icons.radio_button_unchecked_rounded,
                              color: on ? scheme.primary : scheme.outline,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ],
    );
  }
}
