import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:hijri_plus/hijri_plus.dart' show HijriDate, UnsupportedCalendarDateError;
import 'package:huda/core/layout/fold.dart';
import 'package:huda/core/quran/quran.dart' as quran;
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/core/theme/huda_system_ui.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/core/utils/hijri_date_utils.dart';
import 'package:huda/data/models/cards/sent_cards.dart';
import 'package:huda/l10n/app_localizations.dart';
import '../../design/huda_motion.dart';
import '../card_editor.dart';
import '../card_print.dart';
import '../envelope.dart';
import 'tree_metrics.dart';
import 'tree_painter.dart';
import 'tree_play.dart';
import 'tree_scene.dart';
import 'tree_shape.dart';
import 'tree_verse.dart';

/// The words' ivory over the painted sky, in every palette.
const treeIvory = Color(0xfffffaf0);

/// A light button on the painted scene.
ButtonStyle treeButton(HudaTokens t) => FilledButton.styleFrom(
  backgroundColor: treeIvory,
  foregroundColor: Color.lerp(t.chrome, Colors.black, .2),
);

/// The Hijri date, or null for a day outside the calendar's tables.
HijriDate? cardHijri(DateTime day) {
  try {
    return hijriDateFromDateTime(day);
  } on UnsupportedCalendarDateError {
    return null;
  }
}

/// A new card's way onto the tree, at [v] of 0 to 1: its light runs from
/// the root to its twig and the blossom opens there. [from] cards were in
/// flower before it.
void growCards(TreePlay play, double v, {required int from}) {
  final all = play.sent.length;
  double p(double a, double b) => ((v - a) / (b - a)).clamp(0.0, 1.0);
  final open = Curves.easeInOut.transform(p(.60, all - from > 1 ? .92 : .82));
  if (v >= 1) {
    play
      ..show(play.sent, all.toDouble())
      ..light();
    return;
  }
  play
    ..show(play.sent, from + (all - from) * open)
    ..light(thread: all - 1, threadAt: p(.27, .74), lit: all - 1, litAt: math.sin(p(.62, 1) * math.pi) * .55);
  if (v > .62 && v < .70) play.breeze(.5);
}

/// The tree's own page. The scene grows out of the header it stood in; the
/// strip under it runs from the envelope that waits, for the bud on the
/// tree, back through every card sent.
class TreePage extends StatefulWidget {
  const TreePage({
    super.key,
    required this.open,
    required this.play,
    required this.look,
    required this.from,
    required this.scrolled,
    required this.front,
    required this.today,
    required this.date,
  });
  final Animation<double> open;
  final TreePlay play;
  final TreeLook look;

  /// The header's own measures, how far it had scrolled, and what stood in
  /// front of it (it fades as the scene opens).
  final TreeMetrics from;
  final double scrolled;
  final WidgetBuilder front;

  /// The card that waits in the envelope.
  final String today;
  final DateTime date;

  @override
  State<TreePage> createState() => _TreePageState();
}

class _TreePageState extends State<TreePage> with TickerProviderStateMixin {
  late final AnimationController _pick, _grow;
  late int _at;
  late int _grown;
  PageController? _strip;
  double _share = 0;
  Timer? _rest;

  /// The card the strip is on its way to.
  int? _going;
  bool _current = true;

  List<SentCard> get _sent => SentCards.all;
  int get _first => widget.play.oldest;
  int _page(int card) => _sent.length - card;

  @override
  void initState() {
    super.initState();
    _grown = widget.play.count.floor();
    _at = _sent.isEmpty ? 0 : _sent.length - 1;
    _pick = AnimationController(vsync: this)..addListener(_paintPick);
    _grow = AnimationController(vsync: this)
      ..addListener(() => growCards(widget.play, .27 + .73 * _grow.value, from: _grown))
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) _grown = _sent.length;
      });
    widget.open.addStatusListener(_opened);
    SentCards.notifier.addListener(_sentOne);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final current = ModalRoute.isCurrentOf(context) ?? true;
    final back = current && !_current;
    _current = current;
    if (back) _growNew();
  }

  void _opened(AnimationStatus status) {
    if (status == AnimationStatus.completed) _light();
    if (status == AnimationStatus.reverse) {
      _pick.stop();
      widget.play.light();
    }
  }

  void _sentOne() {
    if (!mounted) return;
    setState(() {});
    if (_current) _growNew();
  }

  /// A card sent from here blooms here, once the page shows again.
  void _growNew() {
    final all = _sent.length;
    if (all <= _grown) return;
    unawaited(SentCards.markShown());
    _pick.stop();
    widget.play
      ..show([for (final c in _sent) c.shelf], _grown.toDouble())
      ..light();
    // Its card joins the strip beside the waiting envelope.
    _at = all - 1;
    _going = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_strip?.hasClients ?? false) _strip!.jumpToPage(_page(_at));
      final long = context.tokens.motion.long * 8.4;
      final duration = context.tokens.motion.of(context, long);
      if (duration == Duration.zero) {
        _grow.value = 1;
      } else {
        _grow
          ..duration = duration
          ..forward(from: 0);
      }
    });
    setState(() {});
  }

  void _light() {
    if (!mounted || _grow.isAnimating) return;
    final motion = context.tokens.motion;
    final duration = motion.of(context, motion.long * 3.1);
    if (duration == Duration.zero) {
      _pick.value = 0;
      _pick.value = 1;
    } else {
      _pick
        ..duration = duration
        ..forward(from: 0);
    }
  }

  void _paintPick() {
    if (_grow.isAnimating || !widget.open.isCompleted) return;
    final v = _pick.value;
    double p(double a, double b) => ((v - a) / (b - a)).clamp(0.0, 1.0);
    widget.play.light(
      thread: v < 1 ? _at : null,
      threadAt: p(0, .80),
      lit: _at,
      litAt: Curves.easeOutBack.transform(p(.60, 1)),
    );
  }

  void _choose(int card) {
    final strip = _strip;
    if (strip == null || !strip.hasClients) return;
    final to = _page(card).clamp(0, _sent.length - _first);
    if (_at == card && (strip.page ?? 0).round() == to) return _light();
    HudaHaptics.selection(context);
    setState(() => _at = card);
    _light();
    final motion = context.tokens.motion;
    final duration = motion.of(context, motion.long * 1.55);
    final from = strip.page ?? to.toDouble();
    // A long way off, it starts close: the cards between are never drawn.
    if (duration == Duration.zero) return strip.jumpToPage(to);
    // Set first: the jump is not somebody turning the strip.
    _going = card;
    _rest?.cancel();
    if ((from - to).abs() > 5) strip.jumpToPage(to + (from > to ? 4 : -4).clamp(-to, _sent.length - _first - to));
    strip.animateToPage(to, duration: duration, curve: Curves.easeInOutCubic).whenComplete(() {
      if (_going == card) _going = null;
    });
  }

  void _turned(int page) {
    if (_going != null) return;
    setState(() => _at = _sent.length - page);
    _rest?.cancel();
    _rest = Timer(context.tokens.motion.short, _light);
  }

  void _tap(Offset at, TreeGrip on) {
    if (!widget.open.isCompleted) return;
    if (widget.play.nudge(at)) return HudaHaptics.light(context);
    final card = on == TreeGrip.crown || on == TreeGrip.sky ? widget.play.blossomAt(at, on == TreeGrip.sky ? 22 : 36) : null;
    if (card != null) return _choose(card);
    if (on == TreeGrip.trunk) {
      HudaHaptics.light(context);
      widget.play.shake();
    }
  }

  @override
  void dispose() {
    widget.open.removeStatusListener(_opened);
    SentCards.notifier.removeListener(_sentOne);
    _rest?.cancel();
    _pick.dispose();
    _grow.dispose();
    _strip?.dispose();
    super.dispose();
  }

  void _make(String id, {String? wording}) => openCard(context, id, initialWording: wording);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final t = context.tokens, space = t.space;
    final theme = Theme.of(context).textTheme;
    final f = context.hudaFormat;
    final size = MediaQuery.sizeOf(context), pad = MediaQuery.paddingOf(context);
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final language = Localizations.localeOf(context).languageCode;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    // A book keeps the words on its near page and the tree on the far one;
    // half open on a table, the tree stands above the hinge.
    final fold = context.fold;
    final book = fold.avoided && fold.splitsHorizontally;
    final table = fold.avoided && !fold.splitsHorizontally;
    final near = !book ? 0.0 : rtl ? size.width - fold.end : fold.start;
    final far = near + fold.end - fold.start;
    final room = table ? fold.start : size.height;
    // Words beside the tree where the window is wide, above it where it is
    // tall.
    final beside = book || size.width >= 640 && size.width > room;
    final low = room < 480, small = size.height < 760;
    final gutter = space.gutter(size.width) + (beside && !low && !book ? space.xl : 0);
    final column = book ? near - gutter * 2 : math.min(size.width * (low ? .44 : .36), 560.0);
    final cardW = book || table ? 84.0 : low ? 58.0 : beside ? 96.0 : small ? 66.0 : 84.0;
    final wide = beside && !table;
    final share = (cardW + 12) / (wide ? column : size.width);
    if (_strip == null || (share - _share).abs() > .001) {
      _share = share;
      _strip?.dispose();
      _strip = PageController(viewportFraction: share, initialPage: _page(_at).clamp(0, _sent.length - _first));
    }

    final waiting = _at >= _sent.length;
    final id = waiting ? widget.today : _sent[_at].id;
    final day = waiting ? null : _sent[_at].day;
    final on = day == null ? null : cardHijri(day);

    // The ayah, its meaning and where it is from.
    final meaning = TreeVerse.meaning(language);
    final align = beside ? TextAlign.start : TextAlign.center;
    // Under the tree: the strip, the card's name and day, the button.
    final aboutH = (28 + 20) * scale, buttonH = math.max(48.0, 24 * scale + 24);
    final stripH = cardW * 1.25 * 1.16;
    final under = stripH + space.xs + aboutH + space.xs + buttonH + pad.bottom + space.sm;
    final lineWidth = beside ? column : math.min(size.width - 2 * (gutter + 6), 470.0);
    // Its real height, so the tree never reaches the words in any language.
    List<(String, TextStyle?, {bool arabic})> set(double ayah, TextStyle? plain) => [
      (TreeVerse.arabic, context.type.ayah.copyWith(color: treeIvory, fontSize: ayah, height: 1.85), arabic: true),
      if (meaning != null) (meaning.$1, plain?.copyWith(color: treeIvory.withValues(alpha: .90)), arabic: false),
      (
        f.localize([
          '${quran.getSurahNameLocalized(TreeVerse.surah, language)} ${TreeVerse.surah}:${TreeVerse.ayah}',
          ?meaning?.$2,
        ].join(' · ')),
        theme.labelMedium?.copyWith(color: t.gilt),
        arabic: false,
      ),
    ];
    double measure(List<(String, TextStyle?, {bool arabic})> lines) {
      var h = space.xs * (lines.length - 1);
      for (final (text, style, :arabic) in lines) {
        final painter = TextPainter(
          text: TextSpan(text: text, style: DefaultTextStyle.of(context).style.merge(style)),
          textDirection: arabic ? TextDirection.rtl : Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          locale: arabic ? const Locale('ar') : null,
        )..layout(maxWidth: lineWidth);
        h += painter.height;
        painter.dispose();
      }
      return h;
    }

    var lines = set(low ? 20 : beside || size.width >= 600 ? 30 : small ? 20 : 23, !low && size.width >= 600 ? theme.bodyLarge : theme.bodySmall);
    var verseH = measure(lines);
    if (wide && !low) {
      // In a short window it is set smaller before any of it has to scroll.
      final place = size.height - pad.vertical - kToolbarHeight - space.xl - space.sm - (under - pad.bottom - space.sm);
      for (final (ayah, plain) in [(26.0, theme.bodyMedium), (22.0, theme.bodySmall)]) {
        if (verseH <= place) break;
        lines = set(ayah, plain);
        verseH = measure(lines);
      }
    }

    final sky = pad.top + (beside ? 0 : kToolbarHeight - 8);
    final start = book ? gutter : math.max(gutter, (rtl ? pad.right : pad.left) + space.xs);
    // Beside the words it has the rest of the window, and keeps to it.
    final from = book ? far : start + column + space.md;
    final base = beside
        ? Offset((from + size.width) / 2, room * (low ? .84 : .80))
        : Offset(size.width * .5, table ? room - space.xxl : size.height - under - space.lg);
    // Large text needs more of the window for the ayah; the tree gives way
    // down to a size it can still be touched at.
    final tall = beside
        ? math.min(room * .70, (size.width - from) / TreePlace.span)
        : math.min(size.width * .74, (base.dy - sky - verseH - space.lg) / TreePlace.crown).clamp(table ? 110.0 : scale > 1.35 ? 130.0 : 170.0, double.infinity);
    final full = TreePlace(
      base: base,
      height: tall,
      horizon: base.dy - tall * .13,
      sun: Offset(book ? far + 26 : size.width * (low && beside ? .53 : beside ? .48 : .17), base.dy - tall * .26),
      moon: Offset(size.width * (book ? .60 : beside ? .465 : .84), beside ? room * .09 + pad.top : pad.top + 26),
    );

    // It fades while a hand turns the hours, so the sun and moon have the
    // sky to themselves.
    final words = ListenableBuilder(
      listenable: widget.play,
      builder: (context, child) => Opacity(opacity: 1 - .92 * treeEase(widget.play.turning), child: child),
      child: Semantics(
        container: true,
        child: SizedBox(
          width: lineWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (i, (text, style, :arabic)) in lines.indexed) ...[
                if (i > 0) SizedBox(height: space.xs),
                Text(
                  text,
                  textAlign: arabic && beside ? TextAlign.right : align,
                  textDirection: arabic ? TextDirection.rtl : null,
                  locale: arabic ? const Locale('ar') : null,
                  style: style,
                ),
              ],
            ],
          ),
        ),
      ),
    );
    final verse = LayoutBuilder(
      builder: (context, box) {
        if (verseH <= box.maxHeight + 1) {
          return Align(alignment: beside ? AlignmentDirectional.centerStart : Alignment.topCenter, child: words);
        }
        // Longer than its place (large text): it scrolls there, fading at
        // the foot, and never runs over the tree.
        return ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (r) => ui.Gradient.linear(Offset(0, math.max(0, r.height - 40)), Offset(0, r.height), const [Colors.black, Colors.transparent]),
          child: SingleChildScrollView(
            padding: EdgeInsets.only(bottom: space.xxl),
            child: Align(alignment: beside ? AlignmentDirectional.topStart : Alignment.topCenter, child: words),
          ),
        );
      },
    );

    String named(int card) {
      if (card >= _sent.length) return '${l.cardsToday}, ${cardPresentation(l, widget.today).$1}';
      final c = _sent[card], h = c.day == null ? null : cardHijri(c.day!);
      return [cardPresentation(l, c.id).$1, if (h != null) '${f.number(h.day)} ${hijriMonthName(l, h.month)}'].join(', ');
    }

    final strip = SizedBox(
      height: stripH,
      child: ScrollConfiguration(
        // A mouse can pull the strip too.
        behavior: ScrollConfiguration.of(context).copyWith(dragDevices: PointerDeviceKind.values.toSet(), scrollbars: false),
        child: PageView.builder(
          controller: _strip,
          clipBehavior: wide ? Clip.none : Clip.hardEdge,
          itemCount: _sent.length - _first + 1,
          onPageChanged: _turned,
          itemBuilder: (context, i) {
            final card = _sent.length - i;
            final c = card < _sent.length ? _sent[card] : null;
            return AnimatedBuilder(
              animation: _strip!,
              builder: (context, child) {
                final p = _strip!.hasClients && _strip!.position.hasContentDimensions ? _strip!.page! : _strip!.initialPage.toDouble();
                final off = (p - i).abs(), d = off.clamp(0.0, 1.0);
                // In a column of its own the strip ends softly, not cut.
                final end = wide ? ((.65 + .5 / share - off) / .8).clamp(0.0, 1.0) : 1.0;
                return Center(child: Transform.scale(scale: 1.10 - .24 * d, child: Opacity(opacity: (1 - .30 * d) * end, child: child)));
              },
              child: Semantics(
                button: true,
                selected: card == _at,
                label: named(card),
                child: GestureDetector(
                  onTap: () => _choose(card),
                  child: ExcludeSemantics(
                    child: DecoratedBox(
                      decoration: BoxDecoration(boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .40), blurRadius: 10, offset: const Offset(0, 4))]),
                      child: c == null
                          ? CustomPaint(size: Size(cardW, cardW * .66), painter: MomentEnvelope(EnvelopeInk.card(context, widget.today, onChrome: true)))
                          : CardPrint(c.id, width: cardW, wording: c.wording, line: false),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
    final about = SizedBox(
      height: aboutH,
      child: AnimatedSwitcher(
        duration: t.motion.of(context, t.motion.medium),
        child: Column(
          key: ValueKey((_at, _sent.length)),
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(child: Text(cardPresentation(l, id).$1, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.titleMedium?.copyWith(color: treeIvory, height: 1.3))),
            if (waiting || on != null)
              Text(
                waiting ? l.cardsToday : '${f.number(on!.day)} ${hijriMonthName(l, on.month)}',
                maxLines: 1,
                style: theme.bodySmall?.copyWith(color: treeIvory.withValues(alpha: .84), height: 1.3),
              ),
          ],
        ),
      ),
    );
    final again = FilledButton(
      key: const ValueKey('tree-send'),
      style: treeButton(t),
      onPressed: () => _make(id, wording: waiting ? null : _sent[_at].wording),
      child: Text(waiting ? l.cardsMakeThis : l.cardsSendAgain, maxLines: 1),
    );
    // On a phone lying down the name and the button share a line.
    final below = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        strip,
        SizedBox(height: space.xs),
        if (wide && low)
          Row(children: [Expanded(child: ExcludeSemantics(child: about)), SizedBox(width: space.sm), again])
        else ...[
          ExcludeSemantics(child: about),
          SizedBox(height: space.xs),
          again,
        ],
      ],
    );

    final overlay = Stack(
      children: [
        if (wide)
          PositionedDirectional(
            top: pad.top + kToolbarHeight,
            bottom: pad.bottom + (low ? space.xs : space.xl),
            start: start,
            width: column,
            child: Column(
              children: [
                Expanded(child: verse),
                SizedBox(height: space.sm),
                below,
              ],
            ),
          )
        else ...[
          if (beside)
            PositionedDirectional(
              top: pad.top + kToolbarHeight,
              height: math.max(0, room - pad.top - kToolbarHeight - space.lg),
              start: start,
              width: column,
              child: verse,
            )
          else
            Positioned(
              top: sky,
              left: gutter + 6,
              right: gutter + 6,
              height: math.max(0, base.dy - tall * TreePlace.crown - sky),
              child: verse,
            ),
          if (table)
            Positioned(top: fold.end, bottom: pad.bottom, left: 0, right: 0, child: Center(child: SingleChildScrollView(child: below)))
          else
            Positioned(bottom: pad.bottom + space.sm, left: 0, right: 0, child: below),
        ],
      ],
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: HudaSystemUi.over(top: Brightness.dark, bottom: Brightness.dark),
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.maybePop(context),
          const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _choose((_at + (widget.look.mirror ? -1 : 1)).clamp(_first, _sent.length)),
          const SingleActivator(LogicalKeyboardKey.arrowRight): () => _choose((_at + (widget.look.mirror ? 1 : -1)).clamp(_first, _sent.length)),
        },
        child: Focus(
          autofocus: true,
          child: Material(
            type: MaterialType.transparency,
            child: AnimatedBuilder(
              animation: widget.open,
              builder: (context, child) {
                final v = widget.open.value, o = Curves.easeInOutCubic.transform(v);
                final top = -widget.scrolled * (1 - o);
                final height = ui.lerpDouble(widget.from.height, size.height, o)!;
                final place = v >= 1 ? full : TreePlace.lerp(widget.from.place, full, o);
                final header = widget.look;
                final look = TreeLook(
                  tokens: header.tokens,
                  dark: header.dark,
                  ratio: header.ratio,
                  moonDay: header.moonDay,
                  mirror: header.mirror,
                  page: v < 1 ? header.page : null,
                  shade: ui.lerpDouble(header.shade, beside ? .9 : 0, o)!,
                  shadeTo: ui.lerpDouble(header.shadeTo, low || book ? .60 : .46, o)!,
                );
                final show = Curves.easeOut.transform(((v - .55) / .45).clamp(0.0, 1.0));
                return Stack(
                  children: [
                    Positioned(
                      top: top,
                      left: 0,
                      right: 0,
                      height: height,
                      child: TreeScene(play: widget.play, look: look, place: place, size: Size(size.width, height), live: _current, onTap: _tap),
                    ),
                    if (v < .35)
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        height: size.height,
                        child: IgnorePointer(child: ExcludeSemantics(child: Opacity(opacity: 1 - v / .35, child: widget.front(context)))),
                      ),
                    if (show > 0)
                      Positioned.fill(
                        child: IgnorePointer(
                          ignoring: v < 1,
                          child: Opacity(opacity: show, child: child),
                        ),
                      ),
                    PositionedDirectional(
                      top: pad.top,
                      start: space.xxs + (rtl ? pad.right : pad.left),
                      child: const SizedBox(height: kToolbarHeight, child: Center(child: BackButton(color: treeIvory))),
                    ),
                  ],
                );
              },
              child: overlay,
            ),
          ),
        ),
      ),
    );
  }
}
