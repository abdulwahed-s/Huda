import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/presentation/widgets/onboarding/art/illustration.dart';
import 'package:huda/presentation/widgets/design/feature_identity.dart';
import 'package:huda/presentation/widgets/share/share_image_frame.dart';
import 'package:huda/presentation/widgets/onboarding/onboarding_motion.dart';

final FeatureIdentity onboardingIdentity = FeatureIdentity(
  id: 'onboarding',
  motif: 'Painted flowers and miniature scenes picked out in gold',
  count: 8,
  rhythm: IdentityRhythm.sequence,
  material: IdentityMaterial.brass,
  headerArt: (style) => OnboardingFlower(style.color),
);

class OnboardingLogo extends StatelessWidget {
  const OnboardingLogo({super.key, required this.color});

  final Color color;

  static const _glyphWidth = 830 / 1024;
  static const _glyphHeight = 448 / 1024;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final height = math.min(
        constraints.maxHeight,
        constraints.maxWidth * _glyphHeight / _glyphWidth,
      );
      final side = height / _glyphHeight;
      return Center(
        child: SizedBox(
          width: side * _glyphWidth,
          height: height,
          child: OverflowBox(
            maxWidth: side,
            maxHeight: side,
            child: Image.asset(
              BrandedShareFrame.logoAsset,
              width: side,
              height: side,
              color: color,
              colorBlendMode: BlendMode.srcIn,
              filterQuality: FilterQuality.medium,
            ),
          ),
        ),
      );
    },
  );
}

class OnboardingProgress extends StatefulWidget {
  const OnboardingProgress({
    super.key,
    required this.count,
    required this.lit,
    this.semanticLabel,
  });

  final int count;
  final int lit;
  final String? semanticLabel;

  @override
  State<OnboardingProgress> createState() => _OnboardingProgressState();
}

class _OnboardingProgressState extends State<OnboardingProgress>
    with TickerProviderStateMixin {
  late final _count = AnimationController.unbounded(
    vsync: this,
    value: widget.count.toDouble(),
  );
  late final _lit = AnimationController.unbounded(
    vsync: this,
    value: widget.lit.toDouble(),
  );
  bool _still = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    if (_still) {
      _count.value = widget.count.toDouble();
      _lit.value = widget.lit.toDouble();
    }
  }

  @override
  void didUpdateWidget(OnboardingProgress oldWidget) {
    super.didUpdateWidget(oldWidget);
    void move(AnimationController controller, int value) {
      if (_still) {
        controller.value = value.toDouble();
      } else {
        settleOnboardingValue(controller, value.toDouble());
      }
    }

    if (widget.count != oldWidget.count) move(_count, widget.count);
    if (widget.lit != oldWidget.lit) move(_lit, widget.lit);
  }

  @override
  void dispose() {
    _count.dispose();
    _lit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Semantics(
      label: widget.semanticLabel,
      excludeSemantics: true,
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size(widget.count * 17.0, 18),
          painter: OnboardingProgressPainter(
            count: _count,
            lit: _lit,
            gilt: tokens.gilt,
            quiet: tokens.onChromeMuted.withValues(alpha: .55),
            rtl: Directionality.of(context) == TextDirection.rtl,
          ),
        ),
      ),
    );
  }
}

class OnboardingProgressPainter extends CustomPainter {
  OnboardingProgressPainter({
    required this.count,
    required this.lit,
    required this.gilt,
    required this.quiet,
    required this.rtl,
  }) : super(repaint: Listenable.merge([count, lit]));

  final Animation<double> count, lit;
  final Color gilt, quiet;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    final total = count.value;
    if (total <= 0 || size.isEmpty) return;
    final advance = math.min(17.0, size.width / total);
    final first = -advance * (total - 1) / 2;
    final position = lit.value.clamp(0.0, total);
    final step = math.max(0.0, position - 1);
    final flowerX = first + advance * step;
    final scale = math.min(advance / 16, 1.0) * math.min(position, 1.0);
    final thread = Paint()..strokeWidth = .9;
    final fill = Paint();
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    if (rtl) canvas.scale(-1, 1);
    // Optional steps can join while this row is on screen. Grow the
    // last dot and its thread as the existing dots make room for it.
    for (var i = 0; i < total; i++) {
      final x = first + advance * math.min(i.toDouble(), total - 1);
      final visible = (total - i).clamp(0.0, 1.0);
      final warmth = (position - i).clamp(0.0, 1.0);
      if (i > 0 && advance > 10) {
        thread.color = Color.lerp(quiet, gilt, warmth)!;
        final start = first + advance * (i - 1) + 5;
        final end = x - 5;
        if (end > start) {
          final gap = 8.8 * scale;
          if (start < flowerX - gap) {
            canvas.drawLine(
              Offset(start, 0),
              Offset(math.min(end, flowerX - gap), 0),
              thread,
            );
          }
          if (end > flowerX + gap) {
            canvas.drawLine(
              Offset(math.max(start, flowerX + gap), 0),
              Offset(end, 0),
              thread,
            );
          }
        }
      }
      fill.color = Color.lerp(quiet, gilt, warmth)!;
      final room = ((x - flowerX).abs() / advance * 2.1 - .64).clamp(0.0, 1.0);
      final radius = (2.4 + .5 * warmth) * visible;
      canvas.drawCircle(
        Offset(x, 0),
        radius * (1 - (1 - room) * math.min(position, 1.0)),
        fill,
      );
    }

    // A single blossom rolls along the thread. One sixth of a turn
    // brings the petals back to the same resting orientation at each dot.
    if (position > 0) {
      canvas.translate(flowerX, 0);
      canvas.scale(scale);
      canvas.rotate(step * math.pi / 3);
      fill.color = gilt;
      canvas.drawCircle(Offset.zero, 2.9, fill);
      for (var j = 0; j < 6; j++) {
        canvas.drawOval(const Rect.fromLTWH(-1.45, -7.6, 2.9, 4.2), fill);
        canvas.rotate(math.pi / 3);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(OnboardingProgressPainter old) =>
      old.count != count ||
      old.lit != lit ||
      old.gilt != gilt ||
      old.quiet != quiet ||
      old.rtl != rtl;
}
