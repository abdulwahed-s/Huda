import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Huda's film slate (owner's pick, 2026-12-24), with the app's five-petal
/// rosette on its board: raised and outlined for making a video, closed and
/// filled for a finished one. Android's notifications use the same pair
/// (`ic_notification_video`, `ic_notification_video_ready`).
///
/// Sized and coloured by the [IconTheme], like an [Icon].
class HudaSlate extends StatelessWidget {
  const HudaSlate({super.key, this.size, this.color, this.closed = false});

  final double? size;
  final Color? color;
  final bool closed;

  @override
  Widget build(BuildContext context) {
    final icons = IconTheme.of(context);
    final tone =
        color ?? icons.color ?? Theme.of(context).colorScheme.onSurface;
    final opacity = color == null ? icons.opacity ?? 1 : 1.0;
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size.square(size ?? icons.size ?? 24),
        painter: _SlatePainter(
          tone.withValues(alpha: tone.a * opacity),
          closed: closed,
        ),
      ),
    );
  }
}

class _SlatePainter extends CustomPainter {
  const _SlatePainter(this.color, {required this.closed});

  final Color color;
  final bool closed;

  static final Path _stick = _makeStick();
  static final Path _openFlower = _flower(const Offset(12, 15.7), 0.82, 0.7);
  static final Path _board = Path()
    ..fillType = PathFillType.evenOdd
    ..addRRect(
      RRect.fromLTRBAndCorners(
        2.6,
        8.9,
        21.4,
        21.7,
        bottomLeft: const Radius.circular(2),
        bottomRight: const Radius.circular(2),
      ),
    )
    ..addPath(_flower(const Offset(12, 15.3), 1.05, 1), Offset.zero);

  /// The clapper: a bar with three slanted stripes cut out.
  static Path _makeStick() {
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRRect(
        RRect.fromLTRBAndCorners(
          2.6,
          4.2,
          21.4,
          7.9,
          topLeft: const Radius.circular(1),
          topRight: const Radius.circular(1),
        ),
      );
    for (final x in const [6.2, 10.4, 14.6]) {
      path.addPolygon([
        Offset(x, 4.2),
        Offset(x + 2.1, 4.2),
        Offset(x + 0.6, 7.9),
        Offset(x - 1.5, 7.9),
      ], true);
    }
    return path;
  }

  /// The outside edge of the five-petal rosette, with its [heart] cut out.
  static Path _flower(Offset centre, double scale, double heart) {
    final reach = 2.6 * scale, petal = 2.05 * scale;
    final half = reach * math.sin(math.pi / 5);
    final valley =
        reach * math.cos(math.pi / 5) + math.sqrt(petal * petal - half * half);
    Offset at(int i) =>
        centre + Offset.fromDirection((-54 + i * 72) * math.pi / 180, valley);
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..moveTo(at(4).dx, at(4).dy);
    for (var i = 0; i < 5; i++) {
      path.arcToPoint(at(i), radius: Radius.circular(petal));
    }
    return path
      ..close()
      ..addOval(Rect.fromCircle(center: centre, radius: heart));
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.shortestSide / 24);
    final fill = Paint()..color = color;
    if (closed) {
      canvas
        ..drawPath(_stick, fill)
        ..drawPath(_board, fill);
      return;
    }
    canvas
      ..save()
      ..translate(3.4, 8)
      ..rotate(-12 * math.pi / 180)
      ..translate(-3.4, -8)
      ..drawPath(_stick, fill)
      ..restore()
      ..drawRRect(
        RRect.fromLTRBAndCorners(
          3.5,
          10.4,
          20.5,
          20.8,
          bottomLeft: const Radius.circular(1.2),
          bottomRight: const Radius.circular(1.2),
        ),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.7
          ..strokeJoin = StrokeJoin.round,
      )
      ..drawPath(_openFlower, fill);
  }

  @override
  bool shouldRepaint(_SlatePainter old) =>
      old.color != color || old.closed != closed;
}
