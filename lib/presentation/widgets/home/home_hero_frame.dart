import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/huda_tokens.dart';

/// The foot of a themed Home's hero on phones: a soft curve with a gilt rule, so the night
/// gives way to the page without a hard edge.
class HomeHeroCurve extends StatelessWidget {
  const HomeHeroCurve({super.key});

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return SizedBox(
      height: 28,
      width: double.infinity,
      child: CustomPaint(
        painter: _CurvePainter(
          fill: tokens.bandGradient.colors.last,
          rule: tokens.gilt.withValues(alpha: 0.55),
          stroke: tokens.stroke.hairline,
        ),
      ),
    );
  }
}

class _CurvePainter extends CustomPainter {
  const _CurvePainter({
    required this.fill,
    required this.rule,
    required this.stroke,
  });

  final Color fill;
  final Color rule;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final edge = Path()
      ..moveTo(0, 0)
      ..lineTo(0, 4)
      ..quadraticBezierTo(w / 2, size.height * 1.6, w, 4);
    canvas.drawPath(
      Path.from(edge)
        ..lineTo(w, 0)
        ..close(),
      Paint()..color = fill,
    );
    canvas.drawPath(
      Path()
        ..moveTo(0, 4)
        ..quadraticBezierTo(w / 2, size.height * 1.6, w, 4),
      Paint()
        ..color = rule
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
  }

  @override
  bool shouldRepaint(_CurvePainter old) =>
      old.fill != fill || old.rule != rule || old.stroke != stroke;
}

/// Over the status bar: clear while the hero is at the top, the chrome
/// colour once the page scrolls under it.
class HomeStatusVeil extends StatelessWidget {
  const HomeStatusVeil({super.key, required this.scroll});

  final ScrollController scroll;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    if (top <= 0) return const SizedBox.shrink();
    final chrome = context.tokens.chrome;
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      height: top,
      child: IgnorePointer(
        child: ListenableBuilder(
          listenable: scroll,
          builder: (context, _) {
            final offset = scroll.hasClients ? scroll.offset : 0.0;
            final t = (offset / 24).clamp(0.0, 1.0);
            return ColoredBox(color: chrome.withValues(alpha: chrome.a * t));
          },
        ),
      ),
    );
  }
}
