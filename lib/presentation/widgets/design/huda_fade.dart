import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

class HudaFade extends StatefulWidget {
  const HudaFade({super.key, required this.opacity, required this.child});

  final double opacity;
  final Widget child;

  @override
  State<HudaFade> createState() => _HudaFadeState();
}

class _HudaFadeState extends State<HudaFade> {
  final _picture = SnapshotController();

  void _set() =>
      _picture.allowSnapshotting = widget.opacity > 0 && widget.opacity < 1;

  @override
  void initState() {
    super.initState();
    _set();
  }

  @override
  void didUpdateWidget(HudaFade oldWidget) {
    super.didUpdateWidget(oldWidget);
    _set();
  }

  @override
  void dispose() {
    _picture.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SnapshotWidget(
    controller: _picture,
    mode: SnapshotMode.permissive,
    painter: _Fade(widget.opacity),
    child: widget.child,
  );
}

class _Fade extends SnapshotPainter {
  _Fade(this.opacity);
  final double opacity;

  @override
  void paint(
    PaintingContext context,
    Offset offset,
    Size size,
    PaintingContextCallback painter,
  ) {
    if (opacity > 0) painter(context, offset);
  }

  @override
  void paintSnapshot(
    PaintingContext context,
    Offset offset,
    Size size,
    ui.Image image,
    Size sourceSize,
    double pixelRatio,
  ) => context.canvas.drawImageRect(
    image,
    Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
    offset & Size(image.width / pixelRatio, image.height / pixelRatio),
    Paint()
      ..filterQuality = FilterQuality.low
      ..color = Color.fromRGBO(0, 0, 0, opacity),
  );

  @override
  bool shouldRepaint(_Fade old) => old.opacity != opacity;
}
