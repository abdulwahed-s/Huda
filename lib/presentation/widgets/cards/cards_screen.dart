import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:hijri_plus/hijri_plus.dart'
    show HijriDate, UnsupportedCalendarDateError;
import 'package:huda/core/layout/adaptive_layout.dart';
import 'package:huda/core/layout/fold.dart';
import 'package:huda/core/layout/tabletop_split.dart';
import 'package:huda/core/services/share_font_service.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/core/utils/hijri_date_utils.dart';
import 'package:huda/data/models/cards/card_shelves.dart';
import 'package:huda/data/models/cards/card_wording.dart';
import 'package:huda/l10n/app_localizations.dart';
import '../design/huda_app_bars.dart';
import '../design/huda_motion.dart';
import '../design/huda_search_field.dart';
import '../design/huda_states.dart';
import '../design/huda_surfaces.dart';
import '../share/share_image_capture.dart';
import '../share/share_pagination.dart';
import '../share/share_series.dart';
import '../share/styles/print_style.dart';
import 'card_editor.dart';
import 'cards_identity.dart';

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
  final kind = dailyKind;
  final day = DateTime.utc(
    now.year,
    now.month,
    now.day,
  ).difference(DateTime.utc(now.year)).inDays;
  return kind[day % kind.length];
}

/// Card thumbnails, rendered once per card, style and language and shared
/// by every view of the gallery.
mixin CardPrintPreview<T extends StatefulWidget> on State<T> {
  static final _prints = <String, Future<Uint8List?>>{};
  static Future<void> _queue = Future.value();

  Widget cardPreview(String id, double height, {String? wording}) {
    final options = CardWording.available(id);
    final card = cardContent(
      context,
      options.firstWhere((w) => w.id == wording, orElse: () => options.first),
    );
    final base = cardPresentation(AppLocalizations.of(context)!, id).$2;
    final style = PrintStyle(
      base.design,
      base.mood,
      loaded: ShareFont.values.where(ShareFontService.instance.ready).toSet(),
    );
    final key = '${card.cacheKey}/${style.id}/${style.loaded}';
    final tokens = context.tokens;
    if (_prints.length > 96) _prints.clear();
    return SizedBox(
      width: height * .8,
      height: height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(tokens.radius.sm),
        child: FutureBuilder<Uint8List?>(
          future: _prints.putIfAbsent(key, () {
            final request = _queue.then<Uint8List?>((_) async {
              if (!mounted) {
                _prints.remove(key);
                return null;
              }
              try {
                final layout = await measureShareSeries(
                  context: context,
                  style: style,
                  content: card,
                  format: id == '15' ? ShareFormat.card : ShareFormat.post,
                );
                if (!mounted) {
                  _prints.remove(key);
                  return null;
                }
                if (layout.tooLong) return null;
                return await ShareImageCapture.capturePng(
                  context: context,
                  card: layout.page(style, card, 0),
                  width: 360,
                  pixelRatio: .9,
                );
              } catch (_) {
                _prints.remove(key);
                return null;
              }
            });
            _queue = request.then((_) {});
            return request;
          }),
          builder: (_, snapshot) => HudaStateSwitcher(
            stateKey: snapshot.hasData,
            child: snapshot.hasData
                ? Image.memory(
                    snapshot.data!,
                    key: const ValueKey('print'),
                    width: height * .8,
                    height: height,
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter,
                    excludeFromSemantics: true,
                  )
                : ColoredBox(
                    key: const ValueKey('placeholder'),
                    color: style.mood.base,
                    child: Center(
                      child: CustomPaint(
                        size: Size.square(math.min(42, height * .3)),
                        painter: Envelope.ink(style.mood.gold),
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class CardsScreen extends StatefulWidget {
  const CardsScreen({super.key, this.date});
  final DateTime? date;

  static const maxContentWidth = 1180.0;

  @override
  State<CardsScreen> createState() => _CardsScreenState();
}

class _CardsScreenState extends State<CardsScreen> with CardPrintPreview {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _open(String id, {String? wording}) =>
      openCard(context, id, initialWording: wording);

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

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final t = context.tokens;
    final now = widget.date ?? DateTime.now();
    HijriDate? hijri;
    try {
      hijri = hijriDateFromDateTime(now);
    } on UnsupportedCalendarDateError {
      // An out-of-table clock must not hide the ordinary collection.
    }
    final today = todayCard(now, hijri);
    final width = MediaQuery.sizeOf(context).width;
    final fold = context.fold;
    final book = fold.avoided && fold.splitsHorizontally;
    final gutter = book
        ? t.space.gutter(width / 2)
        : math.max(0.0, (width - CardsScreen.maxContentWidth) / 2) +
              t.space.gutter(width);
    final tile = AdaptiveGrid.tileWidth(
      context,
      width >= 1200
          ? 168
          : width >= 600
          ? 144
          : 120,
    );
    final query = _searchKey(_query);

    final search = HudaSearchField(
      controller: _search,
      onChanged: (value) => setState(() => _query = value),
      hintText: l.cardsSearchHint,
    );
    final empty = HudaEmptyState(
      identity: cardsIdentity,
      title: l.cardsNoMatch,
      actionLabel: l.athkarClearSearch,
      onAction: () => setState(() {
        _search.clear();
        _query = '';
      }),
    );
    final todayTile = _TodayCard(
      id: today,
      now: now,
      hijri: hijri,
      wide: width >= 840 && !book,
      preview: cardPreview,
      onOpen: () => _open(today),
    );
    final recent = ValueListenableBuilder<List<String>>(
      valueListenable: RecentCards.notifier,
      builder: (context, wordings, _) => wordings.isEmpty
          ? const SizedBox.shrink()
          : _ShelfRow(
              key: const ValueKey('shelf-recent'),
              title: l.cardsRecent,
              ids: [for (final w in wordings) w.substring(0, 2)],
              wordings: wordings,
              tile: tile * .9,
              gutter: book || width >= 840 ? 0 : gutter,
              preview: cardPreview,
              onOpen: _open,
            ),
    );
    List<Widget> shelves(double pad) => [
      for (final shelf in CardShelf.values)
        _ShelfRow(
          key: ValueKey('shelf-${shelf.name}'),
          title: shelfTitle(l, shelf),
          ids: shelf.ids,
          tile: tile,
          gutter: pad,
          preview: cardPreview,
          onOpen: _open,
          onAll: () => Navigator.of(context).push<void>(
            MaterialPageRoute(builder: (_) => CardShelfPage(shelf: shelf)),
          ),
        ),
    ];
    Widget results(double pad) {
      final ids = _matches(query);
      if (ids.isEmpty) {
        // Inside a column the empty state needs a height; the sliver layout
        // fills the rest of the page instead (below). Same height as the
        // Athkar and Hadith empty searches.
        return SizedBox(height: 300, child: empty);
      }
      return Padding(
        padding: EdgeInsets.fromLTRB(pad, t.space.md, pad, 0),
        child: _Results(ids: ids, preview: cardPreview, onOpen: _open),
      );
    }

    Widget landing(List<Widget> slivers, {bool wide = true}) => HudaDrawIn(
      duration: t.motion.long * 2.5,
      curve: Curves.linear,
      builder: (context, draw) => HudaLandingScaffold(
        leading: Navigator.of(context).canPop() ? const BackButton() : null,
        eyebrow: l.cardsEyebrow,
        title: l.cardsTitle,
        art: (style) => Envelope(style, draw: draw),
        contentMaxWidth: wide ? CardsScreen.maxContentWidth : null,
        slivers: slivers,
      ),
    );

    if (fold.isTabletop) {
      // Tabletop: things to look at above the fold (today's card), controls
      // below it (the search, then the shelves or the results).
      return TabletopSplit(
        top: landing([
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                gutter,
                t.space.md,
                gutter,
                t.space.lg,
              ),
              child: todayTile,
            ),
          ),
        ]),
        bottom: ListView(
          padding: EdgeInsets.only(top: t.space.md, bottom: t.space.xxl),
          children: [
            Padding(
              padding: EdgeInsets.symmetric(horizontal: gutter),
              child: search,
            ),
            if (query.isEmpty) ...[recent, ...shelves(gutter)],
            if (query.isNotEmpty) results(gutter),
          ],
        ),
      );
    }

    final List<Widget> slivers;
    if (book) {
      // A book or a hinge: the search, today and recent cards on the
      // leading page, the shelves on the trailing one.
      final rtl = Directionality.of(context) == TextDirection.rtl;
      final leadingWidth = rtl ? width - fold.end : fold.start;
      final trailingWidth = width - (fold.end - fold.start) - leadingWidth;
      final lead = SizedBox(
        width: leadingWidth,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: gutter),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: t.space.md),
              search,
              SizedBox(height: t.space.md),
              todayTile,
              recent,
            ],
          ),
        ),
      );
      final trail = SizedBox(
        width: trailingWidth,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: query.isEmpty
              ? [SizedBox(height: t.space.md), ...shelves(gutter)]
              : [results(gutter)],
        ),
      );
      slivers = [
        SliverToBoxAdapter(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              lead,
              SizedBox(width: fold.end - fold.start),
              trail,
            ],
          ),
        ),
        SliverToBoxAdapter(child: SizedBox(height: t.space.xxl)),
      ];
    } else {
      slivers = [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(gutter, t.space.md, gutter, 0),
            child: search,
          ),
        ),
        if (query.isNotEmpty && _matches(query).isEmpty)
          SliverFillRemaining(hasScrollBody: true, child: empty)
        else if (query.isNotEmpty)
          SliverToBoxAdapter(child: results(gutter))
        else ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(gutter, t.space.md, gutter, 0),
              child: width >= 840
                  ? IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(width: 600, child: todayTile),
                          SizedBox(width: t.space.lg),
                          Expanded(child: recent),
                        ],
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [todayTile],
                    ),
            ),
          ),
          if (width < 840) SliverToBoxAdapter(child: recent),
          SliverList.list(children: shelves(gutter)),
          SliverToBoxAdapter(child: SizedBox(height: t.space.xxl)),
        ],
      ];
    }

    return landing(slivers, wide: !book);
  }
}

typedef _Preview = Widget Function(String id, double height, {String? wording});

class _TodayCard extends StatelessWidget {
  const _TodayCard({
    required this.id,
    required this.now,
    required this.hijri,
    required this.wide,
    required this.preview,
    required this.onOpen,
  });
  final String id;
  final DateTime now;
  final HijriDate? hijri;
  final bool wide;
  final _Preview preview;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final t = context.tokens;
    final theme = Theme.of(context);
    final f = context.hudaFormat;
    final hijri = this.hijri;
    final eyebrow = switch (id) {
      '01' => '${l.cardsToday} · ${f.weekday(now)}',
      _ when CardShelf.of(id) == CardShelf.kind || hijri == null =>
        l.cardsToday,
      _ =>
        '${l.cardsToday} · ${f.number(hijri.day)} ${hijriMonthName(l, hijri.month)}',
    };
    final title = cardPresentation(l, id).$1;
    final line = switch (id) {
      '01' => l.cardsSalawat,
      '06' => l.cardsNight,
      '08' => l.cardsDeeds,
      _ => null,
    };
    final siblings = [
      for (final other in CardShelf.of(id).ids)
        if (other != id) other,
    ].take(2).toList();
    final ph = wide ? 210.0 : 136.0;
    final fan = ExcludeSemantics(
      child: SizedBox(
        width: ph * .8 + ph * .34,
        height: ph + t.space.sm,
        child: Stack(
          alignment: Alignment.center,
          children: [
            for (final (i, other) in siblings.indexed)
              Transform.translate(
                key: ValueKey(other),
                offset: Offset((i == 0 ? -1 : 1) * ph * .1, ph * .02),
                child: Transform.rotate(
                  angle: (i == 0 ? -1 : 1) * .15,
                  child: preview(other, ph * .9),
                ),
              ),
            preview(id, ph),
          ],
        ),
      ),
    );
    final button = FilledButton.icon(
      key: ValueKey('today-$id'),
      onPressed: onOpen,
      icon: const Icon(Icons.edit_outlined),
      label: Text(l.cardsMakeThis),
    );
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        HudaEyebrow(eyebrow, color: t.ornament),
        SizedBox(height: t.space.xs),
        Text(
          title,
          style: wide
              ? theme.textTheme.headlineMedium
              : theme.textTheme.headlineSmall,
        ),
        // Some languages name the card with the same words as the line.
        if (line != null && line != title) ...[
          SizedBox(height: t.space.xxs),
          Text(
            line,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        if (wide) ...[SizedBox(height: t.space.md), button],
      ],
    );
    final stack =
        MediaQuery.textScalerOf(context).scale(16) > 24 ||
        MediaQuery.sizeOf(context).width < 340;
    return HudaCard(
      padding: EdgeInsets.all(wide ? t.space.xl : t.space.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (stack) ...[
            Center(child: fan),
            SizedBox(height: t.space.md),
            words,
          ] else
            Row(
              children: [
                Expanded(child: words),
                SizedBox(width: t.space.sm),
                fan,
              ],
            ),
          if (!wide) ...[SizedBox(height: t.space.md), button],
        ],
      ),
    );
  }
}

/// One card: its print and title. The whole tile opens the card maker.
class _CardTile extends StatelessWidget {
  const _CardTile({
    required this.id,
    required this.width,
    required this.preview,
    required this.onOpen,
    this.wording,
  });
  final String id;
  final String? wording;
  final double width;
  final _Preview preview;
  final void Function(String id, {String? wording}) onOpen;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final t = context.tokens;
    final title = cardPresentation(l, id).$1;
    return Semantics(
      button: true,
      label: title,
      child: InkWell(
        key: ValueKey('card-$id'),
        borderRadius: BorderRadius.circular(t.radius.md),
        onTap: () => onOpen(id, wording: wording),
        child: ExcludeSemantics(
          child: SizedBox(
            width: width,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                DecoratedBox(
                  position: DecorationPosition.foreground,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(t.radius.sm),
                    border: Border.all(
                      color: Theme.of(context).colorScheme.outlineVariant,
                      width: t.stroke.hairline,
                    ),
                  ),
                  child: preview(id, width * 1.25, wording: wording),
                ),
                SizedBox(height: t.space.xs),
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ShelfRow extends StatelessWidget {
  const _ShelfRow({
    super.key,
    required this.title,
    required this.ids,
    required this.tile,
    required this.gutter,
    required this.preview,
    required this.onOpen,
    this.wordings,
    this.onAll,
  });
  final String title;
  final List<String> ids;
  final List<String>? wordings;
  final double tile, gutter;
  final _Preview preview;
  final void Function(String id, {String? wording}) onOpen;
  final VoidCallback? onAll;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final theme = Theme.of(context);
    final f = context.hudaFormat;
    final l = AppLocalizations.of(context)!;
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final heading = Row(
      children: [
        Flexible(child: Text(title, style: theme.textTheme.titleMedium)),
        SizedBox(width: t.space.xs),
        Text(
          f.localize(l.cardsCount(ids.length)),
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
    final onAll = this.onAll;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            math.max(0, gutter - t.space.xxs),
            t.space.lg,
            math.max(0, gutter - t.space.xxs),
            t.space.xxs,
          ),
          child: onAll == null
              ? Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: t.space.xxs,
                    vertical: t.space.xs,
                  ),
                  child: heading,
                )
              : Semantics(
                  button: true,
                  child: InkWell(
                    key: ValueKey('all-$title'),
                    borderRadius: BorderRadius.circular(t.radius.md),
                    onTap: onAll,
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: t.space.xxs,
                        vertical: t.space.xs,
                      ),
                      child: Row(
                        children: [
                          Expanded(child: heading),
                          // Mirrors itself in RTL (matchTextDirection).
                          Icon(
                            Icons.chevron_right_rounded,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
        ),
        SizedBox(
          height: tile * 1.25 + t.space.xs + 44 * scale + t.space.xs,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: gutter),
            itemCount: ids.length,
            separatorBuilder: (_, _) => SizedBox(width: t.space.sm),
            itemBuilder: (_, i) => _CardTile(
              id: ids[i],
              wording: wordings?[i],
              width: tile,
              preview: preview,
              onOpen: onOpen,
            ),
          ),
        ),
      ],
    );
  }
}

class _Results extends StatelessWidget {
  const _Results({
    required this.ids,
    required this.preview,
    required this.onOpen,
  });
  final List<String> ids;
  final _Preview preview;
  final void Function(String id, {String? wording}) onOpen;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final t = context.tokens;
    final theme = Theme.of(context);
    final f = context.hudaFormat;
    final lang = Localizations.localeOf(context).languageCode;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            f.localize(l.cardsCount(ids.length)),
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        for (final id in ids) ...[
          SizedBox(height: t.space.xs),
          Builder(
            builder: (context) {
              final w = CardWording.available(id).first;
              return HudaCard(
                key: ValueKey('result-$id'),
                onTap: () => onOpen(id),
                padding: EdgeInsets.all(t.space.sm),
                child: Row(
                  children: [
                    ExcludeSemantics(child: preview(id, 80)),
                    SizedBox(width: t.space.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            cardPresentation(l, id).$1,
                            style: theme.textTheme.titleSmall,
                          ),
                          SizedBox(height: t.space.xxs),
                          Text(
                            w.arabic,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            locale: const Locale('ar'),
                            textDirection: TextDirection.rtl,
                            style: context.type.arabicLabel,
                          ),
                          Text(
                            f.localize(w.attribution(lang)),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ],
    );
  }
}

/// Every card on one shelf, in a grid.
class CardShelfPage extends StatefulWidget {
  const CardShelfPage({super.key, required this.shelf});
  final CardShelf shelf;
  @override
  State<CardShelfPage> createState() => _CardShelfPageState();
}

class _CardShelfPageState extends State<CardShelfPage> with CardPrintPreview {
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final t = context.tokens;
    final ids = widget.shelf.ids;
    final width = MediaQuery.sizeOf(context).width;
    final gutter = t.space.gutter(width);
    final minTile = AdaptiveGrid.tileWidth(context, width >= 1200 ? 168 : 136);
    return HudaScaffold(
      title: shelfTitle(l, widget.shelf),
      leading: const BackButton(),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              gutter,
              t.space.xs,
              gutter,
              t.space.xxl,
            ),
            sliver: SliverLayoutBuilder(
              builder: (context, box) {
                final fold = context.fold;
                final gap = fold.splitsHorizontally
                    ? fold.end - fold.start
                    : 0.0;
                final columns = AdaptiveGrid.columns(
                  width: box.crossAxisExtent - gap,
                  minTileWidth: minTile,
                  spacing: t.space.md,
                  preferEven: fold.hasFold,
                );
                final tile =
                    (box.crossAxisExtent - gap - t.space.md * (columns - 1)) /
                    columns;
                return SliverAdaptiveGrid(
                  minTileWidth: minTile,
                  spacing: t.space.md,
                  itemCount: ids.length,
                  equalHeights: false,
                  itemBuilder: (context, i) => _CardTile(
                    id: ids[i],
                    width: tile,
                    preview: cardPreview,
                    onOpen: (id, {wording}) =>
                        openCard(context, id, initialWording: wording),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
