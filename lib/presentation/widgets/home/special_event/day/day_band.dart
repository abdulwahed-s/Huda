import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/home/special_event/home_occasion.dart';
import 'package:huda/presentation/widgets/home/special_event/occasion_card_button.dart';
import 'package:huda/presentation/widgets/home/special_event/occasion_sheet.dart';

import 'day_metrics.dart';
import 'day_moment.dart';
import 'day_painter.dart';
import 'day_rule.dart';
import 'day_scene.dart';
import 'day_stage.dart';

/// Home's band with its day: the view, the greeting on it and the envelope
/// on its foot. The band owns the painted views and lets them go with it.
class HomeDayBand extends StatefulWidget {
  const HomeDayBand({
    super.key,
    required this.moment,
    required this.metrics,
    required this.gradient,
    required this.clock,
    required this.textTop,
    this.stage,
    this.opening = DayOpening.lattice,
    this.beside = false,
    this.flat = true,
    this.shown,
    this.floor = 0,
    this.scrolled = 0,
  });

  final DayMoment moment;
  final DayMetrics metrics;

  /// Home's own band, which the sky continues.
  final LinearGradient gradient;
  final ValueListenable<double> clock;

  /// From the top of the band to the greeting.
  final double textTop;

  /// Told when the view is painted and in sight. The sheet has none.
  final HomeDayController? stage;

  final DayOpening opening;
  final bool beside, flat;

  /// The header's height now, and its height once it is only the toolbar.
  final double? shown;
  final double floor, scrolled;

  @override
  State<HomeDayBand> createState() => _HomeDayBandState();
}

class _HomeDayBandState extends State<HomeDayBand>
    with SingleTickerProviderStateMixin {
  late final _shown = AnimationController(vsync: this);
  DayPanorama? _view, _before;
  (DayKind, DaySetting)? _want, _have;
  bool _painting = false;
  Timer? _settle;
  ScrollPosition? _scroll;
  bool _looking = false;

  DayMetrics get m => widget.metrics;
  bool get _sheet => m.place == DayPlace.sheet;

  @override
  void initState() {
    super.initState();
    _shown.addStatusListener((status) {
      if (status == AnimationStatus.completed) _part();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scroll = widget.stage == null
        ? null
        : Scrollable.maybeOf(context)?.position;
    if (scroll != _scroll) {
      _scroll?.removeListener(_look);
      _scroll = scroll?..addListener(_look);
    }
  }

  @override
  void dispose() {
    _scroll?.removeListener(_look);
    _settle?.cancel();
    _shown.dispose();
    _view?.release();
    _before?.release();
    super.dispose();
  }

  /// The older view is covered now.
  void _part() {
    final before = _before;
    if (before == null) return;
    setState(() => _before = null);
    // Its pictures may still be on their way to the screen this frame.
    WidgetsBinding.instance.addPostFrameCallback((_) => before.release());
  }

  DaySetting _setting(BuildContext context) {
    // The view is composed in units, about 465 of them tall.
    final scale = (m.height / 465).clamp(
      m.low
          ? (m.strip ? .5 : .56)
          : m.strip
          ? .8
          : .58,
      1.02,
    );
    final day = widget.moment.day;
    final colors = widget.gradient.colors;
    return DaySetting(
      width: m.width / scale,
      height: m.height / scale,
      // A window across a large monitor does not need every pixel.
      px:
          scale *
          math.min(
            MediaQuery.devicePixelRatioOf(context),
            math.max(1, 3000 / m.width),
          ),
      top: _ink(colors.first),
      chrome: _ink(colors.last),
      dark: Theme.of(context).brightness == Brightness.dark,
      calm: (m.compact ? m.width * .66 : m.inset + m.textWidth + 230) / scale,
      count: day.daysIn,
      textMid: (widget.textTop + m.textHeight / 2 - m.height) / scale + 440,
      textEnd: (m.inset + m.reach) / scale,
      textTall: m.textHeight / scale,
    );
  }

  static int _ink(Color c) => c.toARGB32() & 0xFFFFFF;

  void _ask((DayKind, DaySetting) want) {
    if (want == _want) return;
    final had = _want;
    _want = want;
    _settle?.cancel();
    if (_have == null || had?.$1 != want.$1) {
      _paint();
    } else {
      // A window being resized asks many times: paint once it has settled.
      _settle = Timer(const Duration(milliseconds: 220), _paint);
    }
  }

  Future<void> _paint() async {
    if (_painting) return;
    _painting = true;
    while (mounted && _want != _have) {
      final want = _want!;
      final view = dayWorld(want.$1);
      try {
        await view.setDay(want.$2);
      } catch (error, stack) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stack,
            library: 'home day',
            context: ErrorDescription('painting ${want.$1.name}'),
          ),
        );
        view.release();
        _have = want;
        widget.stage?.painted();
        break;
      }
      if (!mounted || want != _want) {
        view.release();
        continue;
      }
      _have = want;
      _show(view);
    }
    _painting = false;
  }

  void _show(DayPanorama view) {
    final waiting =
        !widget.moment.rest && !widget.moment.again && widget.moment.seconds == 0;
    final older = _before;
    setState(() {
      _before = _view;
      _view = view;
    });
    if (older != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => older.release());
    }
    if (waiting || MediaQuery.disableAnimationsOf(context)) {
      // It is still behind the closed band.
      _shown.value = 1;
      _part();
    } else {
      _shown.duration = Duration(
        milliseconds: _before != null
            ? 900
            : _sheet
            ? 320
            : 700,
      );
      _shown.forward(from: 0);
    }
    widget.stage?.painted();
  }

  /// Where the band stands in its page, after layout and as it scrolls.
  void _look() {
    if (_looking || widget.stage == null) return;
    _looking = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _looking = false;
      if (!mounted) return;
      final stage = widget.stage;
      final scroll = _scroll;
      if (stage == null) return;
      if (scroll == null || !scroll.hasPixels) {
        stage.sight(clear: true, seen: true);
        return;
      }
      if (widget.shown case final shown?) {
        stage.sight(clear: scroll.pixels < 48, seen: shown > widget.floor + 4);
        return;
      }
      final box = context.findRenderObject();
      final port = scroll.context.notificationContext?.findRenderObject();
      if (box is! RenderBox || port is! RenderBox) return;
      if (!box.hasSize || !port.hasSize) return;
      final top = box.localToGlobal(Offset.zero, ancestor: port).dy;
      final tall = port.size.height;
      stage.sight(
        clear: top > -24 && top < tall - math.min(150, tall * .4),
        seen: top < tall && top + m.height > 0,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final moment = widget.moment, opening = widget.opening, day = moment.day;
    final tokens = context.tokens;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final dark = Theme.of(context).brightness == Brightness.dark;
    _ask((day.view, _setting(context)));
    _look();
    final at = widget.textTop - widget.scrolled;
    final foot = DayFoot(
      moment,
      m,
      flat: widget.flat,
      shown: widget.shown,
      floor: widget.floor,
    );
    // The greeting goes as it nears the toolbar, the envelope as the foot
    // comes up to it.
    final near = widget.scrolled == 0
        ? 1.0
        : ((at - widget.floor + 14) / 34).clamp(0.0, 1.0);
    final low = widget.shown == null
        ? 1.0
        : ((widget.shown! - widget.floor - 34) / 40).clamp(0.0, 1.0);
    DayBandPainter painter({bool leafOnly = false}) => DayBandPainter(
      moment: moment,
      views: DayViews(view: _view, before: _before, shown: _shown),
      clock: widget.clock,
      metrics: m,
      foot: foot,
      opening: opening,
      gradient: widget.gradient,
      tokens: tokens,
      rtl: rtl,
      dark: dark,
      textTop: at,
      textShown: near,
      shown: widget.shown,
      floor: widget.floor,
      scrolled: widget.scrolled,
      flat: widget.flat,
      beside: widget.beside,
      leafOnly: leafOnly,
    );
    final written = moment.title(opening);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: RepaintBoundary(child: CustomPaint(painter: painter())),
        ),
        if (written > 0)
          PositionedDirectional(
            start: m.inset,
            top: at,
            width: m.textWidth,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: Opacity(
                  opacity: near,
                  child: MediaQuery(
                    data: MediaQuery.of(context).copyWith(textScaler: m.scaler),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _Written(
                          q: written,
                          rtl: rtl,
                          child: Text(m.title, style: m.titleStyle),
                        ),
                        const SizedBox(height: DayMetrics.gap),
                        _Written(
                          q: moment.wish(opening),
                          rtl: rtl,
                          child: Text(m.wish, style: m.wishStyle),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        if (opening == DayOpening.leaf && moment.turn < 1)
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(painter: painter(leafOnly: true)),
            ),
          ),
        if (!_sheet && written > 0 && moment.leaving == 0) ...[
          Positioned.fill(
            child: _Touch(
              day: day,
              foot: foot,
              top: math.max(widget.floor, at - 14),
              text: Rect.fromLTWH(
                m.inset - 10,
                at - 6,
                m.reach + 20,
                m.textHeight + 12,
              ),
              label: '${m.title}. ${m.wish}',
            ),
          ),
        ],
        if (!_sheet && day.ids.isNotEmpty && moment.run(opening) > 0 && low > 0)
          PositionedDirectional(
            start: m.inset - 2,
            bottom: widget.scrolled + 6,
            child: Opacity(
              opacity: low,
              child: DayFromRule(
                moment: moment,
                opening: opening,
                metrics: m,
                rtl: rtl,
                sag: widget.flat ? 21 : 20.4,
                drop: widget.flat ? 0 : 4,
                from: _view == null
                    ? m.width * .7
                    : _view!.source.dx * m.width / _view!.W,
                child: (t) => OccasionCardButton(
                  t: t,
                  onTap: () => showHomeEventSheet(context, day, make: true),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The whole day is one button that opens its reading.
class _Touch extends StatefulWidget {
  const _Touch({
    required this.day,
    required this.foot,
    required this.top,
    required this.text,
    required this.label,
  });
  final HomeOccasion day;
  final DayFoot foot;
  final double top;

  /// Around the greeting, from the start edge.
  final Rect text;
  final String label;
  @override
  State<_Touch> createState() => _TouchState();
}

class _TouchState extends State<_Touch> {
  bool _focused = false;

  void _open() => showHomeEventSheet(context, widget.day);

  @override
  Widget build(BuildContext context) {
    final light = context.tokens.onChrome;
    return ClipPath(
      clipper: _TouchClip(widget.foot, widget.top),
      child: Stack(
        children: [
          Positioned.fill(
            top: widget.top,
            child: Semantics(
              container: true,
              button: true,
              label: widget.label,
              hint: AppLocalizations.of(context)!.occasionRead,
              excludeSemantics: true,
              sortKey: const OrdinalSortKey(0),
              onTap: _open,
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  key: const ValueKey('special-event-card-action'),
                  onTap: _open,
                  splashFactory: NoSplash.splashFactory,
                  highlightColor: light.withValues(alpha: .07),
                  hoverColor: light.withValues(alpha: .035),
                  focusColor: Colors.transparent,
                  onFocusChange: (on) => setState(
                    () => _focused =
                        on &&
                        FocusManager.instance.highlightMode ==
                            FocusHighlightMode.traditional,
                  ),
                ),
              ),
            ),
          ),
          if (_focused)
            PositionedDirectional(
              start: widget.text.left,
              top: widget.text.top,
              width: widget.text.width,
              height: widget.text.height,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: light, width: 2),
                    borderRadius: BorderRadius.circular(
                      context.tokens.radius.md,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TouchClip extends CustomClipper<Path> {
  const _TouchClip(this.foot, this.top);
  final DayFoot foot;
  final double top;
  @override
  Path getClip(Size size) => foot.path(size, math.min(top, foot.y));
  @override
  bool shouldReclip(_TouchClip old) => old.foot != foot || old.top != top;
}

/// Text written in the reading direction behind a soft edge.
class _Written extends StatelessWidget {
  const _Written({required this.q, required this.rtl, required this.child});
  final double q;
  final bool rtl;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    if (q >= 1) return child;
    if (q <= 0) return Opacity(opacity: 0, child: child);
    final e = q * 1.3;
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (box) => LinearGradient(
        begin: rtl ? Alignment.centerRight : Alignment.centerLeft,
        end: rtl ? Alignment.centerLeft : Alignment.centerRight,
        colors: const [Colors.white, Colors.white, Colors.transparent],
        stops: [0, (e - .3).clamp(0.0, 1.0), e.clamp(0.0001, 1.0)],
      ).createShader(box),
      child: child,
    );
  }
}

/// The head of the day's own sheet, behind its handle and close button. The
/// view carries on from the moment Home's was at: [at].
class HomeDayHead extends StatefulWidget {
  const HomeDayHead({
    super.key,
    required this.day,
    required this.metrics,
    this.at = 5,
  });
  final HomeOccasion day;
  final DayMetrics metrics;
  final double at;
  @override
  State<HomeDayHead> createState() => _HomeDayHeadState();
}

class _HomeDayHeadState extends State<HomeDayHead> {
  late final _clock = DayClock(widget.at);
  late final AppLifecycleListener _life;
  bool _resumed = true;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(
      onStateChange: (state) {
        _resumed = state == AppLifecycleState.resumed;
        if (mounted) _attend();
      },
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _attend();
  }

  void _attend() => _clock.run(
    _resumed &&
        TickerMode.valuesOf(context).enabled &&
        (ModalRoute.isCurrentOf(context) ?? true) &&
        !MediaQuery.disableAnimationsOf(context),
  );

  @override
  void dispose() {
    _life.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final chrome = context.tokens.chrome;
    return SizedBox(
      height: widget.metrics.height,
      child: HomeDayBand(
        moment: DayMoment.rest(widget.day),
        metrics: widget.metrics,
        clock: _clock,
        textTop: widget.metrics.band,
        gradient: LinearGradient(colors: [chrome, chrome]),
      ),
    );
  }
}
