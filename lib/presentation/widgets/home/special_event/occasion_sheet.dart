import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/core/quran/quran_display.dart';
import 'package:huda/data/models/cards/card_wording.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/cards/card_editor.dart';
import 'package:huda/presentation/widgets/cards/cards_identity.dart';
import 'package:huda/presentation/widgets/cards/cards_screen.dart';
import 'package:huda/presentation/widgets/design/huda_sheet.dart';
import '../home_event_scene.dart' show dim;
import 'day/day_band.dart';
import 'day/day_metrics.dart';
import 'day/day_rule.dart';
import 'day/day_stage.dart';
import 'home_occasion.dart';

final _openSheets = <NavigatorState>{};

/// Opens today's occasion: [make] goes straight to the card (the best one
/// for the hour, one tap from send); otherwise the occasion's own sheet,
/// with its scene, the day's reading and a way to send a card.
Future<void> showHomeEventSheet(
  BuildContext context,
  HomeOccasion day, {
  bool make = false,
}) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  if (!_openSheets.add(navigator)) return;
  try {
    if (make && day.choices.isNotEmpty) {
      await openOccasionCard(context, day);
      return;
    }
    final at = HomeDayStage.read(context)?.clock.value ?? 5;
    await showHudaSheet<void>(
      context: context,
      title: day.title(AppLocalizations.of(context)!),
      expand: true,
      hug: true,
      maxDialogWidth: 680,
      backdrop: (sheet, frame) => _DayBackdrop(day: day, at: at, child: frame),
      builder: (sheet) =>
          HomeEventSheetBody(day, onSend: () => openOccasionCard(context, day)),
    );
  } finally {
    _openSheets.remove(navigator);
  }
}

/// The day's cards as one card to send. Days that ask for a deliberate
/// choice (Ramadan's middle days) light the Wording chip.
Future<void> openOccasionCard(BuildContext context, HomeOccasion day) {
  final l = AppLocalizations.of(context)!;
  return openCardSheet(
    context,
    day.choices,
    title: day.title(l),
    choose: day.window.choose,
    label: (w) => occasionWordLabel(l, w),
  );
}

/// A short name for each of a day's wordings.
String occasionWordLabel(AppLocalizations l, CardWording w) => switch (w.id) {
  '03' => l.occasionWord03,
  '03b' => l.occasionWord03b,
  '04' => l.occasionWord04,
  '04b' => l.occasionWord04b,
  '04c' => l.occasionWord04c,
  '05' => l.occasionWord05,
  '05b' => l.occasionWord05b,
  '05c' => l.occasionWord05c,
  '06' => l.occasionWord06,
  '06b' => l.occasionWord06b,
  '06c' => l.occasionWord06c,
  '08' => l.occasionWord08,
  '08b' => l.occasionWord08b,
  '09' => l.occasionWord09,
  '09b' => l.occasionWord09b,
  '10' => l.occasionWord10,
  '10b' => l.occasionWord10b,
  '13' => l.occasionWord13,
  '13b' => l.occasionWord13b,
  '13c' => l.occasionWord13c,
  '16' => l.occasionWord16,
  '16b' => l.occasionWord16b,
  '17' => l.occasionWord17,
  '17b' => l.occasionWord17b,
  '17c' => l.occasionWord17c,
  '11b' || '12b' => l.occasionWordEid,
  '11' || '12' => l.occasionWordAccept,
  _ => cardPresentation(l, w.cardId).$1,
};

DayMetrics _headOf(BuildContext context, HomeOccasion day, double width) =>
    DayMetrics.of(
      context,
      day,
      DayPlace.sheet,
      width: width,
      // Under the handle; a dialog has its close button up there.
      band: ModalRoute.of(context) is DialogRoute
          ? 26
          : kMinInteractiveDimension + 2,
      inset: context.tokens.space.xl,
    );

/// The day itself behind the sheet's head, still moving, then the page.
class _DayBackdrop extends StatelessWidget {
  const _DayBackdrop({
    required this.day,
    required this.at,
    required this.child,
  });
  final HomeOccasion day;

  /// The moment Home's own view was at.
  final double at;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.passthrough,
    children: [
      Positioned.fill(
        child: ColoredBox(color: Theme.of(context).colorScheme.surface),
      ),
      Positioned(
        top: 0,
        left: 0,
        right: 0,
        child: LayoutBuilder(
          builder: (context, box) => HomeDayHead(
            day: day,
            at: at,
            metrics: _headOf(context, day, box.maxWidth),
          ),
        ),
      ),
      HudaSheetInk(color: context.tokens.onChrome, child: child),
    ],
  );
}

bool _tight(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(1) > 1.35 ||
    MediaQuery.sizeOf(context).width < 360;

/// The occasion's sheet: the head on its scene (title, wish), the day's
/// reading scrolling under it, and one lit action, send a card.
class HomeEventSheetBody extends StatefulWidget {
  const HomeEventSheetBody(this.day, {super.key, required this.onSend});
  final HomeOccasion day;
  final VoidCallback onSend;
  @override
  State<HomeEventSheetBody> createState() => _ReadingState();
}

class _ReadingState extends State<HomeEventSheetBody> with CardPrintPreview {
  HomeOccasion get day => widget.day;
  final scroll = ScrollController();
  late final cards = day.choices;

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final tk = c.tokens, s = tk.space;
    final l = AppLocalizations.of(c)!;
    final scheme = Theme.of(c).colorScheme;
    final type = Theme.of(c).textTheme;
    final tight = _tight(c);
    final pad = tight ? s.md : s.xl;
    final dialog = ModalRoute.of(c) is DialogRoute;
    // The greeting is painted with the view behind; here is its room, and
    // what screen readers say.
    final head = LayoutBuilder(
      builder: (c, b) {
        final m = _headOf(c, day, b.maxWidth);
        return SizedBox(
          height: m.band + m.extra - (dialog ? 0 : kMinInteractiveDimension),
          child: Stack(
            children: [
              Positioned.fill(
                child: Semantics(
                  header: true,
                  headingLevel: 1,
                  label: '${m.title}\n${m.wish}',
                ),
              ),
              if (dialog)
                PositionedDirectional(
                  top: s.xs,
                  end: s.xs,
                  child: IconButton(
                    tooltip: MaterialLocalizations.of(c).closeButtonTooltip,
                    color: tk.onChrome,
                    // Lanterns and flags hang here on some days.
                    style: IconButton.styleFrom(
                      backgroundColor: tk.chrome.withValues(alpha: .62),
                    ),
                    onPressed: () => Navigator.maybePop(c),
                    icon: Icon(
                      Icons.close_rounded,
                      semanticLabel: MaterialLocalizations.of(
                        c,
                      ).closeButtonTooltip,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );

    Widget reading(OccasionReading r) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          r.verse ? quranDisplay(r.text, c.type.ayah.fontFamily) : r.text,
          locale: const Locale('ar'),
          textDirection: TextDirection.rtl,
          textAlign: TextAlign.center,
          style: (r.verse ? c.type.ayah : c.type.hadith).copyWith(
            fontSize: r.verse ? 25 : 24,
            height: 1.81,
          ),
        ),
        if (r.meaning case final meaning?) ...[
          SizedBox(height: s.xs),
          Text(
            meaning,
            textAlign: TextAlign.center,
            style: type.bodyLarge!.copyWith(height: 1.46),
          ),
        ],
        SizedBox(height: s.xs),
        Text(
          r.source,
          textAlign: TextAlign.center,
          style: type.labelLarge!.copyWith(color: tk.ornament, height: 1.42),
        ),
      ],
    );

    Widget ornament() => Row(
      children: [
        for (int i = 0; i < 2; i++) ...[
          if (i == 1)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: s.sm),
              child: Transform.rotate(
                angle: math.pi / 4,
                child: Container(width: 6, height: 6, color: tk.ornament),
              ),
            ),
          Expanded(child: Divider(height: 1, color: dim(tk.ornament, .34))),
        ],
      ],
    );

    final body = SingleChildScrollView(
      key: const PageStorageKey('occasion-reading'),
      controller: scroll,
      padding: EdgeInsets.fromLTRB(pad, s.xl + 18, pad, s.xl),
      child: SelectionArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final r in day.readings(c)) ...[
              reading(r),
              SizedBox(height: s.lg),
            ],
            ornament(),
            SizedBox(height: s.md),
            Text(
              day.guidance(c),
              style: type.bodyLarge!.copyWith(
                height: 1.46,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );

    // The day's cards fanned beside the action: what send will open.
    Widget fan() {
      final shown = [
        for (final id in {for (final w in cards) w.cardId}) id,
      ].take(2).toList();
      const height = 58.0;
      return ExcludeSemantics(
        child: SizedBox(
          width: height * (shown.length > 1 ? 1.08 : .8),
          height: height,
          child: Stack(
            children: [
              for (final (i, id) in shown.reversed.indexed)
                PositionedDirectional(
                  start: i == shown.length - 1 ? 0 : height * .26,
                  top: 0,
                  child: Transform.rotate(
                    angle: i == shown.length - 1 ? -.07 : .13,
                    child: cardPreview(id, height * .94),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    final send = cards.isEmpty
        ? null
        : DecoratedBox(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: dim(tk.ornament, .32))),
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                pad,
                s.sm,
                pad,
                s.sm + MediaQuery.paddingOf(c).bottom,
              ),
              child: Row(
                children: [
                  fan(),
                  SizedBox(width: s.sm),
                  Expanded(
                    child: FilledButton.icon(
                      key: const ValueKey('gift'),
                      onPressed: widget.onSend,
                      icon: CustomPaint(
                        size: const Size.square(22),
                        painter: Envelope.ink(tk.gilt),
                      ),
                      label: Text(l.occasionSend),
                    ),
                  ),
                ],
              ),
            ),
          );

    return Column(
      key: const ValueKey('special-event-dialog'),
      mainAxisSize: dialog ? MainAxisSize.min : MainAxisSize.max,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        head,
        Flexible(
          // A dialog is only as tall as the day's reading.
          fit: dialog ? FlexFit.loose : FlexFit.tight,
          child: ClipPath(clipper: const UnderDayFoot(), child: body),
        ),
        ?send,
      ],
    );
  }
}
