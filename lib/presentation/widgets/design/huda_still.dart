import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueListenable, kIsWeb;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

class HudaStill extends SingleChildRenderObjectWidget {
  const HudaStill({
    super.key,
    required Widget super.child,
    this.settle = const Duration(milliseconds: 80),
    this.bleed = 0,
    this.hidden,
    this.live = false,
    this.alone = false,
  });

  final Duration settle;

  final bool alone;

  final bool live;

  final double bleed;

  final Rect? hidden;

  @override
  RenderHudaStill createRenderObject(BuildContext context) => RenderHudaStill(
    ratio: MediaQuery.devicePixelRatioOf(context),
    settle: settle,
    alone: alone,
    bleed: bleed,
    hidden: hidden,
    moves: live,
    scrolling: _scrolling(context),
  );

  @override
  void updateRenderObject(BuildContext context, RenderHudaStill renderObject) =>
      renderObject
        ..ratio = MediaQuery.devicePixelRatioOf(context)
        ..settle = settle
        ..alone = alone
        ..bleed = bleed
        ..hidden = hidden
        ..live = live
        ..scrolling = _scrolling(context);

  static ValueListenable<bool>? _scrolling(BuildContext context) =>
      Scrollable.maybeOf(context)?.position.isScrollingNotifier;
}

class HudaAhead extends SingleChildRenderObjectWidget {
  const HudaAhead({super.key, required Widget super.child});

  @override
  RenderHudaAhead createRenderObject(BuildContext context) => RenderHudaAhead();
}

class RenderHudaAhead extends RenderProxyBox {
  Future<void> take() async {
    if (kIsWeb || !attached || !hasSize || size.isEmpty) return;
    final stills = RenderHudaStill._ahead = [], layer = OffsetLayer();
    try {
      final context = _StillContext(layer, Offset.zero & size);
      paint(context, Offset.zero);
      context.finish();
    } finally {
      RenderHudaStill._ahead = null;
    }
    for (final still in stills) {
      still._capture(ahead: true);
    }
    await drawn();
    layer.dispose();
  }

  static Future<void> drawn() async {
    final recorder = ui.PictureRecorder();
    Canvas(recorder);
    final last = recorder.endRecording();
    (await last.toImage(1, 1)).dispose();
    last.dispose();
  }
}

class _StillContext extends PaintingContext {
  _StillContext(super.containerLayer, super.estimatedBounds);

  void finish() => stopRecordingIfNeeded();
}

class HudaStills {
  HudaStills.ofNextFrame() {
    RenderHudaStill._ahead = _all;
  }

  final _all = <RenderHudaStill>[];

  Future<void> take() async {
    if (identical(RenderHudaStill._ahead, _all)) RenderHudaStill._ahead = null;
    if (_all.isEmpty) return;
    RenderHudaStill._takeNext(_all);
    while (_all.any(RenderHudaStill._line.contains)) {
      await Future<void>.delayed(const Duration(milliseconds: 4));
    }
    await RenderHudaAhead.drawn();
  }
}

class RenderHudaStill extends RenderProxyBox with WidgetsBindingObserver {
  RenderHudaStill({
    required this._ratio,
    required this.settle,
    this.alone = false,
    required this._bleed,
    this._hidden,
    this._moves = false,
    this._scrolling,
  });

  Duration settle;
  bool alone;

  ValueListenable<bool>? _scrolling;
  set scrolling(ValueListenable<bool>? value) {
    if (value == _scrolling) return;
    if (attached) _scrolling?.removeListener(_stopped);
    _scrolling = value;
    if (attached) value?.addListener(_stopped);
  }

  double _ratio;
  set ratio(double value) {
    if (value == _ratio) return;
    _ratio = value;
    markNeedsPaint();
  }

  double _bleed;
  set bleed(double value) {
    if (value == _bleed) return;
    _bleed = value;
    markNeedsPaint();
  }

  Rect? _hidden;
  set hidden(Rect? value) {
    if (value == _hidden) return;
    _hidden = value;
    markNeedsPaint();
  }

  bool _moves;
  set live(bool value) {
    if (value == _moves) return;
    _moves = value;
    markNeedsPaint();
  }

  ui.Image? _image;
  Rect _area = Rect.zero;

  Offset _corner = Offset.zero;

  Offset _taken = Offset.zero, _drawn = Offset.zero;
  Timer? _wait, _check;

  bool _changed = true;

  static List<RenderHudaStill>? _ahead;

  static final _line = ListQueue<RenderHudaStill>();
  static Timer? _next;
  static const _apart = Duration(milliseconds: 18);
  static int _hurry = 0;

  static const _sheet = 1200000, _width = 2048.0;

  static void _serve() {
    _next = null;
    if (_line.isEmpty) return;
    final together = <RenderHudaStill>[];
    var pixels = 0.0;
    while (_line.isNotEmpty) {
      pixels += _line.first.alone ? _sheet : _line.first._pixels;
      if (together.isNotEmpty && pixels > _sheet) break;
      together.add(_line.removeFirst());
    }
    together.length == 1 ? together.single._capture() : _captureAll(together);
    _hurry -= together.length;
    _next = Timer(_hurry > 0 ? const Duration(milliseconds: 11) : _apart, _serve);
  }

  static void _takeNext(List<RenderHudaStill> stills) {
    final others = _line.toList();
    _line
      ..clear()
      ..addAll(stills)
      ..addAll(others.where((still) => !stills.contains(still)));
    _hurry = stills.length;
    _next?.cancel();
    _next = Timer(Duration.zero, _serve);
  }

  double get _pixels => hasSize
      ? (size.width + 2 * _bleed) * (size.height + 2 * _bleed) * _ratio * _ratio
      : 0;

  static void _captureAll(List<RenderHudaStill> stills) {
    const gap = 2.0;
    final parts = <(RenderHudaStill, OffsetLayer)>[];
    var at = Offset.zero, right = 0.0, bottom = 0.0;
    for (final still in stills) {
      final painted = still._ready();
      if (painted == null) continue;
      final size = still._area.size * still._ratio;
      if (at.dx > 0 && at.dx + size.width > _width) at = Offset(0, bottom + gap);
      still._corner = at;
      right = math.max(right, at.dx + size.width);
      bottom = math.max(bottom, at.dy + size.height);
      at = at.translate(size.width.ceilToDouble() + gap, 0);
      parts.add((still, painted));
    }
    if (parts.isEmpty) return;
    ui.Scene? scene;
    try {
      final builder = ui.SceneBuilder();
      for (final (still, painted) in parts) {
        final from = still._area.shift(painted.offset);
        builder.pushTransform(
          (Matrix4.translationValues(still._corner.dx, still._corner.dy, 0)
                ..scaleByDouble(still._ratio, still._ratio, 1, 1)
                ..translateByDouble(-from.left, -from.top, 0, 1))
              .storage,
        );
        builder.pushClipRect(from, clipBehavior: Clip.hardEdge);
        painted.updateSubtreeNeedsAddToScene();
        painted.addToScene(builder);
        builder
          ..pop()
          ..pop();
      }
      scene = builder.build();
      final sheet = scene.toImageSync(right.ceil(), bottom.ceil());
      for (final (still, _) in parts) {
        still
          .._image = sheet.clone()
          .._forget()
          .._repaint();
      }
      sheet.dispose();
    } on Object catch (e) {
      debugPrint('Still art stays live: $e');
    } finally {
      scene?.dispose();
    }
  }

  void _repaint() => super.markNeedsPaint();

  void _leave() {
    _line.remove(this);
    if (_line.isEmpty) {
      _next?.cancel();
      _next = null;
    }
  }

  @visibleForTesting
  bool get still => _image != null;

  @override
  bool get isRepaintBoundary => true;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    WidgetsBinding.instance.addObserver(this);
    _scrolling?.addListener(_stopped);
  }

  @override
  void detach() {
    WidgetsBinding.instance.removeObserver(this);
    _scrolling?.removeListener(_stopped);
    _live();
    _forget();
    super.detach();
  }

  @override
  void dispose() {
    _live();
    _forget();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive || _image == null && _before == null) return;
    _live();
    _forget();
    markNeedsPaint();
  }

  (ui.Image, Rect, List<Rect>)? _before;
  OffsetLayer? _beneath;

  void _forget() {
    _before?.$1.dispose();
    _before = null;
    _beneath?.dispose();
    _beneath = null;
  }

  void _live() {
    _wait?.cancel();
    _wait = null;
    _check?.cancel();
    _check = null;
    _leave();
    _image?.dispose();
    _image = null;
  }

  void _later(Duration wait) => _wait = Timer(wait, () {
    _wait = null;
    if (!attached || _line.contains(this)) return;
    _line.add(this);
    _next ??= Timer(Duration.zero, _serve);
  });

  static const _rest = Duration(milliseconds: 400);

  void _settled([Offset? last]) => _check = Timer(_rest, () {
    _check = null;
    if (!attached || _image == null || !hasSize || _beside <= .05) return;
    final at = localToGlobal(Offset.zero);
    at == last ? super.markNeedsPaint() : _settled(at);
  });

  static double _off(double d) => d.roundToDouble() - d;

  double get _beside {
    final by = localToGlobal(Offset.zero) * _ratio - _drawn;
    return math.max(_off(by.dx).abs(), _off(by.dy).abs());
  }

  void _stopped() {
    if (_scrolling?.value ?? false) return;
    if (_image != null && hasSize && _beside > .05) super.markNeedsPaint();
  }

  @override
  void markNeedsPaint() {
    _changed = true;
    super.markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_changed) {
      if (_image case final image? when alone && !_moves && _ahead == null) {
        _before = (image.clone(), _area, [for (final part in _shown) _pixelsOf(part)]);
      }
      _live();
    }
    final image = _image;
    if (image == null) {
      _changed = false;
      if (_before case (final before, final area, final parts) when !_moves && _ahead == null) {
        _beneath?.dispose();
        final apart = _StillContext(_beneath = OffsetLayer(), Offset.zero & size);
        super.paint(apart, Offset.zero);
        apart.finish();
        _stretched(context.canvas, before, area, parts, offset);
        return _later(settle);
      }
      _forget();
      super.paint(context, offset);
      final ahead = _ahead;
      if (_moves) return;
      if (ahead != null) {
        ahead.add(this);
      } else if (!kIsWeb) {
        _later(settle);
      }
      return;
    }
    _check?.cancel();
    _settled();
    _drawn = localToGlobal(Offset.zero) * _ratio;
    final by = _drawn - _taken;
    final paint = Paint()..filterQuality = FilterQuality.low;
    final to = offset + Offset(_off(by.dx), _off(by.dy)) / _ratio;
    for (final part in _shown) {
      context.canvas.drawImageRect(image, _pixelsOf(part), part.shift(_area.topLeft + to), paint);
    }
  }

  Rect _pixelsOf(Rect part) => Rect.fromLTRB(
    part.left * _ratio,
    part.top * _ratio,
    part.right * _ratio,
    part.bottom * _ratio,
  ).shift(_corner);

  void _stretched(Canvas canvas, ui.Image image, Rect area, List<Rect> parts, Offset offset) {
    final all = parts.reduce((a, b) => a.expandToInclude(b)), to = (Offset.zero & size).inflate(_bleed).shift(offset);
    final x = to.width / all.width, y = to.height / all.height;
    for (final part in parts) {
      canvas.drawImageRect(
        image,
        part,
        Rect.fromLTRB(
          to.left + (part.left - all.left) * x,
          to.top + (part.top - all.top) * y,
          to.left + (part.right - all.left) * x,
          to.top + (part.bottom - all.top) * y,
        ),
        Paint()..filterQuality = FilterQuality.low,
      );
    }
  }

  List<Rect> get _shown {
    final all = Offset.zero & _area.size, hidden = _hidden;
    if (hidden == null) return [all];
    double pixel(double v, int by) =>
        (by < 0 ? (v * _ratio).floor() : (v * _ratio).ceil()) / _ratio;
    final at = hidden.shift(-_area.topLeft);
    final hole = Rect.fromLTRB(
      pixel(at.left, 1),
      pixel(at.top, 1),
      pixel(at.right, -1),
      pixel(at.bottom, -1),
    ).intersect(all);
    if (hole.width <= 0 || hole.height <= 0) return [all];
    return [
      Rect.fromLTRB(0, 0, all.right, hole.top),
      Rect.fromLTRB(0, hole.top, hole.left, hole.bottom),
      Rect.fromLTRB(hole.right, hole.top, all.right, hole.bottom),
      Rect.fromLTRB(0, hole.bottom, all.right, all.bottom),
    ].where((part) => part.width > 0 && part.height > 0).toList();
  }

  bool _waits = false;

  void _missed() {
    if (_waits) return;
    _waits = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _waits = false;
      if (attached && _image == null && _wait == null) _later(Duration.zero);
    });
  }

  OffsetLayer? _ready({bool ahead = false}) {
    if (!attached || _changed || _image != null || !hasSize || size.isEmpty) return null;
    final painted = _beneath ?? layer;
    if (painted is! OffsetLayer || !painted.supportsRasterization()) return null;
    if (!painted.attached && !ahead && _beneath == null) {
      _missed();
      return null;
    }
    final at = localToGlobal(Offset.zero) * _ratio;
    double start(double at) {
      final from = at - _bleed * _ratio;
      return (from.floorToDouble() - at) / _ratio;
    }

    double pixels(double from, double extent) =>
        ((extent + _bleed - from) * _ratio - .001).ceilToDouble() / _ratio;
    final left = start(at.dx), top = start(at.dy);
    _area = Rect.fromLTWH(
      left,
      top,
      pixels(left, size.width),
      pixels(top, size.height),
    );
    _taken = at;
    _corner = Offset.zero;
    return painted;
  }

  void _capture({bool ahead = false}) {
    final painted = _ready(ahead: ahead);
    if (painted == null) return;
    try {
      _image = painted.toImageSync(_area, pixelRatio: _ratio);
      _forget();
      super.markNeedsPaint();
    } on Object catch (e) {
      debugPrint('Still art stays live: $e');
      _image = null;
    }
  }
}
