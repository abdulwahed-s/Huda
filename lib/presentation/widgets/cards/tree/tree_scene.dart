import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';

import 'tree_painter.dart';
import 'tree_play.dart';

/// The living tree under a finger. The header and the tree's own page show
/// the same [play]; only the one that is [live] moves it.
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

  /// It stands in a page that scrolls: only a sideways stroke turns the
  /// sky, and a stroke up or down is the page's.
  final bool scrolls;

  /// Where a tap landed, in the scene's own (never mirrored) places.
  final void Function(Offset at, TreeGrip on)? onTap;

  @override
  State<TreeScene> createState() => _TreeSceneState();
}

class _TreeSceneState extends State<TreeScene> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final Ticker _ticker;
  Timer? _breeze;
  Duration _last = Duration.zero;

  /// In a breeze the tree is drawn 25 times a second; under a hand, or
  /// with anything flying, as often as the screen can.
  static const _slow = Duration(milliseconds: 40);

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
    _breeze?.cancel();
    _ticker.dispose();
    super.dispose();
  }

  void _keepTime() {
    final state = WidgetsBinding.instance.lifecycleState;
    final away = state != null && state != AppLifecycleState.resumed && state != AppLifecycleState.inactive;
    final on = widget.live && _shown && !away && !widget.play.still;
    if (on && widget.play.busy) {
      _breeze?.cancel();
      _breeze = null;
      if (!_ticker.isActive) {
        _last = Duration.zero;
        _ticker.start();
      }
    } else {
      if (_ticker.isActive) _ticker.stop();
      if (!on || widget.play.asleep) {
        _breeze?.cancel();
        _breeze = null;
      } else {
        _breeze ??= Timer.periodic(_slow, (_) {
          widget.play.tick(_slow.inMicroseconds / 1e6);
          if (widget.play.busy || widget.play.asleep) _keepTime();
        });
      }
    }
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
    // The page may scroll under the finger: how far the finger itself went.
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
    // A mouse coming in from elsewhere has no speed yet.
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
