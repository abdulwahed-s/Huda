import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:huda/core/layout/adaptive_layout.dart';
import 'package:huda/core/layout/fold.dart';
import 'package:huda/core/layout/tabletop_split.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/core/theme/huda_system_ui.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/core/utils/hijri_date_utils.dart';
import 'package:huda/data/models/cards/card_shelves.dart';
import 'package:huda/data/models/cards/card_wording.dart';
import 'package:huda/data/models/cards/sent_cards.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:hijri_plus/hijri_plus.dart' show HijriDate;
import '../design/huda_app_bars.dart';
import '../design/huda_motion.dart';
import '../design/huda_search_field.dart';
import '../design/huda_surfaces.dart';
import '../home/home_actions.dart' show HomeClock;
import 'card_editor.dart';
import 'card_print.dart';
import 'card_rows.dart';
import 'envelope.dart';
import 'tree/tree_metrics.dart';
import 'tree/tree_page.dart';
import 'tree/tree_painter.dart';
import 'tree/tree_play.dart';
import 'tree/tree_scene.dart';
import 'tree/tree_sky.dart';

String _searchKey(String text) =>
    text.trim().toLowerCase().replaceAllMapped(RegExp('[٠-٩۰-۹০-৯]'), (m) {
      final digit = m[0]!.codeUnitAt(0);
      return (digit -
              (digit >= 0x9e6
                  ? 0x9e6
                  : digit >= 0x6f0
                  ? 0x6f0
                  : 0x660))
          .toString();
    });

String shelfTitle(AppLocalizations l, CardShelf shelf) => switch (shelf) {
  CardShelf.jumuah => l.cardsFriday,
  CardShelf.ramadan => l.ramadan,
  CardShelf.eid => l.cardsShelfEid,
  CardShelf.life => l.cardsLife,
  CardShelf.kind => l.cardsShelfKind,
  CardShelf.fasts => l.cardsShelfFasts,
  CardShelf.dear => l.cardsShelfDear,
  CardShelf.loved => l.cardsShelfLoved,
  CardShelf.prophets => l.cardsShelfProphets,
  CardShelf.heavy => l.cardsShelfHeavy,
  CardShelf.sky => l.cardsShelfSky,
};

/// The timely cards for a Hijri day, most fitting first. Timed invitations
/// are independent; this only orders the gallery's "Today".
List<String> seasonalOrder(int month, int day) => switch (month) {
  8 when day >= 25 => ['05', '29'],
  8 => ['29'],
  9 when day >= 21 => ['06', '07', '11', '05'],
  9 => ['05', '23', '24', '07', '06', '11'],
  10 when day <= 3 => ['11'],
  10 => ['28'],
  12 when day < 9 => ['08', '09', '15', '10', '12', '27'],
  12 when day == 9 => ['10', '09', '12'],
  12 when day == 10 => ['12', '09', '26'],
  12 when day <= 13 => ['26', '12', '09'],
  1 when day == 9 || day == 10 => ['13', '14', '15'],
  1 => ['14', '15', '13'],
  7 || 11 => ['15'],
  _ => [],
};

/// Today's card: the season's, Friday's, or a kind word that changes daily.
String todayCard(DateTime now, HijriDate? hijri) {
  final seasonal = hijri == null
      ? const <String>[]
      : seasonalOrder(hijri.month, hijri.day);
  if (now.weekday == DateTime.friday &&
      (seasonal.isEmpty || {'15', '14', '29', '28'}.contains(seasonal.first))) {
    return '01';
  }
  if (seasonal.isNotEmpty) return seasonal.first;
  final day = DateTime.utc(
    now.year,
    now.month,
    now.day,
  ).difference(DateTime.utc(now.year)).inDays;
  return dailyKind[day % dailyKind.length];
}

/// A card's picture at [height], for a page outside the cards' own.
mixin CardPrintPreview<T extends StatefulWidget> on State<T> {
  Widget cardPreview(String id, double height, {String? wording}) => CardPrint(
    id,
    width: height * .8,
    wording: wording,
    radius: context.tokens.radius.sm,
    line: false,
  );
}

bool _large(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(16) > 22;

/// The page's margin: centred up to [cap], clear of a phone's side cutout.
double _gutter(BuildContext context, double cap) {
  final width = MediaQuery.sizeOf(context).width;
  final insets = MediaQuery.paddingOf(context), space = context.tokens.space;
  final own = math.max(0.0, (width - cap) / 2) + space.gutter(width);
  final side = math.max(insets.left, insets.right);
  return side == 0 ? own : math.max(own, side + space.xs);
}

/// The Cards page: today's card in its envelope beside the reader's tree,
/// where every card sent is a blossom, and under them every card there is.
class CardsScreen extends StatefulWidget {
  const CardsScreen({super.key, this.date});
  final DateTime? date;

  @override
  State<CardsScreen> createState() => _CardsScreenState();
}

class _CardsScreenState extends State<CardsScreen>
    with TickerProviderStateMixin {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  final _sky = SkyClock();
  String _query = '';

  late final AnimationController _going;
  TreePlay? _play;

  /// How many cards are in flower.
  int _grown = 0;
  bool _current = false, _treeOpen = false, _inView = true;
  Animation<double>? _entrance;
  Timer? _soon;

  DateTime get _now => widget.date ?? HomeClock.now();

  @override
  void initState() {
    super.initState();
    _grown = SentCards.shown;
    _going = AnimationController(vsync: this)..addListener(_paintGoing);
    _scroll.addListener(_scrolled);
    SentCards.notifier.addListener(_sentOne);
    HomeClock.minutes.addListener(_keepHour);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context);
    final hour = _sky.read(context, _now);
    final play = _play;
    if (play == null) {
      _play = TreePlay(sent: _shelves(), count: _grown.toDouble(), home: hour, still: still)
        // A breath of wind as the page opens.
        ..breeze(.9);
    } else {
      play.still = still;
      _setHour(hour);
    }
    _entrance ??= ModalRoute.of(context)?.animation?..addStatusListener(_entered);
    final current = ModalRoute.isCurrentOf(context) ?? true;
    if (current && !_current) _later();
    _current = current;
  }

  void _entered(AnimationStatus status) {
    if (status == AnimationStatus.completed) _later();
  }

  void _keepHour() {
    if (mounted) _setHour(_sky.read(context, _now));
  }

  void _setHour(double hour) {
    final play = _play!;
    play.home = hour;
    // Nothing moves by itself with reduced motion, so it is simply there.
    if (play.still && play.turning == 0) play.hour = hour;
  }

  List<CardShelf> _shelves() => [for (final c in SentCards.all) c.shelf];

  void _sentOne() {
    if (!mounted) return;
    if (_current) _later();
  }

  /// A card sent since the tree was last seen opens as its page comes
  /// back into view.
  void _later() {
    _soon?.cancel();
    if (SentCards.all.length <= _grown) return;
    _soon = Timer(context.tokens.motion.long, _grow);
  }

  void _grow() {
    if (!mounted || !_current || _treeOpen || _query.isNotEmpty || !(_entrance?.isCompleted ?? true)) return;
    if (_going.isAnimating || SentCards.all.length <= _grown) return;
    final motion = context.tokens.motion;
    unawaited(SentCards.markShown());
    _play!.show(_shelves(), _grown.toDouble());
    final duration = motion.of(context, motion.long * 11.5);
    if (duration == Duration.zero) {
      if (_scroll.hasClients) _scroll.jumpTo(0);
      _going.value = 1;
      return;
    }
    if (_scroll.hasClients && _scroll.offset > 0) {
      unawaited(_scroll.animateTo(0, duration: motion.long, curve: motion.standard));
    }
    _going
      ..duration = duration
      ..forward(from: 0);
  }

  void _paintGoing() {
    growCards(_play!, _going.value, from: _grown);
    if (_going.value >= 1) {
      _grown = _play!.sent.length;
      _later();
    }
  }

  void _scrolled() {
    final view = _scroll.offset < MediaQuery.sizeOf(context).height * .7;
    if (view != _inView) setState(() => _inView = view);
  }

  @override
  void dispose() {
    _soon?.cancel();
    _entrance?.removeStatusListener(_entered);
    HomeClock.minutes.removeListener(_keepHour);
    SentCards.notifier.removeListener(_sentOne);
    _going.dispose();
    _play?.dispose();
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  void _open(String id, {String? wording}) =>
      openCard(context, id, initialWording: wording);

  void _all(CardShelf shelf) => Navigator.of(context).push<void>(
    MaterialPageRoute(builder: (_) => CardShelfPage(shelf: shelf)),
  );

  List<String> _matches(String query) {
    final l = AppLocalizations.of(context)!;
    final f = context.hudaFormat;
    final lang = Localizations.localeOf(context).languageCode;
    return [
      for (final shelf in CardShelf.values)
        for (final id in shelf.ids)
          if ([
            cardPresentation(l, id).$1,
            shelfTitle(l, shelf),
            for (final option in CardWording.available(id))
              for (final r in [option, ?option.supporting]) ...[
                r.arabic,
                ?r.meaning(lang),
                f.localize(r.attribution(lang)),
                r.sourceLineAr,
                r.sourceLineEn,
                f.localize(r.sourceLineAr),
                f.localize(r.sourceLineEn),
              ],
          ].any((value) => _searchKey(value).contains(query)))
            id,
    ];
  }

  void _ask(String value) {
    final before = _searchKey(_query).isEmpty;
    setState(() => _query = value);
    final after = _searchKey(value).isEmpty;
    if (before == after) return;
    // The results start at the top; so does the page that comes back.
    if (_scroll.hasClients) _scroll.jumpTo(0);
    if (after) _later();
  }

  void _openTree(TreeMetrics from, TreeLook look, String today) {
    if (_treeOpen || !_current) return;
    if (_going.isAnimating) _going.value = 1;
    final motion = context.tokens.motion;
    HudaHaptics.light(context);
    final scrolled = _scroll.hasClients ? _scroll.offset : 0.0;
    final themes = InheritedTheme.capture(from: context, to: Navigator.of(context).context);
    final route = PageRouteBuilder<void>(
      transitionDuration: motion.of(context, motion.long * 2.75),
      reverseTransitionDuration: motion.of(context, motion.long * 1.55),
      pageBuilder: (context, open, _) => themes.wrap(TreePage(
        open: open,
        play: _play!,
        look: look,
        from: from,
        scrolled: scrolled,
        today: today,
        date: _now,
        front: (_) => mounted ? _still(from, scrolled, today) : const SizedBox.shrink(),
      )),
    );
    setState(() => _treeOpen = true);
    Navigator.of(context).push(route);
    route.completed.then((_) {
      if (!mounted) return;
      setState(() => _treeOpen = false);
      _grown = _play!.count.floor();
      _play!.place = from.place;
      _later();
    });
  }

  /// The header's front once more, to fade as the scene opens over it.
  Widget _still(TreeMetrics m, double scrolled, String today) => Builder(
    builder: (context) => Stack(
      children: [
        Positioned(
          top: -scrolled,
          left: 0,
          right: 0,
          height: m.height,
          child: Stack(clipBehavior: Clip.none, children: _front(context, m, today, live: false)),
        ),
      ],
    ),
  );

  List<Widget> _front(BuildContext context, TreeMetrics m, String today, {bool live = true}) {
    final l = AppLocalizations.of(context)!;
    final t = context.tokens;
    final theme = Theme.of(context).textTheme;
    final gutter = _gutter(context, _cap(context));
    final at = m.at;
    return [
      if (m.words)
        PositionedDirectional(
          start: gutter,
          top: math.max(m.top + kToolbarHeight + t.space.xs, m.height * .26),
          width: math.max(160, at.dx - m.card.width * (m.spread - 1) / 2 - gutter - t.space.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _TodayWords(id: today, now: _now, onScene: true),
              SizedBox(height: t.space.lg),
              _MakeToday(id: today, onScene: true, live: live, onOpen: () => _open(today)),
            ],
          ),
        )
      else if (_headline(context, m))
        PositionedDirectional(
          start: gutter,
          top: m.top + kToolbarHeight - 6,
          end: gutter,
          child: IgnorePointer(
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.3,
              child: Text(l.cardsTitle, maxLines: 1, style: theme.headlineLarge?.copyWith(color: treeIvory)),
            ),
          ),
        ),
      PositionedDirectional(
        start: at.dx,
        top: at.dy,
        child: ExcludeSemantics(
          child: GestureDetector(
            onTap: live ? () => _open(today) : null,
            child: _Waiting(id: today, m: m, going: _going),
          ),
        ),
      ),
    ];
  }

  /// The page's name stands large in the scene, where nothing else does.
  bool _headline(BuildContext context, TreeMetrics m) =>
      !m.words && MediaQuery.sizeOf(context).height >= 480;

  double _cap(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= 1600 ? 1640 : 1296;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final t = context.tokens;
    final theme = Theme.of(context);
    final now = _now;
    final hijri = cardHijri(now);
    final today = todayCard(now, hijri);
    final size = MediaQuery.sizeOf(context);
    final fold = context.fold;
    final gutter = _gutter(context, _cap(context));
    final query = _searchKey(_query);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    _play!.ramadan = hijri?.month == 9;

    // On a wide window the search stays at hand in the bar.
    final searchInBar =
        size.width >= 840 && size.height >= 480 && !fold.avoided && !_large(context);
    final search = HudaSearchField(
      controller: _search,
      onChanged: _ask,
      // The long hint names examples; large text would cut it.
      hintText: _large(context) || size.width < 340 ? l.cardsSearchShort : l.cardsSearchHint,
    );

    TreeLook look(BuildContext context, TreeMetrics m) => TreeLook(
      tokens: t,
      dark: theme.brightness == Brightness.dark,
      ratio: MediaQuery.devicePixelRatioOf(context),
      page: theme.scaffoldBackgroundColor,
      moonDay: hijri?.day ?? 10,
      mirror: rtl,
      shade: m.words ? 1 : 0,
      shadeTo: .37,
    );

    Widget scene(BuildContext context, TreeMetrics m) {
      final width = MediaQuery.sizeOf(context).width;
      final own = look(context, m);
      return SizedBox(
        height: m.height,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: _Reachable(
                label: l.cardsTree,
                onOpen: () => _openTree(m, own, today),
                child: TreeScene(
                  key: const ValueKey('cards-tree'),
                  play: _play!,
                  look: own,
                  place: m.place,
                  size: Size(width, m.height),
                  live: _current && !_treeOpen && _inView,
                  scrolls: true,
                  onTap: (at, on) {
                    if (!_play!.over(at)) return;
                    if (on == TreeGrip.trunk) _play!.shake();
                    _openTree(m, own, today);
                  },
                ),
              ),
            ),
            ..._front(context, m, today),
          ],
        ),
      );
    }

    Widget bar(double after, {required bool solid, required bool titled}) => Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: _Bar(
        scroll: _scroll,
        gutter: gutter,
        after: after,
        solid: solid,
        titled: titled,
        search: searchInBar ? Padding(padding: EdgeInsetsDirectional.only(end: math.max(0, gutter - t.space.xxs)), child: SizedBox(width: 360, height: 44, child: _Dense(child: search))) : null,
      ),
    );

    final field = SliverToBoxAdapter(
      key: const ValueKey('search'),
      child: Padding(padding: EdgeInsets.symmetric(horizontal: gutter), child: search),
    );
    Widget words(TreeMetrics m) => SliverToBoxAdapter(
      key: const ValueKey('words'),
      child: Padding(
        padding: EdgeInsets.fromLTRB(gutter, t.space.xs, gutter, t.space.md),
        child: _TodayRow(id: today, now: now, onOpen: () => _open(today)),
      ),
    );

    final found = query.isEmpty ? const <String>[] : _matches(query);
    List<Widget> cards() => [
      if (query.isNotEmpty)
        found.isEmpty
            ? SliverToBoxAdapter(child: _NothingFound(onClear: () {
                _search.clear();
                _ask('');
              }))
            : SliverPadding(
                padding: EdgeInsets.fromLTRB(gutter, t.space.md, gutter, t.space.xxl),
                sliver: SliverToBoxAdapter(child: _Results(ids: found, onOpen: _open)),
              )
      else if (size.width >= 600)
        SliverPadding(
          padding: EdgeInsets.fromLTRB(gutter, t.space.xl, gutter, 0),
          sliver: CardRows(onOpen: _open),
        )
      else
        SliverList.list(children: [
          for (final s in CardShelf.values) _Shelf(shelf: s, gutter: gutter, onOpen: _open, onAll: () => _all(s)),
        ]),
      SliverToBoxAdapter(child: SizedBox(height: t.space.xxl + MediaQuery.paddingOf(context).bottom)),
    ];

    final Widget page;
    if (fold.isTabletop) {
      // Things to look at above the fold, controls and the cards below it.
      page = TabletopSplit(
        top: Builder(builder: (context) {
          final m = TreeMetrics.of(context, gutter: gutter, fills: true);
          return Stack(children: [scene(context, m), bar(double.infinity, solid: false, titled: !_headline(context, m))]);
        }),
        bottom: Builder(builder: (context) {
          return CustomScrollView(slivers: [
            SliverToBoxAdapter(child: SizedBox(height: t.space.md)),
            if (!TreeMetrics.wordsOnTable(context) && query.isEmpty) words(TreeMetrics.of(context, gutter: gutter)),
            field,
            ...cards(),
          ]);
        }),
      );
    } else {
      final m = TreeMetrics.of(context, gutter: gutter);
      final split = fold.avoided && fold.splitsHorizontally;
      final searching = query.isNotEmpty;
      page = Stack(
        children: [
          CustomScrollView(
            controller: _scroll,
            slivers: [
              if (searching)
                SliverToBoxAdapter(key: const ValueKey('under'), child: SizedBox(height: m.top + kToolbarHeight + t.space.sm))
              else
                SliverToBoxAdapter(key: const ValueKey('scene'), child: scene(context, m)),
              if (split && !searching)
                SliverToBoxAdapter(
                  key: const ValueKey('pages'),
                  child: _TwoPages(
                    fold: fold,
                    gutter: gutter,
                    near: _TodayRow(id: today, now: now, stack: true, onOpen: () => _open(today)),
                    far: search,
                  ),
                )
              else ...[
                if (!m.words && !searching) words(m),
                if (!searchInBar) field,
              ],
              ...cards(),
            ],
          ),
          bar(m.height - m.top - 150, solid: searching, titled: !_headline(context, m)),
        ],
      );
    }
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: HudaSystemUi.over(top: Brightness.dark, bottom: theme.brightness),
      child: HudaChromeFrame(
        leading: Navigator.of(context).canPop() ? const BackButton() : null,
        columnForeground: treeIvory,
        child: Scaffold(body: page),
      ),
    );
  }
}

/// Opens the tree for a keyboard and a screen reader, as a tap on it does.
class _Reachable extends StatefulWidget {
  const _Reachable({required this.label, required this.onOpen, required this.child});
  final String label;
  final VoidCallback onOpen;
  final Widget child;
  @override
  State<_Reachable> createState() => _ReachableState();
}

class _ReachableState extends State<_Reachable> {
  bool _focused = false;
  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      button: true,
      label: widget.label,
      onTap: widget.onOpen,
      child: FocusableActionDetector(
        actions: {ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => widget.onOpen())},
        onShowFocusHighlight: (v) => setState(() => _focused = v),
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            border: _focused ? Border.all(color: treeIvory, width: t.stroke.fine * 2) : null,
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

/// The page's bar: clear over the scene, solid once the scene has gone.
class _Bar extends StatelessWidget {
  const _Bar({required this.scroll, required this.gutter, required this.after, required this.solid, required this.titled, this.search});
  final ScrollController scroll;
  final double gutter, after;

  /// [titled] keeps the title on it over the scene too.
  final bool solid, titled;
  final Widget? search;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final t = context.tokens;
    final insets = MediaQuery.paddingOf(context);
    final side = HudaChromeFrame.hasSideChrome(context);
    final back = Navigator.of(context).canPop() && !side;
    final title = MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.5,
      child: Text(l.cardsTitle, maxLines: 1, style: Theme.of(context).textTheme.titleLarge?.copyWith(color: treeIvory)),
    );
    return ListenableBuilder(
      listenable: scroll,
      builder: (context, search) {
        final gone = solid ? 1.0 : ((scroll.hasClients && after.isFinite ? scroll.offset - after : 0) / 70).clamp(0.0, 1.0);
        final ground = t.pureBlack ? Colors.black : t.chrome;
        return ColoredBox(
          color: ground.withValues(alpha: gone),
          child: SizedBox(
            height: insets.top + kToolbarHeight,
            child: Padding(
              padding: EdgeInsets.only(top: insets.top, left: insets.left + t.space.xxs, right: insets.right + t.space.xxs),
              child: Row(
                children: [
                  if (back) const BackButton(color: treeIvory),
                  SizedBox(width: back ? t.space.xs : math.max(0, gutter - insets.left - t.space.xxs)),
                  ExcludeSemantics(excluding: !titled && gone < 1, child: Opacity(opacity: titled ? 1 : gone, child: title)),
                  const Spacer(),
                  ?search,
                ],
              ),
            ),
          ),
        );
      },
      child: search,
    );
  }
}

/// The search field, a little lower, for the bar.
class _Dense extends StatelessWidget {
  const _Dense({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return IconTheme(
      data: IconThemeData(color: theme.colorScheme.onSurfaceVariant),
      child: Theme(
        data: theme.copyWith(inputDecorationTheme: theme.inputDecorationTheme.copyWith(isDense: true, contentPadding: EdgeInsets.zero)),
        child: child,
      ),
    );
  }
}

/// Today's card in its envelope. When a card has been sent, it goes back
/// in and is sealed, and its light sets out for the tree.
class _Waiting extends StatefulWidget {
  const _Waiting({required this.id, required this.m, required this.going});
  final String id;
  final TreeMetrics m;
  final AnimationController going;
  @override
  State<_Waiting> createState() => _WaitingState();
}

class _WaitingState extends State<_Waiting> {
  late final Animation<double> _arrival = widget.going.drive(_Reopening());
  @override
  Widget build(BuildContext context) {
    final mood = cardPresentation(AppLocalizations.of(context)!, widget.id).$2.mood;
    return CardArrivalStage(
      arrival: _arrival,
      size: widget.m.card,
      paper: CardPaper(ground: mood.base, edge: mood.edge, gold: mood.gold),
      spread: widget.m.spread,
      dress: EnvelopeDress.of(widget.id),
      radius: CardPrint.corner(context.tokens, widget.m.card.width),
      child: CardPrint(widget.id, width: widget.m.card.width, line: false),
    );
  }
}

/// Out, in and sealed, then out again.
class _Reopening extends Animatable<double> {
  @override
  double transform(double t) {
    if (t <= 0 || t >= 1) return 1;
    return t < .5 ? math.max(0, 1 - t / .27) : ((t - .78) / .22).clamp(0.0, 1.0);
  }
}

class _TodayWords extends StatelessWidget {
  const _TodayWords({required this.id, required this.now, this.onScene = false});
  final String id;
  final DateTime now;

  /// On the painted scene, not on the page.
  final bool onScene;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final t = context.tokens;
    final theme = Theme.of(context);
    final f = context.hudaFormat;
    final HijriDate? hijri = cardHijri(now);
    final eyebrow = switch (id) {
      '01' => '${l.cardsToday} · ${f.weekday(now)}',
      _ when CardShelf.of(id) == CardShelf.kind || hijri == null => l.cardsToday,
      _ => '${l.cardsToday} · ${f.number(hijri.day)} ${hijriMonthName(l, hijri.month)}',
    };
    final title = cardPresentation(l, id).$1;
    final line = switch (id) {
      '01' => l.cardsSalawat,
      '06' => l.cardsNight,
      '08' => l.cardsDeeds,
      _ => null,
    };
    final short = MediaQuery.sizeOf(context).height < 480;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        HudaEyebrow(eyebrow, color: onScene ? t.gilt : null),
        SizedBox(height: t.space.xxs),
        Text(title, style: (!onScene ? theme.textTheme.titleLarge : short ? theme.textTheme.headlineSmall : theme.textTheme.displaySmall)?.copyWith(color: onScene ? treeIvory : null)),
        // Some languages name the card with the same words as the line.
        if (line != null && line != title)
          Text(line, style: (onScene ? theme.textTheme.bodyLarge : theme.textTheme.bodySmall)?.copyWith(color: onScene ? treeIvory.withValues(alpha: .84) : theme.colorScheme.onSurfaceVariant)),
      ],
    );
  }
}

class _MakeToday extends StatelessWidget {
  const _MakeToday({required this.id, required this.onOpen, this.onScene = false, this.live = true});
  final String id;
  final VoidCallback onOpen;
  final bool onScene, live;
  @override
  Widget build(BuildContext context) => FilledButton(
    key: live ? ValueKey('today-$id') : null,
    style: onScene ? treeButton(context.tokens) : null,
    onPressed: onOpen,
    child: Text(AppLocalizations.of(context)!.cardsMakeThis, textAlign: TextAlign.center),
  );
}

/// Today's words and their button on the page, under the scene.
class _TodayRow extends StatelessWidget {
  const _TodayRow({required this.id, required this.now, required this.onOpen, this.stack = false});
  final String id;
  final DateTime now;
  final VoidCallback onOpen;
  final bool stack;
  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final words = _TodayWords(id: id, now: now);
    final button = _MakeToday(id: id, onOpen: onOpen);
    if (stack || _large(context) || MediaQuery.sizeOf(context).width < 350) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [words, SizedBox(height: t.space.md), button]);
    }
    return Row(children: [Expanded(child: words), SizedBox(width: t.space.sm), Flexible(flex: 0, child: button)]);
  }
}

/// A book or a hinge: nothing crosses the fold.
class _TwoPages extends StatelessWidget {
  const _TwoPages({required this.fold, required this.gutter, required this.near, required this.far});
  final FoldInfo fold;
  final double gutter;
  final Widget near, far;
  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final width = MediaQuery.sizeOf(context).width;
    Widget page(Widget child) => Padding(padding: EdgeInsets.fromLTRB(gutter, context.tokens.space.md, gutter, 0), child: child);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: rtl ? width - fold.end : fold.start, child: page(near)),
        SizedBox(width: fold.end - fold.start),
        Expanded(child: page(far)),
      ],
    );
  }
}

/// Phones: one moment, its cards side by side.
class _Shelf extends StatelessWidget {
  const _Shelf({required this.shelf, required this.gutter, required this.onOpen, required this.onAll});
  final CardShelf shelf;
  final double gutter;
  final OpenCard onOpen;
  final VoidCallback onAll;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final th = Theme.of(context);
    final f = context.hudaFormat;
    final l = AppLocalizations.of(context)!;
    final scale = MediaQuery.textScalerOf(context).scale(15) / 15;
    // Two and a half cards: the cut one says there is more.
    final tile = AdaptiveGrid.tileWidth(context, ((MediaQuery.sizeOf(context).width - gutter) / 2.55 - t.space.sm).clamp(124.0, 168.0));
    final title = shelfTitle(l, shelf);
    return Column(
      key: ValueKey('shelf-${shelf.name}'),
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(height: t.space.sm),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: gutter - t.space.xs),
          child: Semantics(
            button: true,
            child: InkWell(
              key: ValueKey('all-$title'),
              borderRadius: BorderRadius.circular(t.radius.md),
              onTap: onAll,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(t.space.xs, t.space.xxs, t.space.xs, t.space.sm),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 66,
                        height: 44,
                        child: CustomPaint(painter: MomentEnvelope(EnvelopeInk.of(t, night: th.brightness == Brightness.dark, dress: EnvelopeDress.shelf(shelf)))),
                      ),
                      SizedBox(width: t.space.sm),
                      Flexible(child: Text(title, style: th.textTheme.titleMedium)),
                      SizedBox(width: t.space.xs),
                      Text(f.number(shelf.ids.length), style: th.textTheme.labelMedium?.copyWith(color: th.colorScheme.onSurfaceVariant)),
                      Icon(Icons.chevron_right_rounded, size: 22, color: th.colorScheme.onSurfaceVariant),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        SizedBox(
          height: tile * 1.25 + t.space.xs + math.max(40 * scale, cardNamesHeight(context, shelf.ids, tile)),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: gutter),
            itemCount: shelf.ids.length,
            separatorBuilder: (_, _) => SizedBox(width: t.space.sm),
            itemBuilder: (_, i) => CardTile(id: shelf.ids[i], width: tile, onOpen: onOpen),
          ),
        ),
      ],
    );
  }
}

class _Results extends StatelessWidget {
  const _Results({required this.ids, required this.onOpen});
  final List<String> ids;
  final OpenCard onOpen;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final t = context.tokens;
    final th = Theme.of(context);
    final f = context.hudaFormat;
    final lang = Localizations.localeOf(context).languageCode;
    final quiet = th.textTheme.bodySmall?.copyWith(color: th.colorScheme.onSurfaceVariant);
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= 560;
      final gap = t.space.md;
      final n = AdaptiveGrid.columns(
        width: box.maxWidth,
        minTileWidth: AdaptiveGrid.tileWidth(context, box.maxWidth >= 1100 ? 186 : 160),
        spacing: gap,
        maxColumns: 8,
      );
      final tile = (box.maxWidth - gap * (n - 1)) / n;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(f.localize(l.cardsCount(ids.length)), style: th.textTheme.labelMedium?.copyWith(color: th.colorScheme.onSurfaceVariant)),
          SizedBox(height: wide ? t.space.md : t.space.xs),
          if (wide)
            Wrap(
              spacing: gap,
              runSpacing: t.space.lg,
              children: [
                for (final id in ids)
                  KeyedSubtree(key: ValueKey('result-$id'), child: CardTile(id: id, width: tile - .01, onOpen: onOpen)),
              ],
            )
          else
            for (final id in ids)
              Padding(
                padding: EdgeInsets.only(bottom: t.space.xs),
                child: HudaCard(
                  key: ValueKey('result-$id'),
                  onTap: () => onOpen(id),
                  padding: EdgeInsets.all(t.space.sm),
                  child: Row(children: [
                    ExcludeSemantics(child: CardPrint(id, width: 76)),
                    SizedBox(width: t.space.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(cardPresentation(l, id).$1, style: th.textTheme.titleMedium),
                          SizedBox(height: t.space.xxs),
                          Text(shelfTitle(l, CardShelf.of(id)), style: quiet),
                          Text(f.localize(CardWording.available(id).first.attribution(lang)), style: quiet),
                        ],
                      ),
                    ),
                  ]),
                ),
              ),
        ],
      );
    });
  }
}

/// Nothing found: the envelope, open and empty.
class _NothingFound extends StatelessWidget {
  const _NothingFound({required this.onClear});
  final VoidCallback onClear;
  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l = AppLocalizations.of(context)!;
    return Padding(
      padding: EdgeInsets.fromLTRB(t.space.xl, t.space.huge, t.space.xl, t.space.xl),
      child: Column(children: [
        CustomPaint(size: const Size(150, 158), painter: EnvelopeMark(EnvelopeInk.of(t), card: false)),
        SizedBox(height: t.space.lg),
        Text(l.cardsNoMatch, style: Theme.of(context).textTheme.titleLarge),
        SizedBox(height: t.space.md),
        FilledButton(onPressed: onClear, child: Text(l.athkarClearSearch)),
      ]),
    );
  }
}

/// A moment's own page: its cards large, then the other moments.
class CardShelfPage extends StatelessWidget {
  const CardShelfPage({super.key, required this.shelf});
  final CardShelf shelf;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final t = context.tokens;
    final th = Theme.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final fold = context.fold;
    final gutter = _gutter(context, 1296);
    final gap = width >= 600 ? t.space.lg : t.space.md;
    final min = AdaptiveGrid.tileWidth(context, width >= 840 ? 230 : width >= 600 ? 220 : 136);
    final others = [for (final s in CardShelf.values) if (s != shelf) s];
    return HudaScaffold(
      title: shelfTitle(l, shelf),
      leading: const BackButton(),
      body: CustomScrollView(slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(gutter, t.space.xs, gutter, t.space.xl),
          sliver: SliverLayoutBuilder(builder: (context, box) {
            final hinge = fold.splitsHorizontally ? fold.end - fold.start : 0.0;
            final fit = AdaptiveGrid.columns(width: box.crossAxisExtent - hinge, minTileWidth: min, spacing: gap, maxColumns: 4, preferEven: fold.hasFold);
            // As many in a row as leaves the last row full.
            var n = fit;
            if (width >= 600 && !fold.hasFold) {
              int blank(int n) => (n - shelf.ids.length % n) % n;
              for (final c in [fit + 1, if (width >= 1200) fit + 2]) {
                if (blank(c) < blank(n)) n = c;
              }
            }
            final tile = (box.crossAxisExtent - hinge - gap * (n - 1)) / n;
            return SliverList.builder(
              itemCount: (shelf.ids.length / n).ceil(),
              itemBuilder: (_, r) => Padding(
                padding: EdgeInsets.only(top: r == 0 ? 0 : gap),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var c = 0; c < n && r * n + c < shelf.ids.length; c++) ...[
                      if (c > 0) SizedBox(width: gap + (hinge > 0 && c == n ~/ 2 ? hinge : 0)),
                      CardTile(
                        id: shelf.ids[r * n + c],
                        width: tile,
                        onOpen: (id, {wording}) => openCard(context, id, initialWording: wording),
                        style: tile > 200 ? th.textTheme.titleMedium : null,
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(bottom: t.space.xxl + MediaQuery.paddingOf(context).bottom),
            child: _Others(others: others, gutter: gutter),
          ),
        ),
      ]),
    );
  }
}

/// The other moments, sealed, in one row: all of them where they fit,
/// scrolling on a phone.
class _Others extends StatelessWidget {
  const _Others({required this.others, required this.gutter});
  final List<CardShelf> others;
  final double gutter;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final t = context.tokens;
    return LayoutBuilder(builder: (context, box) {
      final room = box.maxWidth - gutter * 2;
      final gap = room >= 900 ? t.space.md : t.space.sm;
      final fit = (room - gap * (others.length - 1)) / others.length;
      final min = AdaptiveGrid.tileWidth(context, 138);
      final w = fit >= min ? fit : AdaptiveGrid.tileWidth(context, 176);
      final th = Theme.of(context);
      // The name sits under the envelope, as it does under a card, so the
      // seal stays clear and a long name has room for a second line.
      Widget envelope(CardShelf s) => SizedBox(
        width: w,
        child: Semantics(
          button: true,
          child: HudaPressable(
            child: InkWell(
              key: ValueKey('all-${shelfTitle(l, s)}'),
              borderRadius: BorderRadius.circular(t.radius.sm),
              onTap: () => Navigator.of(context).pushReplacement(
                MaterialPageRoute<void>(builder: (_) => CardShelfPage(shelf: s)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: w, height: w * .64, child: CustomPaint(painter: MomentEnvelope(EnvelopeInk.of(t, night: th.brightness == Brightness.dark, dress: EnvelopeDress.shelf(s)), rtl: Directionality.of(context) == TextDirection.rtl))),
                  SizedBox(height: t.space.xs),
                  Text(shelfTitle(l, s), style: th.textTheme.titleSmall),
                  Text(
                    context.hudaFormat.localize(l.cardsCount(s.ids.length)),
                    style: th.textTheme.labelMedium?.copyWith(color: th.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: gutter),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final (i, s) in others.indexed) ...[if (i > 0) SizedBox(width: gap), envelope(s)],
        ]),
      );
    });
  }
}

