import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:huda/core/layout/fold.dart';
import 'package:huda/core/layout/insets.dart';
import 'package:huda/core/layout/tabletop_split.dart';
import 'package:huda/core/layout/window_class.dart';
import 'package:huda/core/quran/quran.dart' as quran;
import 'package:huda/core/theme/capitals.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/core/theme/huda_system_ui.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/cubit/athan/prayer_times_cubit.dart';
import 'package:huda/cubit/home/home_cubit.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/design/huda_lamp.dart';
import 'package:huda/presentation/widgets/design/huda_motion.dart';
import 'package:huda/presentation/widgets/design/huda_surfaces.dart';
import 'package:huda/presentation/widgets/home/catalog/home_feature_catalog.dart';
import 'package:huda/presentation/widgets/home/home_actions.dart';
import 'package:huda/presentation/widgets/home/home_content.dart';
import 'package:huda/presentation/widgets/home/home_gallery.dart';
import 'package:huda/presentation/widgets/home/home_hero_frame.dart';
import 'package:huda/presentation/widgets/home/home_identity.dart';
import 'package:huda/presentation/widgets/home/home_lit_hour.dart';
import 'package:huda/presentation/widgets/home/home_prayer_day.dart';
import 'package:huda/presentation/widgets/prayer_times/prayer_identity.dart';
import 'package:huda/presentation/widgets/home/special_event/day/day_home.dart';
import 'package:huda/presentation/widgets/home/special_event/day/day_moment.dart';

/// Prayer today, "the lit hour" (owner's pick, 2026-12-11): the time left
/// is the hero in a halo of five petals of light; the moment's line and the
/// day's timetable under it; then the event, the reading left off and the
/// tools. One layout per class: a column on phones (the hero ending on a
/// soft curve), one richer column on tall tablets, two panes split at the
/// fold or beside the page on wide windows, and the hero above the fold on
/// a tabletop.
class PrayerTodayHome extends StatefulWidget {
  const PrayerTodayHome({
    super.key,
    required this.tools,
    required this.more,
    required this.actions,
  });

  final List<HomeFeatureDefinition> tools;
  final List<HomeFeatureDefinition> more;
  final HomeActions actions;

  /// The halo's petals take Home's first lamps; the plates follow.
  static const lampOffset = 5;

  @override
  State<PrayerTodayHome> createState() => _PrayerTodayHomeState();
}

enum _HeroMode { column, pane, tabletop }

class _PrayerTodayHomeState extends State<PrayerTodayHome> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final fold = FoldInfo.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final page = Theme.of(context).brightness;
    final tokens = context.tokens;
    final Widget body;
    if (homeSplitsAtFold(context)) {
      body = TabletopSplit(
        top: _Hero(actions: widget.actions, mode: _HeroMode.tabletop),
        bottom: CustomScrollView(
          slivers: [
            const SliverToBoxAdapter(
              child: HomeDayStrip(opening: DayOpening.halo, pane: true),
            ),
            homePageSliver(
              context,
              _page(context, spansFold: false, wide: true, line: true),
            ),
          ],
        ),
      );
    } else if (HomePanes.applies(context)) {
      final width = media.size.width;
      final heroWidth = fold.splitsHorizontally
          ? (rtl ? width - fold.end : fold.start)
          : (width * 0.45).clamp(340.0, 640.0);
      final gap = fold.splitsHorizontally ? fold.end - fold.start : 0.0;
      body = Row(
        children: [
          SizedBox(
            width: heroWidth,
            child: MediaQuery(
              data: media.copyWith(
                size: Size(heroWidth, media.size.height),
                padding: rtl
                    ? media.padding.copyWith(left: 0)
                    : media.padding.copyWith(right: 0),
                displayFeatures: const [],
              ),
              child: _Hero(actions: widget.actions, mode: _HeroMode.pane),
            ),
          ),
          if (gap > 0) SizedBox(width: gap),
          Expanded(
            child: Column(
              children: [
                if (media.padding.top > 0)
                  HomeDayStatus(height: media.padding.top),
                Expanded(
                  child: MediaQuery.removePadding(
                    context: context,
                    removeTop: true,
                    removeLeft: !rtl,
                    removeRight: rtl,
                    child: MediaQuery(
                      data: MediaQuery.of(
                        context,
                      ).copyWith(displayFeatures: const []),
                      child: SingleChildScrollView(
                        child: Column(
                          children: [
                            const HomeDayStrip(
                              opening: DayOpening.halo,
                              pane: true,
                              beside: true,
                            ),
                            Padding(
                              padding: context.scrollPadding(
                                EdgeInsets.all(tokens.space.gutter(width)),
                              ),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 620,
                                ),
                                child: _page(
                                  context,
                                  spansFold: false,
                                  wide: true,
                                  line: context.windowClass.isCompactHeight,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    } else {
      final wide = !context.windowClass.isCompact;
      body = Stack(
        children: [
          CustomScrollView(
            controller: _scroll,
            slivers: [
              SliverToBoxAdapter(
                child: _Hero(actions: widget.actions, mode: _HeroMode.column),
              ),
              const SliverToBoxAdapter(
                child: HomeDayStrip(
                  opening: DayOpening.halo,
                  closed: HomeHeroCurve(),
                ),
              ),
              homePageSliver(
                context,
                Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: wide ? 680 : double.infinity,
                    ),
                    child: _page(context, spansFold: true, wide: wide),
                  ),
                ),
              ),
            ],
          ),
          HomeStatusVeil(scroll: _scroll),
        ],
      );
    }
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: HudaSystemUi.over(top: Brightness.dark, bottom: page),
      child: Scaffold(body: body),
    );
  }

  /// The page under (or beside) the hero: the reading left off, the tools, and on wide windows the "View More" tools shown inline.
  Widget _page(
    BuildContext context, {
    required bool spansFold,
    required bool wide,
    bool line = false,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final gap = homeBlockGap(context);
    final tokens = context.tokens;
    final compact = context.windowClass.isCompact;
    final inline = wide && widget.more.isNotEmpty;
    return Column(
      key: const ValueKey('prayer-today-root'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (line) _PageLine(gap: gap),
        _ContinueReading(actions: widget.actions, gap: gap),
        HomeGallery(
          key: const ValueKey('home-tools'),
          tools: widget.tools,
          more: inline ? const [] : widget.more,
          actions: widget.actions,
          medallions: true,
          showPrayerLine: false,
          spansFold: spansFold,
          lampOffset: PrayerTodayHome.lampOffset,
          minTileWidth: compact ? 64 : null,
        ),
        if (inline) ...[
          SizedBox(height: tokens.space.xl),
          HudaEyebrow(l10n.quranMore),
          SizedBox(height: tokens.space.sm),
          HomeGallery(
            key: const ValueKey('home-tools-more'),
            tools: widget.more,
            more: const [],
            actions: widget.actions,
            medallions: true,
            showPrayerLine: false,
            spansFold: spansFold,
            lampOffset: PrayerTodayHome.lampOffset + widget.tools.length,
            minTileWidth: compact ? 64 : null,
          ),
        ],
      ],
    );
  }
}

/// The hero on the night chrome: the logo, the place and its status, the
/// halo with the time left, the moment's line and the timetable.
class _Hero extends StatelessWidget {
  const _Hero({required this.actions, required this.mode});

  final HomeActions actions;
  final _HeroMode mode;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final media = MediaQuery.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final gutter = tokens.space.gutter(media.size.width);
    final padding = EdgeInsetsDirectional.fromSTEB(
      gutter + (rtl ? media.padding.right : media.padding.left),
      media.padding.top + tokens.space.sm,
      gutter + (rtl ? media.padding.left : media.padding.right),
      mode == _HeroMode.column
          ? tokens.space.md
          : tokens.space.lg +
                (mode == _HeroMode.pane ? media.padding.bottom : 0),
    );
    final content = BlocBuilder<PrayerTimesCubit, PrayerTimesState>(
      builder: (context, state) => LayoutBuilder(
        builder: (context, box) => _content(context, state, box, padding),
      ),
    );
    final Widget body = mode == _HeroMode.column
        ? Padding(padding: padding, child: content)
        : LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight),
                child: Padding(
                  padding: padding,
                  child: Center(child: content),
                ),
              ),
            ),
          );
    return DecoratedBox(
      key: const ValueKey('home-prayer-sky'),
      decoration: BoxDecoration(gradient: tokens.bandGradient),
      child: body,
    );
  }

  Widget _content(
    BuildContext context,
    PrayerTimesState state,
    BoxConstraints box,
    EdgeInsetsDirectional padding,
  ) {
    final tokens = context.tokens;
    final space = tokens.space;
    final l10n = AppLocalizations.of(context)!;
    final height = MediaQuery.sizeOf(context).height;
    final logo = Semantics(
      header: true,
      headingLevel: 1,
      label: l10n.huda,
      child: const HomeEntryMark(height: 22),
    );
    final double halo = switch (mode) {
      _HeroMode.column => math.min(
        box.maxWidth * 0.86,
        context.windowClass.isCompact ? 330.0 : 400.0,
      ),
      _HeroMode.pane => math.min(
        math.min(box.maxWidth * 0.8, height * 0.45),
        420.0,
      ),
      _HeroMode.tabletop => math.min(
        box.maxWidth * 0.42,
        math.max(160.0, height - padding.vertical - 40),
      ),
    };

    if (state is! PrayerTimesLoaded) {
      final waiting =
          state is PrayerTimesInitial || state is PrayerTimesLoading;
      final Widget inside;
      if (waiting) {
        inside = HudaLampSpinner(
          key: const ValueKey('home-prayer-loading'),
          size: 32,
          color: tokens.gilt,
        );
      } else {
        final (_, message) = homePrayerUnavailable(l10n, state);
        inside = _Unavailable(message: message, actions: actions);
      }
      final column = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          logo,
          SizedBox(height: space.md),
          Semantics(
            label: waiting ? l10n.loading : null,
            child: HomePrayerHalo(
              size: halo,
              levels: List.filled(5, 0.05),
              near: 0,
              child: HudaStateSwitcher(
                stateKey: state.runtimeType,
                child: inside,
              ),
            ),
          ),
        ],
      );
      return Center(child: column);
    }

    return HomeNextPrayerBuilder(
      state: state,
      builder: (context, upcoming) => HomeMinuteTick(
        builder: (context) {
          final day = HomePrayerDay.of(context, state);
          final next = homeLitMoment(day, upcoming);
          final near = homePrayerNear(next);
          final line = homeMomentLine(context, state);
          final counted = Semantics(
            button: true,
            label: [
              prayerPlaceName(l10n, state),
              if (next != null) ...[
                next.started ? l10n.prayerHeroStarted : l10n.nextPrayer,
                next.name,
                next.tomorrow
                    ? l10n.remindersNextTomorrow(next.time)
                    : next.time,
              ],
            ].join(', '),
            child: GestureDetector(
              key: const ValueKey('home-prayer-hero'),
              behavior: HitTestBehavior.opaque,
              onTap: actions.openPrayerTimes,
              child: HomePrayerHalo(
                size: halo,
                levels: homeHaloLevels(day, near),
                near: near,
                child: HomeLitCount(
                  next: next,
                  compact: mode == _HeroMode.tabletop || halo < 280,
                ),
              ),
            ),
          );
          final place = HomePrayerPlace(
            state: state,
            onOpen: actions.openPrayerTimes,
          );
          // On a short window the line moves to the page beside the hero.
          final lineView =
              line == null ||
                  (mode == _HeroMode.pane &&
                      context.windowClass.isCompactHeight)
              ? null
              : ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 380),
                  child: HomeMomentLineView(line: line),
                );
          final table = GestureDetector(
            onTap: actions.openPrayerTimes,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: HomeTimetable(day: day),
            ),
          );
          if (mode == _HeroMode.tabletop) {
            return Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [logo, place, counted],
                  ),
                ),
                SizedBox(width: space.xl),
                Expanded(child: table),
              ],
            );
          }
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              logo,
              place,
              SizedBox(height: space.xs),
              counted,
              if (lineView != null) ...[SizedBox(height: space.xs), lineView],
              SizedBox(height: space.lg),
              table,
            ],
          );
        },
      ),
    );
  }
}

class _Unavailable extends StatelessWidget {
  const _Unavailable({required this.message, required this.actions});

  final String message;
  final HomeActions actions;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Padding(
        key: const ValueKey('home-prayer-sky-unavailable'),
        padding: EdgeInsets.symmetric(horizontal: tokens.space.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              context.capitals(l10n.prayerTimes),
              textAlign: TextAlign.center,
              style: context.type.eyebrow.copyWith(color: tokens.gilt),
            ),
            SizedBox(height: tokens.space.xs),
            Text(
              message,
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                color: tokens.onChrome,
              ),
            ),
            SizedBox(height: tokens.space.md),
            FilledButton(
              onPressed: actions.openPrayerTimes,
              child: Text(l10n.prayerTimes),
            ),
          ],
        ),
      ),
    );
  }
}

/// On a tabletop the moment's line moves to the page under the fold.
class _PageLine extends StatelessWidget {
  const _PageLine({required this.gap});

  final double gap;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PrayerTimesCubit, PrayerTimesState>(
      builder: (context, state) {
        if (state is! PrayerTimesLoaded) return const SizedBox.shrink();
        final line = homeMomentLine(context, state);
        if (line == null) return const SizedBox.shrink();
        return Padding(
          padding: EdgeInsets.only(bottom: gap),
          child: HomeMomentLineView(
            line: line,
            onChrome: false,
            align: TextAlign.start,
          ),
        );
      },
    );
  }
}

/// The reading left off, as one quiet card above the tools (the Quran comes
/// first on this page). Hidden until something has been read.
class _ContinueReading extends StatelessWidget {
  const _ContinueReading({required this.actions, required this.gap});

  final HomeActions actions;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<HomeCubit, HomeState>(
      builder: (context, state) {
        final summary = state is HomeLoaded && state.hasLastReadPosition
            ? state.lastReadSummary
            : null;
        if (summary == null) return const SizedBox.shrink();
        final l10n = AppLocalizations.of(context)!;
        final tokens = context.tokens;
        final theme = Theme.of(context);
        final format = context.hudaFormat;
        final locale = Localizations.localeOf(context).languageCode;
        final surah = summary['surahNumber'] as int;
        final ayah = summary['ayahNumber'] as int? ?? 1;
        final title =
            '${quran.getSurahNameLocalized(surah, locale)}'
            '${format.separator}${format.localize(l10n.ayahNumber(ayah))}';
        return Padding(
          padding: EdgeInsets.only(bottom: gap),
          child: Semantics(
            button: true,
            label: '${l10n.continueHome}, $title',
            excludeSemantics: true,
            child: HudaCard(
              key: const ValueKey('home-continue-reading'),
              onTap: () => actions.openLastRead(summary),
              padding: EdgeInsets.symmetric(
                horizontal: tokens.space.sm,
                vertical: tokens.space.sm,
              ),
              child: Row(
                children: [
                  HomePlate(
                    art: homeQuranToolArt(HomeQuranTool.quran),
                    size: 44,
                    round: true,
                  ),
                  SizedBox(width: tokens.space.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          l10n.continueHome,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: format.style(
                            theme.textTheme.titleMedium!.copyWith(
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: tokens.space.xs),
                  Icon(
                    Icons.arrow_forward_rounded,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
