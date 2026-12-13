import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';
import 'package:huda/core/theme/huda_numerals.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/design/huda_countdown_format.dart';

/// A SwiftUI-style spring (response, damping fraction), so countdowns move
/// like the macOS companion's.
@immutable
class HudaSpring {
  const HudaSpring(this.response, this.damping);

  /// The macOS popover headline: large countdowns.
  static const headline = HudaSpring(0.7, 0.72);

  /// The macOS Focus timer: small and inline countdowns.
  static const focus = HudaSpring(0.6, 0.75);

  /// Tap counters (Tasbih and the like): quicker, so fast taps never lag.
  static const counter = HudaSpring(0.42, 0.82);

  final double response;
  final double damping;

  Simulation to(double from, double target) => SpringSimulation(
    SpringDescription.withDampingRatio(
      mass: 1,
      stiffness: math.pow(2 * math.pi / response, 2).toDouble(),
      ratio: damping,
    ),
    from,
    target,
    0,
  );
}

/// Rolling text for countdowns and counters: only the characters that change
/// move (a short vertical slide with a fade and a light blur, on a spring);
/// pieces that come or go ease their width. Digits keep left-to-right order
/// inside right-to-left text. Reduce Motion gets a quick crossfade.
///
/// Stateless about time: give it new [pieces] and it animates the change.
/// For a self-ticking countdown use [HudaCountdown].
class HudaRollingText extends StatefulWidget {
  const HudaRollingText({
    super.key,
    required this.pieces,
    required this.style,
    this.unitColor,
    this.countsDown = true,
    this.spring = HudaSpring.headline,
    this.unitScale = 0.38,
    this.smallUnitScale = 0.31,
    this.animate = true,
  });

  final List<CountdownPiece> pieces;
  final TextStyle style;

  /// False swaps characters without motion (while scrubbing, say).
  final bool animate;

  /// Defaults to the digits' colour mixed 40% toward
  /// `onSurfaceVariant`-ish transparency; callers on chrome pass their own.
  final Color? unitColor;

  /// Counting down, new digits arrive from above; counting up, from below.
  final bool countsDown;
  final HudaSpring spring;

  /// Unit size relative to the digits (macOS: 22/58, seconds 18/58).
  final double unitScale;
  final double smallUnitScale;

  @override
  State<HudaRollingText> createState() => _HudaRollingTextState();
}

class _HudaRollingTextState extends State<HudaRollingText> {
  /// Every role shown so far, so a piece that leaves can collapse in place.
  final _seen = <CountdownRole>{};

  @override
  Widget build(BuildContext context) {
    final now = {for (final p in widget.pieces) p.role: p};
    _seen.addAll(now.keys);
    final roles = _seen.toList()..sort((a, b) => a.index.compareTo(b.index));
    final digits = DigitSystem.of(context);
    final size = widget.style.fontSize ?? 14;
    final digitStyle = digits
        .style(widget.style)
        .copyWith(fontFeatures: const [ui.FontFeature.tabularFigures()]);
    final unitColor =
        widget.unitColor ??
        widget.style.color?.withValues(
          alpha: (widget.style.color!.a * 0.62).clamp(0.0, 1.0),
        );
    return RepaintBoundary(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          for (final role in roles)
            _Piece(
              key: ValueKey(role),
              piece: now[role],
              spring: widget.spring,
              builder: (piece) => piece.unit
                  ? Text(
                      ' ${piece.text} ',
                      style: widget.style.copyWith(
                        fontSize:
                            size *
                            (piece.small
                                ? widget.smallUnitScale
                                : widget.unitScale),
                        color: unitColor,
                        fontWeight: FontWeight.w400,
                        fontFeatures: const [],
                      ),
                    )
                  : _Number(
                      text: piece.text,
                      style: digitStyle,
                      countsDown: widget.countsDown,
                      spring: widget.spring,
                      animate: widget.animate,
                    ),
            ),
        ],
      ),
    );
  }
}

/// A piece that eases its width in and out when it appears or leaves.
class _Piece extends StatefulWidget {
  const _Piece({
    super.key,
    required this.piece,
    required this.spring,
    required this.builder,
  });

  final CountdownPiece? piece;
  final HudaSpring spring;
  final Widget Function(CountdownPiece piece) builder;

  @override
  State<_Piece> createState() => _PieceState();
}

class _PieceState extends State<_Piece> with SingleTickerProviderStateMixin {
  late CountdownPiece _last = widget.piece!;
  late final _presence = AnimationController.unbounded(vsync: this, value: 1);

  @override
  void didUpdateWidget(_Piece old) {
    super.didUpdateWidget(old);
    final piece = widget.piece;
    if (piece != null) _last = piece;
    if ((old.piece == null) == (piece == null)) return;
    final target = piece == null ? 0.0 : 1.0;
    if (MediaQuery.disableAnimationsOf(context)) {
      _presence.value = target;
    } else {
      _presence.animateWith(widget.spring.to(_presence.value, target));
    }
  }

  @override
  void dispose() {
    _presence.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _presence,
    builder: (context, child) {
      final p = _presence.value;
      if (p <= 0.001) return const SizedBox.shrink();
      if (p >= 0.999 && !_presence.isAnimating) return child!;
      return ClipRect(
        child: Align(
          alignment: AlignmentDirectional.centerEnd,
          widthFactor: math.max(0, p),
          child: Opacity(opacity: p.clamp(0.0, 1.0), child: child),
        ),
      );
    },
    child: widget.builder(_last),
  );
}

/// One number: glyph slots keyed from the right, always left to right.
class _Number extends StatefulWidget {
  const _Number({
    required this.text,
    required this.style,
    required this.countsDown,
    required this.spring,
    required this.animate,
  });

  final String text;
  final TextStyle style;
  final bool countsDown;
  final HudaSpring spring;
  final bool animate;

  @override
  State<_Number> createState() => _NumberState();
}

class _NumberState extends State<_Number> {
  int _slots = 0;
  bool _shown = false;

  @override
  void didUpdateWidget(_Number old) {
    super.didUpdateWidget(old);
    _shown = true;
  }

  @override
  Widget build(BuildContext context) {
    final chars = widget.text.characters.toList();
    _slots = math.max(_slots, chars.length);
    final padded = [for (var i = chars.length; i < _slots; i++) '', ...chars];
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          for (var i = 0; i < padded.length; i++)
            _Glyph(
              key: ValueKey(padded.length - i),
              char: padded[i],
              entering: _shown && widget.animate,
              style: widget.style,
              countsDown: widget.countsDown,
              spring: widget.spring,
              animate: widget.animate,
            ),
        ],
      ),
    );
  }
}

class _Glyph extends StatefulWidget {
  const _Glyph({
    super.key,
    required this.char,
    required this.entering,
    required this.style,
    required this.countsDown,
    required this.spring,
    required this.animate,
  });

  final String char;
  final bool animate;

  /// Created after its number was first shown (`9` → `10`): grow in.
  final bool entering;
  final TextStyle style;
  final bool countsDown;
  final HudaSpring spring;

  @override
  State<_Glyph> createState() => _GlyphState();
}

class _GlyphState extends State<_Glyph> with TickerProviderStateMixin {
  late String _current = widget.char;
  String? _previous;
  late final _t = AnimationController.unbounded(vsync: this, value: 1);
  late final _width = AnimationController.unbounded(
    vsync: this,
    value: widget.char.isEmpty ? 0 : 1,
  );
  bool _reduced = false;
  bool _first = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_first) return;
    _first = false;
    if (widget.entering && widget.char.isNotEmpty) {
      _width.value = 0;
      _change('', widget.char);
    }
  }

  @override
  void didUpdateWidget(_Glyph old) {
    super.didUpdateWidget(old);
    if (widget.char != _current) _change(_current, widget.char);
  }

  void _change(String from, String to) {
    if (!widget.animate) {
      _previous = null;
      _current = to;
      _t.value = 1;
      _width.value = to.isEmpty ? 0 : 1;
      return;
    }
    _reduced = MediaQuery.disableAnimationsOf(context);
    _previous = from;
    _current = to;
    final wide = to.isEmpty ? 0.0 : 1.0;
    _t.value = 0;
    if (_reduced) {
      _t.animateTo(1, duration: const Duration(milliseconds: 140));
      _width.value = wide;
    } else {
      _t.animateWith(widget.spring.to(0, 1));
      _width.animateWith(widget.spring.to(_width.value, wide));
    }
  }

  @override
  void dispose() {
    _t.dispose();
    _width.dispose();
    super.dispose();
  }

  Widget _text(String c) => Text(
    c.isEmpty ? ' ' : c,
    style: c.isEmpty
        ? widget.style.copyWith(color: const Color(0x00000000))
        : widget.style,
    textDirection: TextDirection.ltr,
  );

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([_t, _width]),
    builder: (context, _) {
      final previous = _previous;
      final glyph = !_t.isAnimating || previous == null
          ? _text(_current)
          : _transition(previous, _current, _t.value);
      final w = _width.value;
      if (w >= 0.999 && !_width.isAnimating) return glyph;
      return ClipRect(
        child: Align(
          alignment: Alignment.centerRight,
          widthFactor: math.max(0, w),
          child: glyph,
        ),
      );
    },
  );

  Widget _transition(String from, String to, double t) {
    final ct = t.clamp(0.0, 1.0);
    if (_reduced) {
      return Stack(
        alignment: Alignment.center,
        children: [
          Opacity(opacity: 1 - ct, child: _text(from)),
          Opacity(opacity: ct, child: _text(to)),
        ],
      );
    }
    final size = widget.style.fontSize ?? 14;
    final dir = widget.countsDown ? -1.0 : 1.0;
    final travel = size * 0.6;
    final blur = size * 0.07;
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        _blurred(
          Opacity(
            opacity: (1 - ct / 0.65).clamp(0.0, 1.0),
            child: Transform.translate(
              offset: Offset(0, -dir * travel * t),
              child: Transform.scale(scale: 1 - 0.12 * ct, child: _text(from)),
            ),
          ),
          blur * ct,
        ),
        _blurred(
          Opacity(
            opacity: ((ct - 0.15) / 0.85).clamp(0.0, 1.0),
            child: Transform.translate(
              offset: Offset(0, dir * travel * (1 - t)),
              child: Transform.scale(scale: 0.88 + 0.12 * ct, child: _text(to)),
            ),
          ),
          blur * (1 - ct),
        ),
      ],
    );
  }

  static Widget _blurred(Widget child, double sigma) => sigma < 0.05
      ? child
      : ImageFiltered(
          imageFilter: ui.ImageFilter.blur(
            sigmaX: sigma * 0.35,
            sigmaY: sigma,
            tileMode: TileMode.decal,
          ),
          child: child,
        );
}

/// A self-ticking countdown to [target]: hours and minutes, ticking once a
/// minute; in the last ten minutes minutes and seconds, ticking every second.
///
/// It rebuilds only itself, and stops ticking while hidden ([TickerMode]) or
/// while the app isn't in the foreground; it resyncs on return. At zero it
/// shows [arrival] (if given) with one [shine] crossing it, and calls
/// [onArrived] once.
class HudaCountdown extends StatefulWidget {
  const HudaCountdown({
    super.key,
    required this.target,
    required this.style,
    this.unitColor,
    this.clock = DateTime.now,
    this.spring = HudaSpring.headline,
    this.unitScale = 0.38,
    this.smallUnitScale = 0.31,
    this.arrival,
    this.shine,
    this.onArrived,
  });

  final DateTime target;
  final TextStyle style;
  final Color? unitColor;
  final DateTime Function() clock;
  final HudaSpring spring;
  final double unitScale;
  final double smallUnitScale;
  final Widget? arrival;
  final Color? shine;
  final VoidCallback? onArrived;

  @override
  State<HudaCountdown> createState() => _HudaCountdownState();
}

class _HudaCountdownState extends State<HudaCountdown>
    with WidgetsBindingObserver {
  Timer? _timer;
  late Duration _left = _remaining();
  bool _visible = true;
  bool _foreground = true;
  bool _arrivedCalled = false;

  Duration _remaining() {
    final left = widget.target.toUtc().difference(widget.clock().toUtc());
    return left.isNegative ? Duration.zero : left;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final state = WidgetsBinding.instance.lifecycleState;
    _foreground = state == null || state == AppLifecycleState.resumed;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = TickerMode.valuesOf(context).enabled;
    if (visible != _visible || _timer == null) {
      _visible = visible;
      _sync();
    }
  }

  @override
  void didUpdateWidget(HudaCountdown old) {
    super.didUpdateWidget(old);
    if (old.target != widget.target) {
      _arrivedCalled = false;
      _sync();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final foreground = state == AppLifecycleState.resumed;
    if (foreground == _foreground) return;
    _foreground = foreground;
    _sync();
  }

  /// Recompute now, then sleep until the text next changes.
  void _sync() {
    _timer?.cancel();
    _timer = null;
    final left = _remaining();
    if (left != _left) setState(() => _left = left);
    if (left == Duration.zero) {
      if (!_arrivedCalled) {
        _arrivedCalled = true;
        // May run during build (didChangeDependencies): callers set state.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) widget.onArrived?.call();
        });
        WidgetsBinding.instance.scheduleFrame();
      }
      return;
    }
    if (!_visible || !_foreground) return;
    final wait =
        CountdownFormat.untilNextChange(left) + const Duration(milliseconds: 2);
    _timer = Timer(wait, () {
      if (mounted) _sync();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final pieces = CountdownFormat.event(
      _left,
      units: CountdownUnits.of(l10n),
      digits: DigitSystem.of(context),
    );
    final counter = HudaRollingText(
      pieces: pieces,
      style: widget.style,
      unitColor: widget.unitColor,
      spring: widget.spring,
      unitScale: widget.unitScale,
      smallUnitScale: widget.smallUnitScale,
    );
    final arrival = widget.arrival;
    return Semantics(
      label: CountdownFormat.spoken(_left, l10n),
      excludeSemantics: true,
      child: arrival == null
          ? counter
          : HudaArrival(
              arrived: _left == Duration.zero,
              before: counter,
              after: arrival,
              shine: widget.shine,
              spring: widget.spring,
            ),
    );
  }
}

/// Arrival: [before] (the numerals) gives way to [after] (the moment's
/// name); then one [shine] crosses it. Never loops. Reduce Motion gets a
/// plain crossfade and no shine.
class HudaArrival extends StatefulWidget {
  const HudaArrival({
    super.key,
    required this.arrived,
    required this.before,
    required this.after,
    this.shine,
    this.spring = HudaSpring.headline,
  });

  final bool arrived;
  final Widget before;
  final Widget after;
  final Color? shine;
  final HudaSpring spring;

  @override
  State<HudaArrival> createState() => _HudaArrivalState();
}

class _HudaArrivalState extends State<HudaArrival>
    with TickerProviderStateMixin {
  late final _swap = AnimationController.unbounded(
    vsync: this,
    value: widget.arrived ? 1 : 0,
  );
  late final _shine = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  @override
  void didUpdateWidget(HudaArrival old) {
    super.didUpdateWidget(old);
    if (old.arrived == widget.arrived) return;
    final target = widget.arrived ? 1.0 : 0.0;
    if (MediaQuery.disableAnimationsOf(context)) {
      _swap.animateTo(target, duration: const Duration(milliseconds: 180));
      return;
    }
    _swap.animateWith(widget.spring.to(_swap.value, target));
    if (widget.arrived && widget.shine != null) {
      _shine
        ..value = 0
        ..animateTo(
          1,
          curve: const Interval(0.25, 1, curve: Curves.easeInOutCubic),
        );
    }
  }

  @override
  void dispose() {
    _swap.dispose();
    _shine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([_swap, _shine]),
    builder: (context, _) {
      final s = _swap.value;
      final cs = s.clamp(0.0, 1.0);
      if (cs <= 0 && !_swap.isAnimating) return widget.before;
      var after = widget.after;
      final p = _shine.value;
      final shine = widget.shine;
      if (shine != null && _shine.isAnimating && p > 0 && p < 1) {
        after = ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            final band = bounds.width * 0.45;
            final left = -band + (bounds.width + band) * p;
            return LinearGradient(
              colors: [
                shine.withValues(alpha: 0),
                shine,
                shine.withValues(alpha: 0),
              ],
            ).createShader(Rect.fromLTWH(left, 0, band, bounds.height));
          },
          child: after,
        );
      }
      if (cs >= 1 && !_swap.isAnimating && !_shine.isAnimating) {
        return widget.after;
      }
      final rise = (widget.before is Text ? 14.0 : 16.0);
      return Stack(
        alignment: AlignmentDirectional.centerStart,
        children: [
          if (cs < 1)
            Opacity(
              opacity: 1 - cs,
              child: Transform.translate(
                offset: Offset(0, rise * s),
                child: ImageFiltered(
                  enabled: cs > 0.02,
                  imageFilter: ui.ImageFilter.blur(
                    sigmaX: 2 * cs,
                    sigmaY: 6 * cs,
                    tileMode: TileMode.decal,
                  ),
                  child: widget.before,
                ),
              ),
            ),
          if (cs > 0)
            Opacity(
              opacity: cs,
              child: Transform.translate(
                offset: Offset(0, -rise * (1 - s)),
                child: after,
              ),
            ),
        ],
      );
    },
  );
}
