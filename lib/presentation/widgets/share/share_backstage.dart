import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:huda/presentation/widgets/design/huda_beat.dart' show betweenFrames;

Future<T> backstage<T>(
  OverlayState overlay, {
  required Widget child,
  required BoxConstraints room,
  required Future<T> Function(RenderRepaintBoundary area) use,
  bool paint = true,
}) async {
  final stage = (await _Backstage.of(overlay)).open(room, child);
  try {
    await stage.pause();
    stage.pipeline.flushLayout();
    if (paint) {
      await stage.pause();
      stage.pipeline
        ..flushCompositingBits()
        ..flushPaint();
      await stage.pause();
    }
    return await use(stage.renderObject.child! as RenderRepaintBoundary);
  } finally {
    stage.close();
  }
}

class _Backstage extends RenderObjectWidget {
  const _Backstage({super.key});
  static final _places = Expando<GlobalKey>();

  static Future<_BackstageElement> of(OverlayState overlay) async {
    var place = _places[overlay];
    if (place == null) {
      final key = _places[overlay] = place = GlobalKey();
      overlay.insert(OverlayEntry(
        builder: (_) => Positioned(width: 0, height: 0, child: _Backstage(key: key)),
      ));
    }
    if (place.currentContext == null) await WidgetsBinding.instance.endOfFrame;
    if (place.currentContext case final _BackstageElement element) return element;
    throw StateError('The screen of a page in the making is gone');
  }

  @override
  RenderObjectElement createElement() => _BackstageElement(this);

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderConstrainedBox(additionalConstraints: const BoxConstraints());
}

class _BackstageElement extends RenderObjectElement {
  _BackstageElement(_Backstage super.widget);
  final _stages = <_StageElement>[];

  final _scope = BuildScope();
  @override
  BuildScope get buildScope => _scope;

  _StageElement open(BoxConstraints room, Widget child) {
    late final _StageElement stage;
    owner!.buildScope(this, () {
      stage = inflateWidget(_Stage(room: room, child: child), _stages.length) as _StageElement;
      _stages.add(stage);
    });
    return stage;
  }

  void close(_StageElement stage) {
    final owner = this.owner!;
    owner.buildScope(this, () {
      _stages.remove(stage);
      deactivateChild(stage);
    });
    owner.finalizeTree();
  }

  @override
  void visitChildren(ElementVisitor visitor) => _stages.toList().forEach(visitor);

  @override
  void debugVisitOnstageChildren(ElementVisitor visitor) {}

  @override
  void forgetChild(Element child) {
    _stages.remove(child);
    super.forgetChild(child);
  }

  @override
  void insertRenderObjectChild(RenderObject child, Object? slot) {}

  @override
  void moveRenderObjectChild(RenderObject child, Object? from, Object? to) {}

  @override
  void removeRenderObjectChild(RenderObject child, Object? slot) {}
}

class _Stage extends RenderObjectWidget {
  _Stage({required this.room, required Widget child})
    : child = RepaintBoundary(child: child);
  final BoxConstraints room;
  final Widget child;

  @override
  RenderObjectElement createElement() => _StageElement(this);

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderStage(room);
}

class _StageElement extends RenderObjectElement {
  _StageElement(_Stage super.widget);
  final pipeline = PipelineOwner();
  Element? _child;
  late final _BackstageElement _place;

  @override
  _RenderStage get renderObject => super.renderObject as _RenderStage;

  @override
  void mount(Element? parent, Object? newSlot) {
    super.mount(parent, newSlot);
    _place = parent! as _BackstageElement;
    pipeline.rootNode = renderObject;
    renderObject.open();
    _child = updateChild(null, (widget as _Stage).child, null);
  }

  void close() {
    if (mounted) _place.close(this);
  }

  Timer? _waits;
  Completer<void>? _pause;

  Future<void> pause() {
    final pause = _pause = Completer<void>();
    _waits = Timer(betweenFrames, pause.complete);
    return pause.future;
  }

  @override
  void deactivate() {
    _waits?.cancel();
    if (_pause case final pause? when !pause.isCompleted) {
      pause.completeError(StateError('The screen of a page in the making is gone'));
    }
    pipeline.rootNode = null;
    super.deactivate();
  }

  @override
  void unmount() {
    super.unmount();
    pipeline.dispose();
  }

  @override
  void attachRenderObject(Object? newSlot) {}

  @override
  void detachRenderObject() {}

  @override
  void visitChildren(ElementVisitor visitor) {
    if (_child case final child?) visitor(child);
  }

  @override
  void forgetChild(Element child) {
    _child = null;
    super.forgetChild(child);
  }

  @override
  void insertRenderObjectChild(RenderBox child, Object? slot) =>
      renderObject.child = child;

  @override
  void moveRenderObjectChild(RenderBox child, Object? from, Object? to) {}

  @override
  void removeRenderObjectChild(RenderBox child, Object? slot) =>
      renderObject.child = null;
}

class _RenderStage extends RenderObject
    with RenderObjectWithChildMixin<RenderBox> {
  _RenderStage(this.room);
  final BoxConstraints room;

  void open() {
    scheduleInitialLayout();
    scheduleInitialPaint(OffsetLayer()..attach(this));
  }

  @override
  bool get isRepaintBoundary => true;

  @override
  void performLayout() => child!.layout(room, parentUsesSize: true);

  @override
  void performResize() {}

  @override
  void paint(PaintingContext context, Offset offset) =>
      context.paintChild(child!, offset);

  @override
  Rect get paintBounds => Offset.zero & child!.size;

  @override
  Rect get semanticBounds => paintBounds;

  @override
  void debugAssertDoesMeetConstraints() {}
}
