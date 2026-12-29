import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/core/layout/fold.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/cubit/islamic_event/islamic_event_cubit.dart';
import 'package:huda/data/models/home/home_preferences.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/cards/card_timing.dart';
import 'package:huda/presentation/widgets/home/home_actions.dart';
import 'package:huda/presentation/widgets/home/home_event_scene.dart';
import 'package:huda/presentation/widgets/home/special_event/event_ambient.dart';
import 'package:huda/presentation/widgets/home/special_event/home_occasion.dart';
import 'package:huda/presentation/widgets/home/special_event/occasion_card_button.dart';
import 'package:huda/presentation/widgets/home/special_event/occasion_sheet.dart';

export 'special_event/occasion_sheet.dart' show HomeEventSheetBody;

class HomeEventCard extends StatelessWidget {
  const HomeEventCard({
    super.key,
    this.padding = EdgeInsets.zero,
    this.theme = HomeThemeId.classic,
  });

  final EdgeInsetsGeometry padding;
  final HomeThemeId theme;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<IslamicEventCubit>().state;
    final preview = HomeSpecialEventPreview.selectedFixture;
    final event =
        preview ??
        switch (state) {
          IslamicEventActive(:final event) => event,
          _ => null,
        };
    return CardTiming(
      clock: HomeClock.now,
      builder: (context, windows) {
        final day = HomeOccasion.resolve(
          theme: theme,
          event: event,
          windows: windows,
          now: HomeClock.now(),
        );
        if (day == null) {
          return const SizedBox(
            key: ValueKey('no-active-islamic-event'),
            width: double.infinity,
          );
        }
        return Padding(
          key: ValueKey('home-event-${day.window.event}'),
          padding: padding,
          child: HomeEventBanner(key: ValueKey(day.window.key), day: day),
        );
      },
    );
  }
}

// Store only the arrival, never the visibility of the greeting. A small
// history also covers a theme change, a restart or a temporary overlap.
class _Arrivals {
  static const _key = 'home.occasion.arrivals.v1';
  static final _session = <String>{};

  static bool first(String occasion) {
    if (!_session.add(occasion)) return false;
    if (_session.length > 24) _session.remove(_session.first);
    try {
      final prefs = CacheHelper.sharedPreferences;
      final previous = prefs.getStringList(_key) ?? const <String>[];
      if (previous.contains(occasion)) return false;
      unawaited(
        prefs
            .setStringList(_key, [occasion, ...previous.take(23)])
            .catchError((Object _) => false),
      );
    } on Exception {
      // Home can still play once this session without a writable cache.
    }
    return true;
  }
}

class HomeEventBanner extends StatefulWidget {
  const HomeEventBanner({super.key, required this.day});

  final HomeOccasion day;

  @override
  State<HomeEventBanner> createState() => _HomeEventBannerState();
}

class _HomeEventBannerState extends State<HomeEventBanner>
    with TickerProviderStateMixin, EventAmbientLoop {
  late final arrival = AnimationController(
    vsync: this,
    duration: const HudaMotion().long * 3,
  );
  final opener = FocusNode(debugLabel: 'Open today');
  HomeOccasion get day => widget.day;
  bool started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (!started) {
      started = true;
      if (_Arrivals.first(day.window.key) && !reduce) {
        // After the arrival the light keeps breathing (see
        // [EventAmbientLoop] for when it pauses).
        arrival.forward().whenCompleteOrCancel(() {
          if (mounted) startAmbient();
        });
      } else {
        arrival.value = 1;
        startAmbient();
      }
    } else if (reduce && arrival.isAnimating) {
      arrival.value = 1;
    }
  }

  @override
  void dispose() {
    arrival.dispose();
    opener.dispose();
    super.dispose();
  }

  Future<void> open({bool make = false}) =>
      showHomeEventSheet(context, day, make: make);

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 600;
    final fold = FoldInfo.of(context);
    final split = fold.splitsHorizontally && day.classic;
    return LayoutBuilder(
      builder: (ctx, b) {
        final panel = split
            ? (b.maxWidth - (fold.end - fold.start)) / 2 - ctx.tokens.space.md
            : b.maxWidth;
        final width = math.min(panel, 680.0);
        return Align(
          alignment: split
              ? AlignmentDirectional.centerStart
              : Alignment.center,
          child: SizedBox(
            width: width,
            child: AnimatedBuilder(
              animation: arrival,
              builder: (c, _) => front(c, width, arrival.value, compact),
            ),
          ),
        );
      },
    );
  }

  Widget front(BuildContext c, double width, double t, bool compact) {
    final tk = c.tokens, space = tk.space, type = Theme.of(c).textTheme;
    final l = AppLocalizations.of(c)!;
    final ar = Localizations.localeOf(c).languageCode == 'ar';
    final scale = MediaQuery.textScalerOf(c).scale(1);
    final band = scale > 1.35;
    final narrow = width < 330;
    final quiet = day.gentle;
    final wide = width >= 500;
    final title = day.title(l), wish = day.wish(l);
    final side = compact ? space.md : 0.0;
    final head = compact ? (day.classic ? space.lg : space.huge) : 0.0;
    final inset = compact ? space.xs : space.lg;
    final text = Opacity(
      opacity: .68 + .32 * part(t, 0, .47),
      child: Transform.translate(
        offset: Offset(0, 5 * (1 - part(t, .01, .56))),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: band
              ? CrossAxisAlignment.center
              : CrossAxisAlignment.start,
          children: [
            Text(
              title,
              textAlign: band ? TextAlign.center : TextAlign.start,
              style: type.headlineSmall!.copyWith(
                fontSize:
                    (quiet ? 23.0 : 27.0) +
                    (ar ? 2 : 0) +
                    (wide ? 3 : 0) -
                    (narrow ? 2 : 0),
                height: 1.18,
                fontWeight: FontWeight.bold,
                color: tk.onChrome,
              ),
            ),
            SizedBox(height: space.xxs),
            Text(
              wish,
              textAlign: band ? TextAlign.center : TextAlign.start,
              style: type.bodyMedium!.copyWith(
                color: tk.onChromeMuted,
                fontSize: quiet || narrow ? 15.0 : 16.0,
                height: 1.31,
              ),
            ),
          ],
        ),
      ),
    );
    final height = quiet
        ? 96.0
        : day.eid
        ? 123.0
        : 109.0;
    final body = Container(
      alignment: band ? Alignment.center : AlignmentDirectional.centerStart,
      constraints: BoxConstraints(minHeight: height + (wide ? 16 : 0)),
      padding: EdgeInsetsDirectional.fromSTEB(
        band ? space.sm : inset,
        compact ? space.sm : space.lg,
        band ? space.sm : width * .388,
        space.sm,
      ),
      child: text,
    );
    final artHeight = quiet ? 95.0 : 119.0;
    final top = band
        ? Padding(
            padding: EdgeInsets.only(top: artHeight),
            child: body,
          )
        : body;
    final radius = BorderRadius.vertical(
      top: Radius.circular(compact ? 0 : tk.radius.xl),
    );
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          PositionedDirectional(
            top: -head,
            start: -side,
            bottom: 17,
            width: width + side * 2,
            child: RepaintBoundary(
              child: ClipRRect(
                borderRadius: radius,
                child: CustomPaint(
                  painter: HomeEventScenePainter(
                    c,
                    day,
                    t,
                    flat: !compact,
                    artY: band ? head + artHeight * .51 : null,
                  ),
                  foregroundPainter: EventAmbientPainter(
                    enter: arrival,
                    loop: ambient,
                    gilt: tk.gilt,
                    light: tk.onChrome,
                    art: band
                        ? const Offset(.5, .3)
                        : Offset(
                            Directionality.of(c) == TextDirection.rtl
                                ? .2
                                : .8,
                            .5,
                          ),
                  ),
                ),
              ),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: band
                ? CrossAxisAlignment.center
                : CrossAxisAlignment.start,
            children: [
              Semantics(
                container: true,
                button: true,
                label: '$title. $wish',
                hint: l.occasionRead,
                excludeSemantics: true,
                sortKey: const OrdinalSortKey(0),
                onTap: open,
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    key: const ValueKey('special-event-card-action'),
                    focusNode: opener,
                    onTap: open,
                    borderRadius: radius,
                    child: SizedBox(width: width, child: top),
                  ),
                ),
              ),
              if (day.ids.isNotEmpty)
                Padding(
                  padding: EdgeInsetsDirectional.only(start: band ? 0 : inset),
                  child: OccasionCardButton(
                    t: t,
                    onTap: () => open(make: true),
                  ),
                )
              else
                SizedBox(height: space.xxxl),
            ],
          ),
        ],
      ),
    );
  }
}
