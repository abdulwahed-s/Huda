import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:huda/presentation/widgets/design/huda_beat.dart';

import 'tree_painter.dart';
import 'tree_play.dart';

class TreeScene extends StatefulWidget {
  const TreeScene({
    super.key,
    required this.play,
    required this.look,
    required this.place,
    required this.size,
    required this.live,
    this.scrolls = false,
    this.onTap,
  });
  final TreePlay play;
  final TreeLook look;
  final TreePlace place;
  final Size size;
  final bool live;

  final bool scrolls;

  final void Function(Offset at, TreeGrip on)? onTap;

  @override
  State<TreeScene> createState() => _TreeSceneState();
}

class _TreeSceneState extends State<TreeScene> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final Ticker _ticker;
  late final _breeze = HudaBeat(_blow, every: () => HudaBeat.refreshes(_slow));
  Duration _last = Duration.zero;

  static const _slow = Duration(milliseconds: 40);

  double _owed = 0;
  Timer? _between;

  int? _finger;
  Offset _was = Offset.zero;
  Duration _when = Duration.zero;
  bool _shown = true;
  MouseCursor _cursor = MouseCursor.defer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ticker = createTicker(_beat);
    _settle();
  }

  void _settle() => widget.play
    ..place = widget.place
    ..size = widget.size;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final shown = TickerMode.valuesOf(context).enabled;
    if (shown && !_shown) widget.play.wake();
    _shown = shown;
    _keepTime();
  }

  @override
  void didUpdateWidget(TreeScene old) {
    super.didUpdateWidget(old);
    if (widget.live) _settle();
    _keepTime();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      widget.play.wake();
      setState(widget.play.art.forget);
    }
    _keepTime();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _rest();
    _ticker.dispose();
    super.dispose();
  }

  void _keepTime() {
    final state = WidgetsBinding.instance.lifecycleState;
    final away = state != null && state != AppLifecycleState.resumed && state != AppLifecycleState.inactive;
    final on = widget.live && _shown && !away && !widget.play.still;
    if (on && widget.play.busy) {
      _rest();
      if (!_ticker.isActive) {
        _last = Duration.zero;
        _ticker.start();
      }
    } else {
      if (_ticker.isActive) _ticker.stop();
      if (!on || widget.play.asleep) {
        _rest();
      } else if (!_breeze.isActive) {
        _last = Duration.zero;
        _breeze.start();
      }
    }
  }

  void _rest() {
    _breeze.stop();
    _between?.cancel();
    _between = null;
    _owed = 0;
    widget.play.art.drop();
  }

  void _blow(Duration at) {
    final dt = (at - _last).inMicroseconds / 1e6;
    _last = at;
    if (dt > 0) {
      _owed += math.min(dt, .1);
      if (widget.play.art.ready) {
        widget.play.turnPage();
      } else {
        widget.play.tick(math.max(.001, _owed));
        _owed = 0;
      }
      if (widget.play.busy || widget.play.asleep) _keepTime();
    }
    _between?.cancel();
    _between = _breeze.isActive ? Timer(const Duration(milliseconds: 4), _drawAhead) : null;
  }

  void _drawAhead() {
    _between = null;
    if (!mounted || !_breeze.isActive || SchedulerBinding.instance.hasScheduledFrame) return;
    final play = widget.play, by = (_owed + HudaBeat.refreshes(_slow) / HudaBeat.hz).clamp(.001, .1);
    play.tick(by, show: false);
    _owed -= by;
    if (!play.busy && !play.asleep) play.art.prepare(TreePainter(play, widget.look, widget.place));
  }

  void _beat(Duration at) {
    final dt = (at - _last).inMicroseconds / 1e6;
    _last = at;
    widget.play.tick(dt.clamp(.001, .05));
    if (!widget.play.busy) _keepTime();
  }

  Offset _at(Offset p) => widget.look.mirror ? Offset(widget.size.width - p.dx, p.dy) : p;

  void _down(PointerDownEvent e) {
    if (_finger != null || !widget.live) return;
    _finger = e.pointer;
    _was = _at(e.localPosition);
    _when = e.timeStamp;
    widget.play.down(_was);
    _keepTime();
  }

  double _step(PointerEvent e) {
    final dt = (e.timeStamp - _when).inMicroseconds / 1e6;
    _when = e.timeStamp;
    return math.max(.004, dt);
  }

  void _move(PointerMoveEvent e) {
    if (e.pointer != _finger) return;
    final at = _at(e.localPosition), dt = _step(e);
    final by = widget.look.mirror ? Offset(-e.localDelta.dx, e.localDelta.dy) : e.localDelta;
    widget.play.move(at, by, dt);
    _was = at;
    _keepTime();
  }

  void _hover(PointerHoverEvent e) {
    if (!widget.live || _finger != null) return;
    final at = _at(e.localPosition), dt = _step(e);
    final cursor = widget.play.over(at) ? SystemMouseCursors.click : MouseCursor.defer;
    if (cursor != _cursor) setState(() => _cursor = cursor);
    if (dt < .12) widget.play.hover(at, at - _was, dt);
    _was = at;
    _keepTime();
  }

  void _up(PointerEvent e) {
    if (e.pointer != _finger) return;
    _finger = null;
    widget.play.up();
    _keepTime();
  }

  void _turn(DragUpdateDetails d) {
    widget.play.turn(widget.look.mirror ? -d.delta.dx : d.delta.dx);
    _keepTime();
  }

  @override
  Widget build(BuildContext context) {
    void tap(TapUpDetails d) {
      final at = _at(d.localPosition);
      widget.onTap?.call(at, widget.play.gripAt(at));
      _keepTime();
    }

    return MouseRegion(
      cursor: _cursor,
      child: Listener(
      onPointerDown: _down,
      onPointerMove: _move,
      onPointerUp: _up,
      onPointerCancel: _up,
      onPointerHover: _hover,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTapUp: tap,
        onHorizontalDragUpdate: widget.scrolls ? _turn : null,
        onPanUpdate: widget.scrolls ? null : _turn,
        child: RepaintBoundary(
          child: CustomPaint(
            size: widget.size,
            isComplex: true,
            willChange: true,
            painter: TreePainter(widget.play, widget.look, widget.place, live: widget.live),
          ),
        ),
      ),
      ),
    );
  }
}
