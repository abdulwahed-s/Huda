import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/capitals.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/presentation/widgets/design/huda_motion.dart';

/// Paper and ink for the onboarding sheet only. Keep Huda's palette, font
/// family and night theme so the stage and the rest of the app are unchanged.
ThemeData petalTheme(ThemeData page) {
  final base = page.colorScheme;
  final night = base.brightness == Brightness.dark;
  final tokens = page.extension<HudaTokens>()!;
  final scheme = night
      ? base
      : base.copyWith(
          surface: const Color(0xfffffaf0),
          surfaceContainerLowest: const Color(0xfffffdf8),
          surfaceContainerLow: const Color(0xfff6f2e9),
          surfaceContainerHigh: const Color(0xfff6efdf),
          surfaceContainerHighest: const Color(0xffeae3d4),
          outlineVariant: const Color(0xffded4bf),
          onSurface: Color.lerp(base.onSurface, base.primary, .52),
          onSurfaceVariant: Color.lerp(
            base.onSurfaceVariant,
            base.primary,
            .25,
          ),
        );
  final text = page.textTheme.apply(
    bodyColor: scheme.onSurface,
    displayColor: scheme.onSurface,
  );
  final line = scheme.outlineVariant;
  WidgetStateProperty<Color> switched(Color active, Color inactive) =>
      WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? active : inactive,
      );
  return page.copyWith(
    colorScheme: scheme,
    textTheme: text,
    cardTheme: page.cardTheme.copyWith(
      color: scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: tokens.radius.card,
        side: BorderSide(color: line),
      ),
    ),
    dividerTheme: page.dividerTheme.copyWith(color: line),
    listTileTheme: page.listTileTheme.copyWith(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
      horizontalTitleGap: 12,
      minVerticalPadding: 10,
      titleTextStyle: text.titleMedium?.copyWith(fontSize: 16),
      subtitleTextStyle: text.bodyMedium?.copyWith(
        fontSize: 14,
        height: 1.32,
        color: scheme.onSurfaceVariant,
      ),
    ),
    switchTheme: page.switchTheme.copyWith(
      trackColor: switched(tokens.lit, scheme.surfaceContainerHighest),
      trackOutlineColor: switched(tokens.lit, scheme.outline),
      trackOutlineWidth: const WidgetStatePropertyAll(1),
      thumbColor: switched(tokens.gilt, scheme.onSurfaceVariant),
      thumbIcon: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? Icon(Icons.check_rounded, color: tokens.chrome, size: 16)
            : null,
      ),
    ),
  );
}

Color petalSelection(ColorScheme scheme) => Color.alphaBlend(
  scheme.primary.withValues(
    alpha: scheme.brightness == Brightness.dark ? .14 : .085,
  ),
  scheme.surfaceContainerLowest,
);

/// A section heading between tapered rules in the palette's details. The words can wrap.
class PetalHeading extends StatelessWidget {
  const PetalHeading(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final gold = context.tokens.ornament;
    Widget rule(bool end) => Container(
      width: 32,
      height: 1,
      margin: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: end
              ? AlignmentDirectional.centerStart
              : AlignmentDirectional.centerEnd,
          end: end
              ? AlignmentDirectional.centerEnd
              : AlignmentDirectional.centerStart,
          colors: [gold.withValues(alpha: .7), gold.withValues(alpha: 0)],
        ),
      ),
    );
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Semantics(
      header: true,
      headingLevel: 1,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          rule(false),
          Flexible(
            child: Text(
              context.capitals(text),
              textAlign: TextAlign.center,
              style: context.type.eyebrow.copyWith(
                color: gold,
                fontSize: rtl ? 14 : 12,
                letterSpacing: rtl ? 0 : 1.5,
                fontFamilyFallback:
                    theme.textTheme.labelSmall?.fontFamilyFallback,
              ),
            ),
          ),
          rule(true),
        ],
      ),
    );
  }
}

/// The outer frame, inner gilt line and paper fill animate independently of
/// the contents. Their thickness never moves text or changes the hit target.
class PetalChoice extends StatelessWidget {
  const PetalChoice({
    super.key,
    required this.selected,
    required this.onTap,
    required this.child,
    this.solid = false,
    this.minHeight = 56,
  });

  final bool selected, solid;
  final VoidCallback? onTap;
  final Widget child;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = context.tokens;
    final motion = tokens.motion;
    final duration = motion.of(context, motion.medium);
    final active = solid ? tokens.lit : scheme.primary;
    final radius = solid ? tokens.radius.md : tokens.radius.lg;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      child: HudaPressable(
        child: Material(
          animationDuration: duration,
          color: selected
              ? (solid ? active : petalSelection(scheme))
              : scheme.surfaceContainerLowest,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radius),
            side: BorderSide(
              color: selected ? active : scheme.outlineVariant,
              width: selected ? 1.5 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap == null
                ? null
                : () {
                    if (!selected) HudaHaptics.selection(context);
                    onTap!();
                  },
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: minHeight),
              child: Padding(
                padding: const EdgeInsets.all(3.25),
                child: AnimatedContainer(
                  duration: duration,
                  curve: motion.standard,
                  foregroundDecoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(radius - 3.25),
                    border: Border.all(
                      color: (solid ? tokens.gilt : tokens.ornament)
                          .withValues(alpha: selected ? (solid ? .98 : .64) : 0),
                      width: .85,
                    ),
                  ),
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Reserve the same space in both states, including beside the Mushaf name.
class PetalSeal extends StatelessWidget {
  const PetalSeal(this.selected, {super.key, this.size = 24});
  final bool selected;
  final double size;

  @override
  Widget build(BuildContext context) {
    final motion = context.tokens.motion;
    final colors = Theme.of(context).colorScheme;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: selected ? 1.0 : 0.0),
      duration: motion.of(context, motion.medium),
      curve: motion.standard,
      builder: (context, progress, _) => CustomPaint(
        size: Size.square(size),
        painter: _SealPainter(
          colors.primary,
          colors.onPrimary,
          Color.lerp(context.tokens.gilt, colors.primary, .15)!,
          progress,
        ),
      ),
    );
  }
}

class _SealPainter extends CustomPainter {
  const _SealPainter(this.fill, this.ink, this.edge, this.progress);

  final Color fill, ink, edge;
  final double progress;

  static final Path _flower = _makeFlower();
  static Path _makeFlower() {
    const arc = math.pi / 10;
    Offset point(double r, double a) =>
        Offset(r * math.cos(a), r * math.sin(a));
    final path = Path()..moveTo(9, 0);
    for (var i = 0; i < 10; i++) {
      final peak = point(15.2, (2 * i + 1) * arc);
      final end = point(9, (2 * i + 2) * arc);
      path.quadraticBezierTo(peak.dx, peak.dy, end.dx, end.dy);
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (progress == 0) return;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.shortestSide / 26 * (.6 + .4 * progress));
    canvas.rotate(-.45 * (1 - progress));
    canvas.drawPath(_flower, Paint()..color = fill.withValues(alpha: progress));
    canvas.drawPath(
      _flower,
      Paint()
        ..color = edge.withValues(alpha: progress)
        ..style = PaintingStyle.stroke
        ..strokeWidth = .9,
    );
    canvas.drawPath(
      Path()
        ..moveTo(-5, 0)
        ..lineTo(-1.4, 3.6)
        ..lineTo(5, -3.6),
      Paint()
        ..color = ink.withValues(alpha: progress)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 2.1,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SealPainter oldDelegate) =>
      fill != oldDelegate.fill ||
      ink != oldDelegate.ink ||
      edge != oldDelegate.edge ||
      progress != oldDelegate.progress;
}

class PetalAlertIcon extends StatelessWidget {
  const PetalAlertIcon(this.icon, {super.key, required this.selected});
  final IconData icon;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final motion = context.tokens.motion;
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: selected ? 1.0 : 0.0),
        duration: motion.of(context, motion.medium),
        curve: motion.standard,
        builder: (context, t, _) => SizedBox.square(
          dimension: 44,
          child: CustomPaint(
            painter: _Rays(t, context.tokens.ornament),
            child: Icon(
              icon,
              size: 26,
              color: Color.lerp(scheme.onSurfaceVariant, scheme.primary, t),
            ),
          ),
        ),
      ),
    );
  }
}

class _Rays extends CustomPainter {
  const _Rays(this.t, this.color);
  final double t;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    if (t == 0) return;
    final pen = Paint()
      ..color = color.withValues(alpha: t)
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.round;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate((t - 1) * .4);
    for (var i = 0; i < 20; i++) {
      canvas.drawLine(
        const Offset(0, 17),
        Offset(0, 17 + (i.isEven ? 4 : 2) * t),
        pen,
      );
      canvas.rotate(math.pi / 10);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Rays oldDelegate) =>
      t != oldDelegate.t || color != oldDelegate.color;
}
