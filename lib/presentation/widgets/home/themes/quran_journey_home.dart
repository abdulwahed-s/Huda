import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:huda/core/layout/fold.dart';
import 'package:huda/core/layout/insets.dart';
import 'package:huda/core/layout/tabletop_split.dart';
import 'package:huda/core/layout/window_class.dart';
import 'package:huda/core/theme/huda_system_ui.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/cubit/home/home_cubit.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/design/huda_motion.dart';
import 'package:huda/presentation/widgets/design/huda_surfaces.dart';
import 'package:huda/presentation/widgets/home/catalog/home_feature_catalog.dart';
import 'package:huda/presentation/widgets/home/home_actions.dart';
import 'package:huda/presentation/widgets/home/home_content.dart';
import 'package:huda/presentation/widgets/home/home_gallery.dart';
import 'package:huda/presentation/widgets/home/home_hero_frame.dart';
import 'package:huda/presentation/widgets/home/home_identity.dart';
import 'package:huda/presentation/widgets/home/home_quran_hero.dart';
import 'package:huda/presentation/widgets/home/home_reading.dart';
import 'package:huda/presentation/widgets/home/special_event/day/day_home.dart';
import 'package:huda/presentation/widgets/home/special_event/day/day_moment.dart';

/// Quran journey, "today's ayah" (owner's pick F with Khatma C2,
/// 2026-12-12): the Qur'an greets you with today's ayah, large, with its
/// translation; right under it one bar holds the way back in (reading and
/// listening, the radio under them), and the Khatma closes the hero as an
/// illuminated band. A special day opens between the hero and
/// the page. The page holds the tools: the Quran's four first, then the rest. A column on phones (the hero ending
/// on a soft curve), two panes split at the fold or beside the page on wide
/// windows, and the ayah beside the way back in above the fold on a
/// tabletop.
class QuranJourneyHome extends StatefulWidget {
  const QuranJourneyHome({
    super.key,
    required this.tools,
    required this.more,
    required this.actions,
  });

  final List<HomeFeatureDefinition> tools;
  final List<HomeFeatureDefinition> more;
  final HomeActions actions;

  @override
  State<QuranJourneyHome> createState() => _QuranJourneyHomeState();
}

enum _HeroMode { column, pane, tabletop }

class _QuranJourneyHomeState extends State<QuranJourneyHome> {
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
              child: HomeDayStrip(opening: DayOpening.leaf, pane: true),
            ),
            homePageSliver(
              context,
              _page(context, spansFold: false, wide: true),
            ),
          ],
        ),
      );
    } else if (HomePanes.applies(context)) {
      final width = media.size.width;
      final heroWidth = fold.splitsHorizontally
          ? (rtl ? width - fold.end : fold.start)
          : (width * 0.48).clamp(360.0, 640.0);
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
                      child: HomeLeafRoom(
                        child: Column(
                          children: [
                            const HomeDayStrip(
                              opening: DayOpening.leaf,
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
              // One sliver, so a turning leaf passes over the hero.
              SliverToBoxAdapter(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _Hero(actions: widget.actions, mode: _HeroMode.column),
                    const HomeDayStrip(
                      opening: DayOpening.leaf,
                      closed: HomeHeroCurve(),
                    ),
                  ],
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

  /// The page under (or beside) the hero: the Quran's four tools, then the
  /// rest (with "View More" inline on wide windows).
  Widget _page(
    BuildContext context, {
    required bool spansFold,
    required bool wide,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final space = context.tokens.space;
    final compact = context.windowClass.isCompact;
    final inline = wide && widget.more.isNotEmpty;
    final lead = homeQuranToolTiles(context, widget.actions);
    return Column(
      key: const ValueKey('quran-journey-root'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        HudaEyebrow(l10n.quran),
        SizedBox(height: space.sm),
        HomeGallery(
          key: const ValueKey('home-quran-tools'),
          lead: lead,
          tools: const [],
          more: const [],
          actions: widget.actions,
          medallions: true,
          showPrayerLine: false,
          spansFold: spansFold,
        ),
        if (widget.tools.isNotEmpty || widget.more.isNotEmpty) ...[
          SizedBox(height: space.xl),
          HudaEyebrow(l10n.quranMore),
          SizedBox(height: space.sm),
          HomeGallery(
            key: const ValueKey('home-tools'),
            tools: [...widget.tools, if (inline) ...widget.more],
            more: inline ? const [] : widget.more,
            actions: widget.actions,
            medallions: true,
            showPrayerLine: false,
            spansFold: spansFold,
            lampOffset: lead.length,
            minTileWidth: compact ? 64 : null,
          ),
        ],
      ],
    );
  }
}

/// The hero on the night chrome: the logo, today's ayah, the way back in
/// and the Khatma.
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
          ? tokens.space.sm
          : tokens.space.lg +
                (mode == _HeroMode.pane ? media.padding.bottom : 0),
    );
    // A reload (a Khatma day marked done, say) keeps the last data on
    // screen rather than flashing back to loading.
    final content = BlocBuilder<HomeCubit, HomeState>(
      buildWhen: (a, b) => !(a is HomeLoaded && b is HomeLoading),
      builder: (context, state) => _content(context, state),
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
      key: const ValueKey('home-quran-sky'),
      decoration: BoxDecoration(gradient: tokens.bandGradient),
      child: body,
    );
  }

  Widget _content(BuildContext context, HomeState state) {
    final tokens = context.tokens;
    final space = tokens.space;
    final l10n = AppLocalizations.of(context)!;
    final compact = context.windowClass.isCompact;
    final logo = Semantics(
      header: true,
      headingLevel: 1,
      label: l10n.huda,
      child: HomeEntryMark(height: mode == _HeroMode.tabletop ? 18 : 24),
    );
    final loaded = state is HomeLoaded ? state : null;
    final ayah = HomeTodayAyah(
      actions: actions,
      fallback: loaded?.dailyAyah,
      fontSize: switch (mode) {
        _HeroMode.tabletop => 22,
        _ when compact => 28,
        _ => 32,
      },
    );

    final Widget way;
    if (loaded != null) {
      way = Column(
        key: const ValueKey('quran-journey-way'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HomePickUpBar(
            actions: actions,
            state: HomeDashboardView(
              lastRead: loaded.hasLastReadPosition
                  ? loaded.lastReadSummary
                  : null,
              lastAudio: loaded.hasLastQuranAudio
                  ? loaded.lastQuranAudio
                  : null,
              lastStation: loaded.hasLastRadioStation
                  ? loaded.lastRadioStation
                  : null,
              khatma: loaded.khatma,
            ),
          ),
          SizedBox(height: space.md),
          HomeKhatmaBand(khatma: loaded.khatma, actions: actions),
        ],
      );
    } else if (state is HomeError) {
      way = _Failed(onRetry: actions.retry);
    } else {
      way = DecoratedBox(
        key: const ValueKey('quran-journey-loading'),
        decoration: BoxDecoration(
          color: tokens.onChrome.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(tokens.radius.lg),
        ),
        child: const SizedBox(height: 132, width: double.infinity),
      );
    }
    final wayIn = HudaStateSwitcher(stateKey: state.runtimeType, child: way);

    if (mode == _HeroMode.tabletop) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          logo,
          SizedBox(height: space.xs),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(flex: 6, child: ayah),
              SizedBox(width: space.xl),
              Expanded(flex: 5, child: wayIn),
            ],
          ),
        ],
      );
    }
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: logo),
            SizedBox(height: space.lg),
            ayah,
            SizedBox(height: space.lg),
            wayIn,
          ],
        ),
      ),
    );
  }
}

class _Failed extends StatelessWidget {
  const _Failed({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    return Column(
      key: const ValueKey('quran-journey-error'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          l10n.unexpectedError,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(color: tokens.onChrome),
        ),
        SizedBox(height: tokens.space.xs),
        OutlinedButton(
          onPressed: onRetry,
          style: OutlinedButton.styleFrom(
            foregroundColor: tokens.gilt,
            side: BorderSide(color: tokens.gilt.withValues(alpha: 0.6)),
          ),
          child: Text(l10n.retry),
        ),
      ],
    );
  }
}
