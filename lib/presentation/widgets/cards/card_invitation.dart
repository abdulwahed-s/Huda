import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:hijri_plus/hijri_plus.dart' show HijriDate;
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/data/models/cards/card_window.dart';
import 'package:huda/l10n/app_localizations.dart';
import '../design/huda_sheet.dart';
import '../design/huda_surfaces.dart';
import '../hijri_calendar/islamic_calendar_event.dart';
import 'card_editor.dart';
import 'card_print.dart';
import 'card_timing.dart';

/// Opens the day's card; several, or a day that asks for a choice, are
/// picked from their pictures first.
void _open(BuildContext context, List<String> ids, {bool choose = false}) {
  if (ids.length == 1 && !choose) {
    openCard(context, ids.first);
    return;
  }
  final l = AppLocalizations.of(context)!;
  showHudaSheet<String>(
    context: context,
    title: choose ? l.ramadan : l.cardsTitle,
    maxDialogWidth: ids.length > 2 ? 640 : 480,
    builder: (sheet) => _Choices(ids: ids, onPick: (id) => Navigator.of(sheet).pop(id)),
  ).then((choice) {
    if (context.mounted && choice != null) openCard(context, choice);
  });
}

List<String> calendarCards(HijriDate date) {
  final keys = IslamicCalendarEvents.forDate(
    date,
  ).map((e) => e.eventKey).toSet();
  for (final event in const [
    'day_of_arafah',
    'eid_al_fitr',
    'eid_al_adha',
    'ashura',
    'last_ten_ramadan',
    'first_ten_dhul_hijjah',
    'ramadan',
  ]) {
    if (keys.contains(event)) return occasionCards(event, day: date.day);
  }
  return const [];
}

class RamadanCardEntry extends StatelessWidget {
  const RamadanCardEntry({super.key, required this.clock, required this.day});
  final DateTime Function() clock;
  final int day;
  @override
  Widget build(BuildContext context) => CardTiming(
    clock: clock,
    builder: (_, active) {
      final window = active?.where((w) => w.matches('ramadan')).firstOrNull;
      final fallback = active == null ? day : 0;
      return CardEntry(
        ids: window?.cards ?? occasionCards('ramadan', day: fallback),
        choose: window?.choose ??
            (fallback == 0 || fallback > 3 && fallback < 21),
      );
    },
  );
}

/// The day's card on the calendar and the Ramadan page: words first, the
/// card on its envelope at the end, standing a little out of the row.
class CardEntry extends StatelessWidget {
  const CardEntry({super.key, required this.ids, this.choose = false});
  final List<String> ids;
  final bool choose;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final th = Theme.of(context);
    final l = AppLocalizations.of(context)!;
    final title = choose ? l.ramadan : cardPresentation(l, ids.first).$1;
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= 480;
      final cw = wide ? 88.0 : 78.0;
      const up = 14.0;
      final room = CardOnEnvelope.room(cw);
      // A day with several cards shows them, side by side, as many as fit.
      final shown = ids.take(box.maxWidth >= 680 ? 3 : box.maxWidth >= 520 ? 2 : 1).toList();
      final small = cw * .84;
      final artWidth = room.width + (shown.length - 1) * (small + t.space.xs);
      final art = SizedBox(
        width: artWidth,
        height: room.height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            for (final id in shown.skip(1)) ...[
              Padding(padding: const EdgeInsets.only(top: up), child: CardPrint(id, width: small)),
              SizedBox(width: t.space.xs),
            ],
            CardOnEnvelope(shown.first, width: cw),
          ],
        ),
      );
      final large = MediaQuery.textScalerOf(context).scale(16) > 22;
      final make = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: Text(l.cardsMake, style: th.textTheme.titleLarge)),
          SizedBox(width: t.space.xs),
          Icon(Icons.arrow_forward_rounded, size: 20, color: th.colorScheme.onSurfaceVariant),
        ],
      );
      return Padding(
        padding: EdgeInsets.only(top: t.space.md + up),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            HudaCard(
              key: const ValueKey('cards-entry'),
              padding: large
                  ? EdgeInsetsDirectional.fromSTEB(t.space.lg, t.space.sm, t.space.md, t.space.md)
                  : EdgeInsetsDirectional.fromSTEB(t.space.lg, t.space.sm, artWidth + t.space.md + t.space.sm, t.space.sm),
              onTap: () => _open(context, ids, choose: choose),
              child: large ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(minHeight: room.height - up),
                    child: Padding(
                      padding: EdgeInsetsDirectional.only(end: artWidth + t.space.sm),
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        heightFactor: 1,
                        child: Text(title, style: th.textTheme.bodyMedium?.copyWith(color: th.colorScheme.onSurfaceVariant)),
                      ),
                    ),
                  ),
                  SizedBox(height: t.space.xs),
                  make,
                ],
              ) : ConstrainedBox(
                constraints: BoxConstraints(minHeight: room.height - up - t.space.sm * 2 + 10, minWidth: double.infinity),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: th.textTheme.bodyMedium?.copyWith(color: th.colorScheme.onSurfaceVariant)),
                    SizedBox(height: t.space.xxs),
                    make,
                  ],
                ),
              ),
            ),
            PositionedDirectional(end: t.space.md, top: -up, child: IgnorePointer(child: ExcludeSemantics(child: art))),
          ],
        ),
      );
    });
  }
}

/// Several cards for one day, as pictures.
class _Choices extends StatelessWidget {
  const _Choices({required this.ids, required this.onPick});
  final List<String> ids;
  final ValueChanged<String> onPick;
  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return LayoutBuilder(builder: (context, box) {
      final large = MediaQuery.textScalerOf(context).scale(16) > 22;
      final n = large ? math.min(ids.length, 2) : ids.length == 4 && box.maxWidth < 480 ? 2 : math.min(ids.length, 4);
      final w = (box.maxWidth - t.space.sm * (n - 1)) / n;
      return Padding(
        padding: EdgeInsets.only(top: t.space.xs),
        child: Wrap(
          spacing: t.space.sm,
          runSpacing: t.space.md,
          children: [
            for (final id in ids)
              KeyedSubtree(
                key: ValueKey('choose-$id'),
                child: CardTile(id: id, width: w - .01, onOpen: (id, {wording}) => onPick(id)),
              ),
          ],
        ),
      );
    });
  }
}
