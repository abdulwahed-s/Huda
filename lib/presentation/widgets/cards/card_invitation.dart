import 'package:flutter/material.dart';
import 'package:hijri_plus/hijri_plus.dart' show HijriDate;
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/data/models/cards/card_window.dart';
import 'package:huda/l10n/app_localizations.dart';
import '../design/huda_sheet.dart';
import '../hijri_calendar/islamic_calendar_event.dart';
import 'card_editor.dart';
import 'cards_identity.dart';
import 'cards_screen.dart';
import 'card_timing.dart';

void _open(BuildContext context, List<String> ids, {bool choose = false}) {
  if (ids.length == 1 && !choose) {
    openCard(context, ids.first);
    return;
  }
  // Several cards: choose one, then its card opens from this page.
  final l = AppLocalizations.of(context)!;
  showHudaSheet<String>(
    context: context,
    title: choose ? l.ramadan : l.cardsTitle,
    builder: (sheet) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final id in ids)
          ListTile(
            key: ValueKey('choose-$id'),
            title: Text(cardPresentation(l, id).$1),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.of(sheet).pop(id),
          ),
      ],
    ),
  ).then((choice) {
    if (context.mounted && choice != null) openCard(context, choice);
  });
}

class _Make extends StatelessWidget {
  const _Make();
  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CustomPaint(
          size: const Size.square(23),
          painter: Envelope.ink(t.ornament),
        ),
        const SizedBox(width: 7),
        Flexible(
          child: Text(
            AppLocalizations.of(context)!.cardsMake,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              fontSize: 19,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
      ],
    );
  }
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

class CardEntry extends StatefulWidget {
  const CardEntry({super.key, required this.ids, this.choose = false});
  final bool choose;
  final List<String> ids;
  @override
  State<CardEntry> createState() => _CardEntryState();
}

class _CardEntryState extends State<CardEntry> with CardPrintPreview {
  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final id = widget.ids.first;
    final l = AppLocalizations.of(context)!;
    final title = widget.choose ? l.ramadan : cardPresentation(l, id).$1;
    return Padding(
      padding: EdgeInsets.only(top: t.space.md),
      child: Material(
        color: t.gilt.withValues(alpha: .10),
        borderRadius: t.radius.card,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const ValueKey('cards-entry'),
          onTap: () => _open(context, widget.ids, choose: widget.choose),
          child: Padding(
            padding: EdgeInsets.all(t.space.md),
            child: Row(
              children: [
                ExcludeSemantics(child: cardPreview(id, 77)),
                const SizedBox(width: 15),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 5),
                      const _Make(),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
