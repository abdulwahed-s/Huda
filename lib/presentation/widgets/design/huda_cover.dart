import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:huda/presentation/widgets/design/huda_still.dart';
import 'package:material_ui/material_ui.dart';

class HudaCover extends SingleChildRenderObjectWidget {
  const HudaCover({super.key, required Widget super.child});

  @override
  RenderHudaCover createRenderObject(BuildContext context) => RenderHudaCover();
}

class HudaUncovered extends SingleChildRenderObjectWidget {
  const HudaUncovered({
    super.key,
    required Widget super.child,
    this.shade = false,
  });

  final bool shade;

  @override
  RenderHudaUncovered createRenderObject(BuildContext context) =>
      RenderHudaUncovered(
        shade: shade,
        ratio: MediaQuery.devicePixelRatioOf(context),
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderHudaUncovered renderObject,
  ) => renderObject.ratio = MediaQuery.devicePixelRatioOf(context);
}

final _covers = <RenderHudaCover>[];
final _uncovered = <RenderHudaUncovered>{};

class RenderHudaCover extends RenderProxyBox {
  Rect? _at;

  Rect? get area => attached && hasSize
      ? MatrixUtils.transformRect(getTransformTo(null), Offset.zero & size)
      : null;

  void _arrivals() {
    _Rest.later();
    for (final page in _uncovered) {
      page.markNeedsPaint();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _covers.add(this);
    _arrivals();
  }

  @override
  void detach() {
    _covers.remove(this);
    _arrivals();
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final at = area;
    if (at != _at) {
      _at = at;
      _Rest.moved();
      for (final page in _uncovered) {
        page._follow();
      }
    }
    super.paint(context, offset);
  }
}

abstract final class _Rest {
  static const _settle = Duration(milliseconds: 100);
  static Timer? _wait;

  static int _vain = 0;
  static var _quiet = <RenderHudaUncovered>[];

  static bool _holds = false, _missed = false;

  static (ui.Image, Rect, List<RenderHudaUncovered>)? _early;

  static void before(RenderObject navigator) {
    _drop();
    if (RenderHudaUncovered.off || _covers.isNotEmpty) return;
    final all = _uncovered.where((page) => page._layer != null && !page._holds(navigator)).toList();
    final pages = all.where((page) => !all.any((other) => other._holds(page))).toList();
    if (pages.isEmpty || !pages.every((page) => page.hasSize && _plain(page._layer!))) return;
    pages.sort((a, b) => a._beneath.length - b._beneath.length);
    final area = _pixels(pages.last);
    if (area.width < 1 || area.height < 1) return;
    _early = (_image(pages, area, pages.last.ratio), area, pages);
  }

  static void _drop() {
    _early?.$1.dispose();
    _early = null;
  }

  static void _arrive(RenderHudaUncovered shade) {
    final early = _early;
    if (early == null) return;
    _early = null;
    final (image, area, pages) = early;
    if (_quiet.isNotEmpty || !pages.every((page) => page._layer != null)) return image.dispose();
    for (final page in pages) {
      page._layer!.hide();
    }
    _quiet = [...pages, shade];
    shade._own!.lay(_at(image, area, shade));
    _holds = true;
    _missed = false;
  }

  static Future<void> release() async {
    if (!_holds) return;
    if (_missed) {
      _missed = false;
      if (!_begin(quietly: true)) _missed = true;
      await RenderHudaAhead.drawn().timeout(const Duration(milliseconds: 100), onTimeout: () {});
      if (!_holds) return;
    }
    _holds = false;
    _missed ? later() : SchedulerBinding.instance.ensureVisualUpdate();
  }

  static void later({bool vain = false}) {
    if (_holds && vain) {
      _missed = true;
      return;
    }
    _holds = false;
    _vain = vain ? math.min(_vain + 1, 5) : 0;
    final quiet = _quiet;
    if (quiet.isNotEmpty) {
      _quiet = [];
      for (final page in quiet) {
        page._own?.show();
      }
      SchedulerBinding.instance
        ..addPostFrameCallback((_) {
          for (final page in quiet) {
            if (page.attached) page._follow();
          }
        })
        ..ensureVisualUpdate();
    }
    _again();
  }

  static void moved() {
    if (HudaSheetRoute.leaves) return;
    _vain = 0;
    if (_quiet.isEmpty) _again();
  }

  static void leave() {
    _vain = 0;
    _drop();
    if (_holds && _missed) return later();
    _holds = false;
    if (_quiet.isEmpty) _again();
  }

  static void _again() {
    _wait?.cancel();
    _wait = _covers.isEmpty || RenderHudaUncovered.off || kIsWeb
        ? null
        : Timer(
            HudaSheetRoute.leaves && _vain < 2
                ? Duration.zero
                : _settle * (1 << _vain),
            () {
              if (!_holds) _begin();
            },
          );
  }

  static bool _begin({bool quietly = false}) {
    _wait = null;
    if (_covers.isEmpty || HudaSheetRoute._apart > 0) return false;
    final seen = <RenderHudaUncovered>[];
    final top = _covers.last;
    for (final page in _uncovered) {
      if (page._layer == null) continue;
      if (page.shown != null) {
        seen.add(page);
      } else if (!page._holds(top) && !page._beneath.contains(top)) {
        return false;
      }
    }
    final order = {for (final (i, page) in seen.indexed) page: i};
    seen.sort((a, b) {
      final by = a._beneath.length - b._beneath.length;
      return by != 0 ? by : order[a]! - order[b]!;
    });
    if (seen.length < 2 || !seen.last.shade) return false;
    final shade = seen.last, pages = seen.sublist(0, seen.length - 1);
    if (!pages.every((page) => _plain(page._layer!))) return false;
    final area = _pixels(shade);
    if (area.width < 1 || area.height < 1) return false;
    for (final page in pages) {
      page._clip.layer?.clipRect = page._without(top);
    }
    final image = _image(pages, area, shade.ratio);
    _quiet = seen;
    for (final page in pages) {
      page._layer!.hide();
    }
    shade._layer!.lay(_at(image, area, shade));
    if (!quietly) SchedulerBinding.instance.ensureVisualUpdate();
    return true;
  }

  static Rect _pixels(RenderHudaUncovered page) {
    final at = page.localToGlobal(Offset.zero), ratio = page.ratio;
    return Rect.fromLTRB(
      (at.dx * ratio).floorToDouble(),
      (at.dy * ratio).floorToDouble(),
      ((at.dx + page.size.width) * ratio).ceilToDouble(),
      ((at.dy + page.size.height) * ratio).ceilToDouble(),
    );
  }

  static ui.Image _image(List<RenderHudaUncovered> pages, Rect area, double ratio) {
    final builder = ui.SceneBuilder()
      ..pushTransform(
        (Matrix4.diagonal3Values(ratio, ratio, 1)
              ..setTranslationRaw(-area.left, -area.top, 0))
            .storage,
      );
    for (final page in pages) {
      page._layer!.take(builder, page.localToGlobal(Offset.zero));
    }
    builder.pop();
    final scene = builder.build();
    try {
      return scene.toImageSync(area.width.toInt(), area.height.toInt());
    } finally {
      scene.dispose();
    }
  }

  static ui.Picture _at(ui.Image image, Rect area, RenderHudaUncovered shade) {
    final at = shade.localToGlobal(Offset.zero), ratio = shade.ratio;
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawImageRect(
      image,
      Offset.zero & area.size,
      Rect.fromLTRB(
        area.left / ratio,
        area.top / ratio,
        area.right / ratio,
        area.bottom / ratio,
      ).shift(-at),
      Paint(),
    );
    image.dispose();
    return recorder.endRecording();
  }

  static bool _plain(Layer layer) {
    if (layer is TextureLayer || layer is PlatformViewLayer) return false;
    if (layer is! ContainerLayer) return true;
    for (var at = layer.firstChild; at != null; at = at.nextSibling) {
      if (!_plain(at)) return false;
    }
    return true;
  }
}

class _UncoveredLayer extends OffsetLayer {
  bool _hidden = false, _own = false, _taking = false;
  ui.Picture? _under;
  Rect _seen = RenderHudaUncovered._all;

  void hide() {
    _hidden = _own = true;
    markNeedsAddToScene();
  }

  void lay(ui.Picture under) {
    _under?.dispose();
    _under = under;
    markNeedsAddToScene();
  }

  void show() {
    _hidden = false;
    _under?.dispose();
    _under = null;
    if (attached) markNeedsAddToScene();
  }

  void cut(Rect seen) {
    if (seen == _seen) return;
    _seen = seen;
    if (_under != null) markNeedsAddToScene();
  }

  void take(ui.SceneBuilder builder, Offset at) {
    _taking = true;
    builder.pushOffset(at.dx - offset.dx, at.dy - offset.dy);
    updateSubtreeNeedsAddToScene();
    addToScene(builder);
    builder.pop();
    _taking = false;
  }

  @override
  void addToScene(ui.SceneBuilder builder) {
    if (_taking) return super.addToScene(builder);
    if (_hidden && !_own && _Rest._holds) {
      _Rest._missed = true;
    } else if (_hidden && !_own) {
      _hidden = false;
      SchedulerBinding.instance.addPostFrameCallback(
        (_) => _Rest.later(vain: true),
      );
    }
    _own = false;
    if (!_hidden && _under == null) return super.addToScene(builder);
    engineLayer = builder.pushOffset(
      offset.dx,
      offset.dy,
      oldLayer: engineLayer as ui.OffsetEngineLayer?,
    );
    if (_under case final picture?) {
      builder
        ..pushClipRect(_seen, clipBehavior: Clip.hardEdge)
        ..addPicture(Offset.zero, picture)
        ..pop();
      addChildrenToScene(builder);
    }
    builder.pop();
  }

  @override
  void dispose() {
    _under?.dispose();
    _under = null;
    super.dispose();
  }
}

class RenderHudaUncovered extends RenderProxyBox {
  RenderHudaUncovered({this.shade = false, this.ratio = 1})
    : _beneath = Set.of(_covers);

  final bool shade;
  double ratio;

  final Set<RenderHudaCover> _beneath;

  static const corner = 48.0;

  @visibleForTesting
  static bool off = false;

  @visibleForTesting
  double? shown;

  @visibleForTesting
  bool get rests => (_layer?._hidden ?? false) || _layer?._under != null;

  @visibleForTesting
  double left = 0;

  final _clip = LayerHandle<ClipRectLayer>();

  @override
  bool get isRepaintBoundary => true;

  @override
  OffsetLayer updateCompositedLayer({required covariant OffsetLayer? oldLayer}) =>
      oldLayer ?? _UncoveredLayer();

  _UncoveredLayer? get _own {
    final own = layer;
    return own is _UncoveredLayer ? own : null;
  }

  _UncoveredLayer? get _layer => (_own?.attached ?? false) ? _own : null;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _uncovered.add(this);
    _Rest.later();
  }

  @override
  void detach() {
    _uncovered.remove(this);
    _Rest.later();
    super.detach();
  }

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }

  bool _holds(RenderObject cover) {
    for (var at = cover.parent; at != null; at = at.parent) {
      if (at == this) return true;
    }
    return false;
  }

  Iterable<RenderHudaCover> get _above =>
      _covers.where((cover) => !_beneath.contains(cover) && !_holds(cover));

  (double, double?) _open(RenderHudaCover? except) {
    if (size.isEmpty) return (0, null);
    var left = 0.0;
    double? open;
    Rect? own;
    for (final cover in _above) {
      if (cover == except) continue;
      final area = cover.area;
      if (area == null) continue;
      if (own == null) {
        own = localToGlobal(Offset.zero) & size;
        final end = localToGlobal(size.bottomRight(Offset.zero));
        if ((end - own.bottomRight).distance > .01) return (0, null);
      }
      if (area.left > own.left + .01 || area.right < own.right - .01) continue;
      if (area.top <= own.top + .01) {
        left = math.max(left, area.bottom - own.top - 2);
      }
      if (area.bottom < own.bottom - .01) continue;
      final until = area.top - own.top + corner;
      if (until < (open ?? size.height)) open = until < 0 ? 0 : until;
    }
    return (left, open);
  }

  static const _all = Rect.fromLTRB(-1e4, -1e4, 1e4, 1e4);

  Rect get _seen {
    final (top, open) = _open(null);
    left = top;
    shown = open;
    return _part(top, open);
  }

  Rect _without(RenderHudaCover cover) {
    final (top, open) = _open(cover);
    return _part(top, open);
  }

  Rect _part(double top, double? open) => open == null && top <= 0
      ? _all
      : Rect.fromLTRB(0, top, size.width, math.max(top, open ?? size.height));

  void _follow() {
    if (!hasSize) return;
    final seen = _seen, own = _layer;
    if (own?._hidden ?? false) return;
    own?.cut(seen);
    _clip.layer?.clipRect = seen;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_layer?._hidden ?? false) _Rest.later(vain: true);
    if (shade) _Rest._arrive(this);
    if (off || _above.isEmpty) {
      shown = null;
      left = 0;
      _clip.layer = null;
      return super.paint(context, offset);
    }
    final seen = _seen;
    _layer?.cut(seen);
    _clip.layer = context.pushClipRect(
      true,
      offset,
      seen,
      super.paint,
      clipBehavior: Clip.hardEdge,
      oldLayer: _clip.layer,
    );
  }
}

class HudaSheetRoute<T> extends ModalBottomSheetRoute<T> {
  HudaSheetRoute({
    required BuildContext context,
    required WidgetBuilder builder,
    required Color barrierColor,
    super.constraints,
    super.anchorPoint,
    super.sheetAnimationStyle,
  }) : super(
         builder: (context) =>
             HudaCover(child: RepaintBoundary(child: builder(context))),
         capturedThemes: InheritedTheme.capture(
           from: context,
           to: Navigator.of(context).context,
         ),
         isScrollControlled: true,
         showDragHandle: false,
         modalBarrierColor: barrierColor,
         barrierLabel: MaterialLocalizations.of(context).scrimLabel,
         barrierOnTapHint: MaterialLocalizations.of(context).scrimOnTapHint(
           MaterialLocalizations.of(context).bottomSheetLabel,
         ),
       );

  static final _leaving = ValueNotifier<int>(0);

  static bool get leaves => _leaving.value > 0;
  static Listenable get leaving => _leaving;

  @visibleForTesting
  static bool waits =
      !kIsWeb && !Platform.environment.containsKey('FLUTTER_TEST');

  static int _apart = 0;
  bool _alone = true;

  void _on(Route<dynamic>? route) {
    final alone = route == null || route is PageRoute || route is HudaSheetRoute;
    if (alone == _alone) return;
    _alone = alone;
    _apart += alone ? -1 : 1;
    if (!alone) _Rest._drop();
  }

  @override
  void didChangePrevious(Route<dynamic>? previousRoute) {
    super.didChangePrevious(previousRoute);
    _on(previousRoute);
  }

  @override
  TickerFuture didPush() {
    final going = super.didPush();
    if (!waits || transitionDuration == Duration.zero) return going;
    final sheet = controller!..stop(canceled: false);
    if (navigator!.context.findRenderObject() case final at?) _Rest.before(at);
    final stills = HudaStills.ofNextFrame();
    SchedulerBinding.instance.addPostFrameCallback((_) async {
      await stills.take().timeout(
        const Duration(milliseconds: 100),
        onTimeout: () {},
      );
      isActive && sheet.value == 0
          ? sheet.forward().whenCompleteOrCancel(_Rest.release)
          : await _Rest.release();
    });
    return going;
  }

  bool _goes = false;

  void _go(bool goes) {
    if (goes == _goes) return;
    _goes = goes;
    void tell() {
      _leaving.value += goes ? 1 : -1;
      if (goes) _Rest.leave();
    }

    SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks
        ? SchedulerBinding.instance.addPostFrameCallback((_) => tell())
        : tell();
  }

  @override
  bool didPop(T? result) {
    _go(true);
    return super.didPop(result);
  }

  @override
  void dispose() {
    _go(false);
    _on(null);
    super.dispose();
  }

  @override
  Widget buildModalBarrier() =>
      HudaUncovered(shade: true, child: super.buildModalBarrier());

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => HudaUncovered(
    child: super.buildPage(context, animation, secondaryAnimation),
  );
}

class HudaPageTransitions extends PageTransitionsBuilder {
  const HudaPageTransitions(this.platform);
  final PageTransitionsBuilder platform;

  @override
  Duration get transitionDuration => platform.transitionDuration;

  @override
  Duration get reverseTransitionDuration => platform.reverseTransitionDuration;

  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      platform.delegatedTransition;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => platform.buildTransitions<T>(
    route,
    context,
    animation,
    secondaryAnimation,
    HudaUncovered(child: child),
  );
}
