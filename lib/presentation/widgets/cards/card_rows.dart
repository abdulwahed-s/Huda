import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:huda/core/layout/adaptive_layout.dart';
import 'package:huda/core/layout/fold.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/data/models/cards/card_shelves.dart';
import 'package:huda/l10n/app_localizations.dart';
import '../design/huda_motion.dart';
import 'card_print.dart';
import 'cards_screen.dart' show shelfTitle;
import 'envelope.dart';

/// Wide windows: a row for each moment. It starts with the moment's own
/// envelope, then as many of its cards as fit. Where there are more, the
/// envelope opens in its place and they come out of it, below the first.
class CardRows extends StatefulWidget {
  const CardRows({super.key, required this.onOpen});
  final OpenCard onOpen;
  @override
  State<CardRows> createState() => _CardRowsState();
}

class _CardRowsState extends State<CardRows> {
  /// Rows left open stay so when they scroll away and back.
  final _open = <CardShelf>{};

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SliverLayoutBuilder(builder: (context, box) {
      final plan = _Plan.of(context, box.crossAxisExtent);
      return SliverList.builder(
        itemCount: CardShelf.values.length,
        itemBuilder: (context, i) {
          final shelf = CardShelf.values[i];
          return Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : box.crossAxisExtent >= 1000 ? t.space.huge : t.space.xxxl),
            child: _Row(
              key: ValueKey('row-${shelf.name}'),
              shelf: shelf,
              plan: plan,
              open: _open.contains(shelf),
              onTurned: (open) => open ? _open.add(shelf) : _open.remove(shelf),
              onOpen: widget.onOpen,
            ),
          );
        },
      );
    });
  }
}

/// Where the envelope and the cards beside it stand.
@immutable
class _Plan {
  const _Plan({required this.envelope, required this.tile, required this.gap, required this.near, required this.columns, required this.hinge, required this.name});

  factory _Plan.of(BuildContext context, double extent) {
    final fold = context.fold;
    final gap = context.tokens.space.md;
    final min = AdaptiveGrid.tileWidth(context, extent >= 1000 ? 164 : 138);
    final hinge = fold.splitsHorizontally ? fold.end - fold.start : 0.0;
    double envelope, tile;
    int near, columns;
    if (fold.splitsHorizontally) {
      // Each page of a book has whole cards, the envelope one or two of
      // them wide.
      final page = (extent - hinge - gap) / 2;
      // Two across at the least, so a row is never one card alone.
      final far = math.max(page >= 240 ? 2 : 1, ((page + gap) / (min + gap)).floor());
      tile = (page - gap * (far - 1)) / far;
      final span = far >= 3 ? 2 : 1;
      envelope = tile * span + gap * (span - 1);
      near = far - span;
      columns = near + far;
    } else {
      columns = ((extent - min * _wide) / (min + gap)).floor().clamp(1, 8);
      tile = (extent - gap * columns) / (columns + _wide);
      envelope = tile * _wide;
      near = columns;
    }
    return _Plan(envelope: envelope, tile: tile, gap: gap, near: near, columns: columns, hinge: hinge, name: _name(context, envelope));
  }

  /// The envelope's width over a card's.
  static const _wide = 1.5;

  final double envelope, tile, gap, hinge;

  /// How many cards stand beside the envelope before a hinge, and in all.
  final int near, columns;

  /// The names' style: the largest in which every one keeps to its line.
  final TextStyle? name;

  double get high => tile * 1.25;

  /// How far column [c] is from the row's start.
  double at(int c) => envelope + gap + c * (tile + gap) + (c >= near ? hinge : 0);

  static TextStyle? _name(BuildContext context, double envelope) {
    final th = Theme.of(context).textTheme;
    final l = AppLocalizations.of(context)!;
    final room = envelope - context.tokens.space.sm * 2;
    for (final style in [th.titleLarge, th.titleMedium]) {
      if (CardShelf.values.every((s) => _size(context, shelfTitle(l, s), style, double.infinity, 1).width <= room)) return style;
    }
    return th.titleSmall;
  }
}

Size _size(BuildContext context, String text, TextStyle? style, double width, int lines) {
  final p = TextPainter(
    text: TextSpan(text: text, style: DefaultTextStyle.of(context).style.merge(style)),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    locale: Localizations.maybeLocaleOf(context),
    maxLines: lines,
    ellipsis: '…',
  )..layout(maxWidth: width);
  final size = p.size;
  p.dispose();
  return size;
}

class _Row extends StatefulWidget {
  const _Row({super.key, required this.shelf, required this.plan, required this.open, required this.onTurned, required this.onOpen});
  final CardShelf shelf;
  final _Plan plan;
  final bool open;
  final ValueChanged<bool> onTurned;
  final OpenCard onOpen;
  @override
  State<_Row> createState() => _RowState();
}

class _RowState extends State<_Row> with SingleTickerProviderStateMixin {
  late final AnimationController _go;
  late bool _isOpen = widget.open;
  bool _over = false, _down = false;
  Timer? _back, _next;

  @override
  void initState() {
    super.initState();
    _go = AnimationController(vsync: this, value: _isOpen ? 1 : 0);
  }

  @override
  void didUpdateWidget(_Row old) {
    super.didUpdateWidget(old);
    // A wider window may show every card beside the envelope.
    if (_isOpen && _more.isEmpty) {
      _isOpen = false;
      _go.value = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) => widget.onTurned(false));
    }
  }

  @override
  void dispose() {
    _back?.cancel();
    _next?.cancel();
    _go.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ahead();
  }

  /// Draws the cards still in the envelope while the page is still, one by
  /// one, so none has to be drawn on its way out.
  void _ahead() {
    _next?.cancel();
    _next = Timer(const Duration(milliseconds: 700), () async {
      final busy = _go.isAnimating || (Scrollable.maybeOf(context)?.position.isScrollingNotifier.value ?? false);
      if (!busy) {
        final id = _more.where((id) => !_drawn.contains(id)).firstOrNull;
        if (id == null) return;
        _drawn.add(id);
        await CardPrints.of(context, id, null);
      }
      if (mounted) _ahead();
    });
  }

  final _drawn = <String>{};

  List<String> get _first => widget.shelf.ids.take(widget.plan.columns).toList();
  List<String> get _more => widget.shelf.ids.skip(widget.plan.columns).toList();

  static double _part(double v, double a, double b, [Curve curve = Curves.easeInOutCubic]) =>
      curve.transform(((v - a) / (b - a)).clamp(0.0, 1.0));

  /// The envelope opens first, and shuts last.
  static const _mouth = .42;

  void _turn() {
    final motion = context.tokens.motion;
    HudaHaptics.selection(context);
    setState(() => _isOpen = !_isOpen);
    widget.onTurned(_isOpen);
    unawaited(_go.animateTo(_isOpen ? 1 : 0, duration: motion.of(context, motion.long * (_isOpen ? 2.9 : 2.2))));
  }

  /// Every card is already out: it only shows its lining, and shuts.
  void _peek() {
    final motion = context.tokens.motion;
    final time = motion.of(context, motion.long * 1.5);
    if (time == Duration.zero || _go.isAnimating || _back != null) return;
    HudaHaptics.selection(context);
    unawaited(_go.animateTo(_mouth, duration: time));
    _back = Timer(time + motion.long * 2.5, () {
      _back = null;
      if (mounted) unawaited(_go.animateTo(0, duration: time));
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final t = context.tokens;
    final th = Theme.of(context);
    final plan = widget.plan;
    final first = _first, more = _more;
    final ink = EnvelopeInk.of(t, night: th.brightness == Brightness.dark, dress: EnvelopeDress.shelf(widget.shelf));
    final rtl = Directionality.of(context) == TextDirection.rtl;

    double tall(Iterable<String> ids) =>
        plan.high + t.space.xs + cardNamesHeight(context, ids, plan.tile);
    final rows = <List<String>>[for (var i = 0; i < more.length; i += plan.columns) more.skip(i).take(plan.columns).toList()];
    final top = tall(first), tops = <double>[];
    var full = top;
    for (final r in rows) {
      tops.add(full + t.space.lg);
      full += t.space.lg + tall(r);
    }

    Widget tile(String id) => CardTile(id: id, width: plan.tile, onOpen: widget.onOpen);
    final envelope = Size(plan.envelope, plan.high);
    final written = _Name.high(context, widget.shelf, plan.name, plan.envelope);
    final name = _Name(shelf: widget.shelf, ink: ink, style: plan.name, turned: more.isEmpty ? null : _isOpen);
    return AnimatedBuilder(
      animation: _go,
      builder: (context, _) {
        final v = _go.value;
        final mouth = _part(v, 0, _mouth, Curves.linear);
        Widget paper(double open, MomentPart? part, [Widget? child]) =>
            RepaintBoundary(child: CustomPaint(size: envelope, painter: MomentEnvelope(ink, rtl: rtl, open: open, part: part, name: written), child: child));
        return SizedBox(
          height: top + (full - top) * _part(v, .14, .80),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              if (mouth > 0) PositionedDirectional(key: const ValueKey('back'), start: 0, top: 0, child: paper(mouth, MomentPart.back)),
              if (v > 0)
                for (final (r, row) in rows.indexed)
                  for (final (c, id) in row.indexed)
                    PositionedDirectional(
                      key: ValueKey(id),
                      start: plan.at(c),
                      top: tops[r],
                      child: _flown(v, r * plan.columns + c, more.length, Offset(plan.at(c), tops[r]), envelope, rtl, id),
                    ),
              // Over the ones still coming out, which slip down from under it.
              for (final (c, id) in first.indexed)
                PositionedDirectional(key: ValueKey(id), start: plan.at(c), top: 0, child: tile(id)),
              PositionedDirectional(
                key: const ValueKey('front'),
                start: 0,
                top: 0,
                child: _touch(
                  l,
                  t,
                  more.isNotEmpty,
                  TweenAnimationBuilder<double>(
                    tween: Tween(end: (_over || _down) && v == 0 ? .075 : 0),
                    duration: t.motion.of(context, t.motion.medium),
                    curve: t.motion.standard,
                    builder: (context, lift, child) => paper(math.max(mouth, lift), mouth > 0 ? MomentPart.front : null, child),
                    child: SizedBox.fromSize(key: ValueKey('shelf-${widget.shelf.name}'), size: envelope, child: name),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Card [i] on its way from inside the envelope to [slot].
  Widget _flown(double v, int i, int n, Offset slot, Size envelope, bool rtl, String id) {
    final late = n < 2 ? 0.0 : .20 * i / (n - 1);
    final f = _part(v, .26 + late, .80 + late);
    final plan = widget.plan;
    final tile = Size(plan.tile, plan.high);
    // Standing in the pocket, small enough to be inside it.
    final inside = (envelope.height / 1.62 * .80 / tile.height).clamp(.2, .6);
    final k = inside + (1 - inside) * f;
    final from = Offset(envelope.width / 2, envelope.height - tile.height * inside * .56);
    final to = slot + tile.center(Offset.zero);
    // Up out of the mouth, across behind the first row, down into place.
    final a = from - Offset(0, tile.height * .62), b = to - Offset(0, tile.height * .92), g = 1 - f;
    final p = from * (g * g * g) + a * (3 * g * g * f) + b * (3 * g * f * f) + to * (f * f * f);
    final d = p - to;
    return IgnorePointer(
      ignoring: f < 1,
      child: Transform(
        origin: tile.center(Offset.zero),
        transform: Matrix4.translationValues(rtl ? -d.dx : d.dx, d.dy, 0)
          ..rotateZ((i.isEven ? .05 : -.04) * math.sin(math.pi * f))
          ..scaleByDouble(k, k, 1, 1),
        child: CardTile(id: id, width: plan.tile, onOpen: widget.onOpen, named: _part(f, .86, 1, Curves.linear)),
      ),
    );
  }

  Widget _touch(AppLocalizations l, HudaTokens t, bool more, Widget child) {
    final title = shelfTitle(l, widget.shelf);
    final label = '$title, ${context.hudaFormat.localize(l.cardsCount(widget.shelf.ids.length))}';
    if (!more) {
      return Semantics(
        header: true,
        headingLevel: 2,
        label: label,
        excludeSemantics: true,
        child: MouseRegion(
          onEnter: (_) => setState(() => _over = true),
          onExit: (_) => setState(() => _over = false),
          child: GestureDetector(onTap: _peek, excludeFromSemantics: true, child: child),
        ),
      );
    }
    return MergeSemantics(
      child: Semantics(
        header: true,
        headingLevel: 2,
        button: true,
        expanded: _isOpen,
        label: label,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: ValueKey('all-$title'),
            borderRadius: BorderRadius.circular(t.radius.sm),
            hoverColor: Colors.transparent,
            highlightColor: Colors.transparent,
            splashFactory: NoSplash.splashFactory,
            onHighlightChanged: (down) => setState(() => _down = down),
            onHover: (over) => setState(() => _over = over),
            onTap: _turn,
            child: ExcludeSemantics(child: child),
          ),
        ),
      ),
    );
  }
}

/// The moment's name on its envelope, and how many cards are in it.
class _Name extends StatelessWidget {
  const _Name({required this.shelf, required this.ink, required this.style, required this.turned});
  final CardShelf shelf;
  final EnvelopeInk ink;
  final TextStyle? style;

  /// Whether it is open; null when there is nothing more to show.
  final bool? turned;

  static bool _small(BuildContext context, TextStyle? style) => style == Theme.of(context).textTheme.titleSmall;

  /// How much of the envelope's foot it takes.
  static double high(BuildContext context, CardShelf shelf, TextStyle? style, double envelope) {
    final t = context.tokens;
    final l = AppLocalizations.of(context)!;
    final room = envelope - t.space.sm * 2;
    final title = _size(context, shelfTitle(l, shelf), style?.copyWith(height: 1.2), room, _small(context, style) ? 2 : 1);
    final count = _size(context, context.hudaFormat.localize(l.cardsCount(shelf.ids.length)), Theme.of(context).textTheme.labelMedium, room, 1);
    return t.space.xs + title.height + math.max(count.height, t.space.lg);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l = AppLocalizations.of(context)!;
    final count = Theme.of(context).textTheme.labelMedium?.copyWith(color: ink.onPaperQuiet);
    return Padding(
      padding: EdgeInsets.fromLTRB(t.space.sm, 0, t.space.sm, t.space.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Text(shelfTitle(l, shelf), maxLines: _small(context, style) ? 2 : 1, overflow: TextOverflow.ellipsis, style: style?.copyWith(color: ink.onPaper, height: 1.2)),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(child: Text(context.hudaFormat.localize(l.cardsCount(shelf.ids.length)), maxLines: 1, overflow: TextOverflow.ellipsis, style: count)),
              if (turned != null)
                AnimatedRotation(
                  turns: turned! ? .5 : 0,
                  duration: t.motion.of(context, t.motion.long),
                  curve: t.motion.emphasized,
                  child: Icon(Icons.expand_more_rounded, size: t.space.lg, color: ink.onPaperQuiet),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
