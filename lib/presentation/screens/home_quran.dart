import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:huda/core/layout/adaptive_layout.dart';
import 'package:huda/core/layout/insets.dart';
import 'package:huda/core/layout/tabletop_split.dart';
import 'package:huda/core/layout/window_class.dart';
import 'package:huda/core/quran/quran_text.dart' show quranText;
import 'package:huda/core/services/reading_position_service.dart';
import 'package:huda/core/services/service_locator.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/core/utils/text_utils.dart';
import 'package:huda/cubit/quran/quran_cubit.dart';
import 'package:huda/data/models/quran_model.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/screens/surah_screen.dart';
import 'package:huda/presentation/widgets/design/huda_app_bars.dart';
import 'package:huda/presentation/widgets/design/huda_beat.dart';
import 'package:huda/presentation/widgets/design/huda_motion.dart';
import 'package:huda/presentation/widgets/design/huda_search_field.dart';
import 'package:huda/presentation/widgets/design/huda_states.dart';
import 'package:huda/presentation/widgets/design/huda_surfaces.dart';
import 'package:huda/presentation/widgets/quran_home/quran_identity.dart';
import 'package:huda/presentation/widgets/quran_home/quran_index_widgets.dart';

class HomeQuran extends StatefulWidget {
  const HomeQuran({super.key});

  static const double maxContentWidth = 1280;

  @override
  State<HomeQuran> createState() => _HomeQuranState();
}

typedef _AyahHit = ({int surah, int ayah, String text});

class _HomeQuranState extends State<HomeQuran> {
  final _search = TextEditingController();
  Timer? _debounce;
  String _query = '';
  List<QuranModel> _surahHits = const [];
  List<_AyahHit> _ayahHits = const [];
  Map<String, dynamic>? _lastRead;

  bool _retrying = false;

  static const _maxAyahHits = 20;

  @override
  void initState() {
    super.initState();
    _lastRead = _readLastRead();
    context.read<QuranCubit>().loadQuran();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Map<String, dynamic>? _readLastRead() {
    try {
      return getIt<ReadingPositionService>().getLastReadSummary();
    } catch (_) {
      return null;
    }
  }

  void _retry() {
    setState(() => _retrying = true);
    context.read<QuranCubit>().loadQuran();
  }

  static Future<List<(_AyahHit, String)>>? _searchable;

  static Future<List<(_AyahHit, String)>> _allAyat() =>
      _searchable ??= () async {
        final all = <(_AyahHit, String)>[], work = Stopwatch()..start();
        try {
          for (final verse in quranText) {
            if (work.elapsed > pieceOfWork) {
              await letFramesPass();
              work.reset();
            }
            final text = verse['content'] as String;
            all.add((
              (
                surah: verse['surah_number'] as int,
                ayah: verse['verse_number'] as int,
                text: text,
              ),
              TextUtils.removeDiacriticsAndNormalize(text),
            ));
          }
        } catch (error) {
          _searchable = null;
          debugPrint('Quran search over ayat failed: $error');
        }
        return all;
      }();

  void _onSearch(String query) {
    _debounce?.cancel();
    if (query.trim().isEmpty) {
      _applySearch('');
      return;
    }
    unawaited(_allAyat());
    _debounce = Timer(
      const Duration(milliseconds: 300),
      () => _applySearch(query),
    );
  }

  Future<void> _applySearch(String query) async {
    final state = context.read<QuranCubit>().state;
    final surahs = state is QuranLoaded ? state.surahs : const <QuranModel>[];
    final q = query.trim();
    if (q.isEmpty) {
      setState(() {
        _query = '';
        _surahHits = const [];
        _ayahHits = const [];
      });
      return;
    }
    final surahHits = surahs.where((s) {
      return s.number.toString().contains(q) ||
          QuranSurahRef.matches(
            s.number ?? 0,
            q,
            extra: [s.name, s.englishName, s.transliteration],
          );
    }).toList();

    final matched = {for (final s in surahHits) s.number};
    final arabicQuery = TextUtils.removeDiacriticsAndNormalize(q);
    final ayat = await _allAyat();
    if (!mounted || _search.text.trim() != q) return;
    final ayahHits = <_AyahHit>[], work = Stopwatch()..start();
    for (final (hit, folded) in ayat) {
      if (matched.contains(hit.surah) || !folded.contains(arabicQuery)) {
        if (work.elapsed <= pieceOfWork) continue;
        await letFramesPass();
        if (!mounted || _search.text.trim() != q) return;
        work.reset();
        continue;
      }
      ayahHits.add(hit);
      if (ayahHits.length >= _maxAyahHits) break;
    }

    setState(() {
      _query = q;
      _surahHits = surahHits;
      _ayahHits = ayahHits;
    });
  }

  void _clearSearch() {
    _search.clear();
    _applySearch('');
  }

  Future<void> _open(
    BuildContext tileContext,
    QuranModel surah, {
    int? ayah,
    bool restore = false,
    bool flash = false,
  }) async {
    await pushFromCard(
      tileContext,
      (_) => SurahScreen.route(
        surahInfo: surah,
        scrollToAyah: ayah,
        flashAyah: flash,
        shouldRestorePosition: restore,
      ),
    );
    if (mounted) setState(() => _lastRead = _readLastRead());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final canPop = ModalRoute.of(context)?.impliesAppBarDismissal ?? false;
    return HudaRevealScope(
      child: BlocConsumer<QuranCubit, QuranState>(
        listener: (context, state) {
          if (state is! QuranLoading && _retrying) {
            setState(() => _retrying = false);
          }
        },
        builder: (context, state) {
          final shown = _retrying && state is QuranLoading
              ? QuranError('')
              : state;
          Widget landing(List<Widget> slivers) => QuranIlluminate(
            builder: (context, draw) => HudaLandingScaffold(
              leading: canPop ? const BackButton() : null,
              eyebrow: l10n.surahIndexSubtitle,
              title: l10n.quran,
              art: (style) =>
                  QuranStarPainter(style: style, drawOf: draw, foot: 10),
              contentMaxWidth: HomeQuran.maxContentWidth,
              slivers: slivers,
            ),
          );
          if (TabletopSplit.applies(context) && shown is! QuranError) {
            return TabletopSplit(
              top: landing([
                _Page(tight: true, children: _top(context, shown)),
              ]),
              bottom: CustomScrollView(
                slivers: [_Page(children: _index(context, shown))],
              ),
            );
          }
          return landing([
            _Page(
              children: [
                ..._top(context, shown),
                SliverHudaStateSwitcher(
                  stateKey: _stateKey(shown),
                  sliver: SliverMainAxisGroup(slivers: _index(context, shown)),
                ),
              ],
            ),
          ]);
        },
      ),
    );
  }

  Object _stateKey(QuranState state) => switch (state) {
    QuranError() => 'error',
    QuranLoaded() => _query.isEmpty ? 'index' : 'search:$_query',
    _ => 'loading',
  };

  List<Widget> _top(BuildContext context, QuranState state) {
    final l10n = AppLocalizations.of(context)!;
    final space = context.tokens.space;
    final lastRead = _lastRead;
    final surahs = state is QuranLoaded ? state.surahs : const <QuranModel>[];
    final lastSurah = lastRead?['surahNumber'] as int?;
    final language = Localizations.localeOf(context).languageCode;
    final showContinue =
        _query.isEmpty &&
        lastSurah != null &&
        lastSurah >= 1 &&
        lastSurah <= surahs.length;
    return [
      SliverPadding(
        padding: EdgeInsets.only(top: space.lg),
        sliver: SliverToBoxAdapter(
          child: QuranLeadingHalf(
            child: HudaSearchField(
              key: const ValueKey('quran-search'),
              controller: _search,
              onChanged: _onSearch,
              hintText: l10n.quranSearchHint,
            ),
          ),
        ),
      ),
      if (showContinue)
        SliverPadding(
          padding: EdgeInsets.only(top: space.md),
          sliver: SliverToBoxAdapter(
            child: HudaReveal(
              child: QuranLeadingHalf(
                child: QuranContinueCard(
                  surah: QuranSurahRef.of(surahs[lastSurah - 1], language),
                  ayah: lastRead!['ayahNumber'] as int? ?? 1,
                  onTap: (card) =>
                      _open(card, surahs[lastSurah - 1], restore: true),
                ),
              ),
            ),
          ),
        ),
    ];
  }

  static double _minTileWidth(BuildContext context) => AdaptiveGrid.tileWidth(
    context,
    context.windowClass.isCompactHeight ? 280 : 320,
  );

  List<Widget> _index(BuildContext context, QuranState state) {
    final l10n = AppLocalizations.of(context)!;
    final space = context.tokens.space;
    final language = Localizations.localeOf(context).languageCode;
    Widget label(String text, {int reveal = 0}) => SliverPadding(
      padding: EdgeInsets.only(top: space.lg, bottom: space.xs),
      sliver: SliverToBoxAdapter(
        child: HudaReveal(index: reveal, child: HudaSectionHeader(text)),
      ),
    );
    Widget grid(int count, IndexedWidgetBuilder builder) => Builder(
      builder: (context) => SliverAdaptiveGrid(
        minTileWidth: _minTileWidth(context),
        spacing: space.sm,
        itemCount: count,
        itemBuilder: builder,
      ),
    );

    Widget found(int count, int before, IndexedWidgetBuilder builder) =>
        _Arriving(
          key: ValueKey(('found', before == 0, _query)),
          count: count,
          before: before,
          builder: (context, count, tile) => SliverAdaptiveGrid(
            minTileWidth: _minTileWidth(context),
            spacing: space.sm,
            itemCount: count,
            itemBuilder: tile,
          ),
          tile: builder,
        );

    switch (state) {
      case QuranError():
        return [
          SliverFillRemaining(
            hasScrollBody: true,
            child: HudaErrorState(
              identity: quranIdentity,
              message: l10n.quranLoadError,
              onRetry: _retry,
              retrying: _retrying,
            ),
          ),
        ];
      case QuranLoaded(:final surahs):
        if (_query.isEmpty) {
          return [
            label(l10n.surahsLabel),
            grid(
              surahs.length,
              (context, i) => HudaReveal(
                index: i + 1,
                child: QuranSurahTile(
                  surah: QuranSurahRef.of(surahs[i], language),
                  onTap: (tile) => _open(tile, surahs[i]),
                ),
              ),
            ),
          ];
        }
        final surahHits = _surahHits;
        final surahsByNumber = {
          for (final surah in surahs) surah.number: surah,
        };
        final ayahHits = [
          for (final hit in _ayahHits)
            if (surahsByNumber[hit.surah] case final QuranModel surah)
              (hit: hit, surah: surah),
        ];
        if (surahHits.isEmpty && ayahHits.isEmpty) {
          return [
            SliverFillRemaining(
              hasScrollBody: true,
              child: HudaEmptyState(
                identity: quranIdentity,
                title: l10n.surahNoResults,
                message: l10n.tryDifferentSearch,
                actionLabel: l10n.athkarClearSearch,
                onAction: _clearSearch,
              ),
            ),
          ];
        }
        return [
          if (surahHits.isNotEmpty) ...[
            label(l10n.surahsLabel),
            found(
              surahHits.length,
              0,
              (context, i) => QuranSurahTile(
                surah: QuranSurahRef.of(surahHits[i], language),
                onTap: (tile) => _open(tile, surahHits[i]),
              ),
            ),
          ],
          if (ayahHits.isNotEmpty) ...[
            label(l10n.quranAyatSection),
            found(ayahHits.length, surahHits.length, (context, i) {
              final (:hit, :surah) = ayahHits[i];
              return QuranAyahHitTile(
                surah: QuranSurahRef.of(surah, language),
                ayah: hit.ayah,
                text: hit.text,
                query: _query,
                onTap: (tile) =>
                    _open(tile, surah, ayah: hit.ayah, flash: true),
              );
            }),
          ],
        ];
      default:
        return [
          label(l10n.surahsLabel),
          grid(8, (context, i) => QuranSurahTileSkeleton(announce: i == 0)),
        ];
    }
  }
}

class _Arriving extends StatefulWidget {
  const _Arriving({
    super.key,
    required this.count,
    required this.before,
    required this.builder,
    required this.tile,
  });

  final int count;

  final int before;
  final Widget Function(BuildContext context, int count, IndexedWidgetBuilder tile) builder;
  final IndexedWidgetBuilder tile;

  @override
  State<_Arriving> createState() => _ArrivingState();
}

class _ArrivingState extends State<_Arriving> {
  static const _screenful = 10;

  late int _come = -widget.before;
  final _tiles = <int, Widget>{};

  @override
  void initState() {
    super.initState();
    _next();
  }

  void _next() {
    if (_come >= widget.count) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _come = _come + widget.before >= _screenful ? widget.count : _come + 1);
      _next();
    });
  }

  @override
  void didUpdateWidget(_Arriving old) {
    super.didUpdateWidget(old);
    _tiles.clear();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tiles.clear();
  }

  @override
  Widget build(BuildContext context) => widget.builder(
    context,
    _come.clamp(0, widget.count),
    (context, i) => _tiles[i] ??= widget.tile(context, i),
  );
}

class _Page extends StatelessWidget {
  const _Page({required this.children, this.tight = false});

  final List<Widget> children;

  final bool tight;

  @override
  Widget build(BuildContext context) {
    final space = context.tokens.space;
    return SliverWidthBuilder(
      builder: (context, width) {
        final gutter = space.gutter(width);
        final extra = math.max(0.0, (width - HomeQuran.maxContentWidth) / 2);
        final side = gutter + extra;
        final padding = context.scrollPadding(
          EdgeInsets.fromLTRB(side, 0, side, tight ? space.md : space.xl),
        );
        return SliverPadding(
          padding: tight ? padding.copyWith(bottom: space.md) : padding,
          sliver: SliverMainAxisGroup(slivers: children),
        );
      },
    );
  }
}
