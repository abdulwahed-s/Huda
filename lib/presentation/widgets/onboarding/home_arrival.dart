import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/data/models/home/home_preferences.dart';

/// Only the first visit carries a choice from the illustrated review.
/// All other entries and subsequent pushes use the app's page transitions.
class HomeArrival {
  const HomeArrival(this.theme, {required this.reducedMotion});

  final HomeThemeId theme;
  final bool reducedMotion;

  static MaterialPageRoute<dynamic> route(
    RouteSettings settings,
    WidgetBuilder builder,
  ) {
    final arrival = settings.arguments;
    if (arrival is! HomeArrival) {
      return MaterialPageRoute(settings: settings, builder: builder);
    }
    return _FirstHomeRoute(
      settings: settings,
      builder: builder,
      arrival: arrival,
    );
  }
}

class _FirstHomeRoute extends MaterialPageRoute<dynamic> {
  _FirstHomeRoute({
    required super.settings,
    required super.builder,
    required this.arrival,
  }) : super(allowSnapshotting: false);

  final HomeArrival arrival;

  @override
  Duration get transitionDuration =>
      arrival.reducedMotion ? Duration.zero : const Duration(milliseconds: 560);

  // Keep the outgoing setup in place under the advancing edge. In
  // particular the system's predictive fade must not whiten the artwork.
  @override
  bool canTransitionFrom(TransitionRoute<dynamic> previousRoute) => false;

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (animation.isCompleted || animation.status == AnimationStatus.reverse) {
      return super.buildTransitions(
        context,
        animation,
        secondaryAnimation,
        child,
      );
    }
    if (arrival.reducedMotion || MediaQuery.disableAnimationsOf(context)) {
      return child;
    }
    final edge = _Edge(animation, arrival.theme);
    return RepaintBoundary(
      child: CustomPaint(
        foregroundPainter: _GiltEdge(edge, context.tokens.gilt),
        child: ClipPath(clipper: edge, child: child),
      ),
    );
  }
}

class _Edge extends CustomClipper<Path> {
  _Edge(this.animation, this.home) : super(reclip: animation);

  final Animation<double> animation;
  final HomeThemeId home;

  @override
  Path getClip(Size size) {
    final w = size.width;
    final depth = size.shortestSide * .13;
    final t = Curves.easeInOutCubic.transform(animation.value);
    final y = -depth - 8 + (size.height + depth * 2 + 16) * t;
    final path = Path()
      ..moveTo(0, -depth - 12)
      ..lineTo(0, y);
    switch (home) {
      case HomeThemeId.prayerToday:
        for (var i = 0; i < 5; i++) {
          path.quadraticBezierTo(
            w * (i + .5) / 5,
            y + depth,
            w * (i + 1) / 5,
            y,
          );
        }
      case HomeThemeId.quranJourney:
        path
          ..cubicTo(
            w * .20,
            y + depth,
            w * .30,
            y - depth,
            w * .50,
            y + depth * .38,
          )
          ..cubicTo(w * .70, y - depth, w * .80, y + depth, w, y);
      case HomeThemeId.classic:
        path
          ..lineTo(w / 2, y + depth)
          ..lineTo(w, y);
    }
    return path
      ..lineTo(w, -depth - 12)
      ..close();
  }

  @override
  bool shouldReclip(_Edge oldClipper) =>
      animation != oldClipper.animation || home != oldClipper.home;
}

class _GiltEdge extends CustomPainter {
  _GiltEdge(this.edge, this.tint) : super(repaint: edge.animation);
  final _Edge edge;
  final Color tint;

  @override
  void paint(Canvas canvas, Size size) {
    final path = edge.getClip(size);
    // Put the two vertical sides of the clip outside the visible page.
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(2, 0, size.width - 4, size.height));
    canvas.drawPath(
      path,
      Paint()
        ..color = tint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GiltEdge old) =>
      tint != old.tint || edge.shouldReclip(old.edge);
}
