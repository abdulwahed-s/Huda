import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/presentation/widgets/design/huda_calm_loop.dart';
import 'package:huda/presentation/widgets/design/ornament/ornaments.dart';

class HudaLampSpinner extends StatefulWidget {
  const HudaLampSpinner({
    super.key,
    this.size = 20,
    this.color,
    this.step = const Duration(milliseconds: 22),
  });

  final double size;

  final Color? color;

  final Duration step;

  @override
  State<HudaLampSpinner> createState() => _HudaLampSpinnerState();
}

class _HudaLampSpinnerState extends State<HudaLampSpinner> {
  final _turn = ValueNotifier<double>(0);
  late final _loop = HudaCalmLoop(
    (seconds) => _turn.value = (_turn.value + seconds / 3.2) % 1,
    step: widget.step,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loop.run(
      !MediaQuery.disableAnimationsOf(context) &&
          TickerMode.valuesOf(context).enabled,
    );
  }

  @override
  void dispose() {
    _loop.dispose();
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color =
        widget.color ??
        Theme.of(context).extension<HudaTokens>()?.ornament ??
        Theme.of(context).colorScheme.primary;
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: SizedBox.square(
          dimension: widget.size,
          child: CustomPaint(painter: _LampPainter(_turn, color)),
        ),
      ),
    );
  }
}

class _LampPainter extends CustomPainter {
  _LampPainter(this.turn, this.color) : super(repaint: turn);

  final ValueListenable<double> turn;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 1.2;
    final stroke = (size.shortestSide / 12).clamp(1.2, 2.4);
    final t = this.turn.value, turn = t * math.pi * 2;
    final breath = 0.5 + 0.2 * math.sin(t * math.pi * 4);
    final side = r * math.sqrt1_2 * 2;
    for (final (angle, alpha) in [(turn, 1.0), (turn + math.pi / 4, breath)]) {
      canvas
        ..save()
        ..translate(c.dx, c.dy)
        ..rotate(angle)
        ..drawRect(
          Rect.fromCenter(center: Offset.zero, width: side, height: side),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = stroke
            ..strokeJoin = StrokeJoin.round
            ..color = color.withValues(alpha: color.a * alpha),
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_LampPainter old) => old.turn != turn || old.color != color;
}

class HudaLamp extends StatelessWidget {
  const HudaLamp({super.key, required this.child, this.size = 40, this.ring});

  final Widget child;
  final double size;

  final Color? ring;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: tokens.chromeGradient,
        shape: BoxShape.circle,
        border: Border.all(
          color: ring ?? tokens.gilt.withValues(alpha: 0.5),
          width: 1,
        ),
      ),
      alignment: Alignment.center,
      child: IconTheme.merge(
        data: IconThemeData(color: tokens.gilt, size: size * 0.48),
        child: child,
      ),
    );
  }
}

class HudaKhatamMark extends StatelessWidget {
  const HudaKhatamMark({super.key, required this.color, this.size = 18});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Ornament(
    size: Size.square(size),
    painter: _KhatamMarkPainter(color: color),
  );
}

class _KhatamMarkPainter extends CustomPainter {
  const _KhatamMarkPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 1;
    canvas
      ..drawPath(
        OrnamentGeometry.khatam(c, r),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = (size.shortestSide / 12).clamp(1.2, 2.4)
          ..strokeJoin = StrokeJoin.round
          ..color = color,
      )
      ..drawCircle(c, r * 0.18, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_KhatamMarkPainter old) => old.color != color;
}
