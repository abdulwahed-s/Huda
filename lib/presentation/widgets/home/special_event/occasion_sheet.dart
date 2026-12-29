import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/data/models/cards/card_wording.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/cards/card_editor.dart';
import 'package:huda/presentation/widgets/cards/cards_identity.dart';
import 'package:huda/presentation/widgets/cards/cards_screen.dart';
import 'package:huda/presentation/widgets/design/huda_sheet.dart';
import '../home_event_scene.dart';
import 'event_ambient.dart';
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
    await showHudaSheet<void>(
      context: context,
      title: day.title(AppLocalizations.of(context)!),
      expand: true,
      maxDialogWidth: 680,
      backdrop: (sheet, frame) => _SceneBackdrop(day: day, child: frame),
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

/// The head's measured height, from the body to the scene behind it.
class _SceneScope extends InheritedWidget {
  const _SceneScope({required this.head, required super.child});
  final ValueNotifier<double> head;
  static ValueNotifier<double>? of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_SceneScope>()?.head;
  @override
  bool updateShouldNotify(_SceneScope oldWidget) => head != oldWidget.head;
}

/// Paints the occasion's scene behind the sheet's head (the handle, the
/// title and the wish), then the page under it. The scene arrives as the
/// sheet opens and keeps its calm light, like Home.
class _SceneBackdrop extends StatefulWidget {
  const _SceneBackdrop({required this.day, required this.child});
  final HomeOccasion day;
  final Widget child;
  @override
  State<_SceneBackdrop> createState() => _SceneBackdropState();
}

class _SceneBackdropState extends State<_SceneBackdrop>
    with TickerProviderStateMixin, EventAmbientLoop {
  final head = ValueNotifier<double>(0);
  late final arrival = AnimationController(vsync: this);
  bool started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    started = true;
    final motion = context.tokens.motion;
    final duration = motion.of(context, motion.long * 3);
    if (duration == Duration.zero) {
      arrival.value = 1;
      startAmbient();
    } else {
      arrival.duration = duration;
      arrival.forward(from: .25).whenCompleteOrCancel(() {
        if (mounted) startAmbient();
      });
    }
  }

  @override
  void dispose() {
    head.dispose();
    arrival.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tk = context.tokens;
    final scheme = Theme.of(context).colorScheme;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    // A tall sheet on a phone has the handle above the head.
    final handle = ModalRoute.of(context) is DialogRoute
        ? 0.0
        : kMinInteractiveDimension;
    final tight = _tight(context);
    return Stack(
      children: [
        Positioned.fill(child: ColoredBox(color: scheme.surface)),
        ValueListenableBuilder<double>(
          valueListenable: head,
          builder: (context, height, _) => Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: handle + height,
            child: RepaintBoundary(
              child: LayoutBuilder(
                builder: (context, box) {
                  final w = box.maxWidth, h = box.maxHeight;
                  // Where the scene puts its art (see the painter's tide).
                  final size = math.min(w * .41, h * .97);
                  final art = tight
                      ? Offset(.5, 58 / math.max(h, 1))
                      : Offset(rtl ? size * .59 / w : 1 - size * .59 / w, .46);
                  return AnimatedBuilder(
                    animation: arrival,
                    builder: (context, _) => CustomPaint(
                      size: Size(w, h),
                      painter: HomeEventScenePainter(
                        context,
                        widget.day,
                        arrival.value,
                        header: true,
                        artY: tight ? 58.0 : null,
                      ),
                      foregroundPainter: EventAmbientPainter(
                        enter: arrival,
                        loop: ambient,
                        gilt: tk.gilt,
                        light: tk.onChrome,
                        art: art,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        HudaSheetInk(
          color: tk.onChrome,
          child: _SceneScope(head: head, child: widget.child),
        ),
      ],
    );
  }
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
  final headKey = GlobalKey();
  late final cards = day.choices;

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  /// Tells the scene how tall the head is, after each layout.
  void measure() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final box = headKey.currentContext?.findRenderObject();
      final notifier = _SceneScope.of(context);
      if (box is RenderBox && box.hasSize && notifier != null) {
        notifier.value = box.size.height;
      }
    });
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
    measure();

    final head = LayoutBuilder(
      builder: (c, b) => Padding(
        key: headKey,
        padding: EdgeInsetsDirectional.fromSTEB(
          s.lg,
          tight ? 118.0 : (dialog ? s.md : 0),
          tight ? s.lg : b.maxWidth * .384,
          tight ? s.lg : s.xl,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: tight ? 0 : 118),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.end,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        day.title(l),
                        style: type.headlineMedium!.copyWith(
                          fontWeight: FontWeight.bold,
                          height: 1.25,
                          color: tk.onChrome,
                        ),
                      ),
                    ),
                  ),
                  if (dialog)
                    IconButton(
                      tooltip: MaterialLocalizations.of(c).closeButtonTooltip,
                      color: tk.onChrome,
                      onPressed: () => Navigator.maybePop(c),
                      icon: const Icon(Icons.close_rounded),
                    ),
                ],
              ),
              SizedBox(height: s.xxs),
              Text(
                day.wish(l),
                style: type.bodyLarge!.copyWith(
                  height: 1.32,
                  color: tk.onChromeMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    Widget reading(OccasionReading r) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          r.text,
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
      padding: EdgeInsets.fromLTRB(pad, s.xl, pad, s.xl),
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
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        head,
        Expanded(child: body),
        ?send,
      ],
    );
  }
}
