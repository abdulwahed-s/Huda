import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/presentation/widgets/design/huda_app_bars.dart';

import 'day_band.dart';
import 'day_metrics.dart';
import 'day_moment.dart';
import 'day_scene.dart';
import 'day_stage.dart';

/// Classic: the landing band opens onto the day.
class HomeDayLanding implements HudaLandingScene {
  const HomeDayLanding(this.stage);
  final HomeDayController stage;

  @override
  Listenable get changes => stage;

  @override
  HudaLandingView? view(
    BuildContext context, {
    required double width,
    required double band,
    required double inset,
  }) {
    final moment = stage.value;
    if (moment == null) return null;
    return _LandingDay(
      stage,
      moment,
      DayMetrics.of(
        context,
        moment.day,
        DayPlace.band,
        width: width,
        band: band,
        inset: inset,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is HomeDayLanding && other.stage == stage;
  @override
  int get hashCode => stage.hashCode;
}

class _LandingDay implements HudaLandingView {
  const _LandingDay(this.stage, this.moment, this.metrics);
  final HomeDayController stage;
  final DayMoment moment;
  final DayMetrics metrics;

  @override
  double get extent => (metrics.extra + DayMetrics.curve) * moment.foot;

  @override
  Widget build(
    BuildContext context, {
    required double height,
    required double floor,
    required double scrolled,
  }) => Positioned(
    top: 0,
    left: 0,
    right: 0,
    height: metrics.height,
    child: HomeDayBand(
      key: ValueKey('home-event-${moment.day.window.event}'),
      stage: stage,
      moment: moment,
      metrics: metrics,
      clock: stage.clock,
      gradient: context.tokens.bandGradient,
      textTop: metrics.band,
      shown: height,
      floor: floor,
      scrolled: scrolled,
    ),
  );

  @override
  bool operator ==(Object other) =>
      other is _LandingDay &&
      other.stage == stage &&
      other.moment == moment &&
      other.metrics == metrics;
  @override
  int get hashCode => Object.hash(stage, moment, metrics);
}

/// A themed Home: the day opens between the hero and the page.
class HomeDayStrip extends StatelessWidget {
  const HomeDayStrip({
    super.key,
    required this.opening,
    this.pane = false,
    this.beside = false,
    this.closed = const SizedBox.shrink(),
  });
  final DayOpening opening;

  /// The page scrolls apart from the hero, so nothing is above the strip.
  final bool pane;

  /// The hero stands beside the page.
  final bool beside;

  /// Shown on a day without an occasion.
  final Widget closed;

  @override
  Widget build(BuildContext context) {
    final stage = HomeDayStage.of(context);
    if (stage == null) return closed;
    return ValueListenableBuilder(
      valueListenable: stage,
      builder: (context, moment, _) {
        if (moment == null) return closed;
        final tokens = context.tokens;
        return LayoutBuilder(
          builder: (context, box) {
            final width = box.maxWidth;
            final gutter = tokens.space.gutter(MediaQuery.sizeOf(context).width);
            final m = DayMetrics.of(
              context,
              moment.day,
              DayPlace.strip,
              width: width,
              band: 0,
              // On the page's own line.
              inset: math.max(gutter, (width - (pane ? 620 : 680)) / 2),
            );
            final under = pane
                ? tokens.chrome
                : tokens.bandGradient.colors.last;
            return SizedBox(
              height: pane
                  ? (m.extra + DayMetrics.curve) * moment.foot
                  : m.extra * moment.foot + DayMetrics.curve,
              width: double.infinity,
              child: ClipRect(
                // A turning leaf lifts past its own top edge, over the hero.
                // Otherwise the strip laps two pixels under the hero, so no
                // seam shows between them.
                clipper: _Lap(
                  opening == DayOpening.leaf && moment.turn > 0 && moment.turn < 1
                      ? 900
                      : pane
                      ? 0
                      : 2,
                ),
                child: OverflowBox(
                  alignment: Alignment.topCenter,
                  minHeight: m.height,
                  maxHeight: m.height,
                  child: HomeDayBand(
                    key: ValueKey('home-event-${moment.day.window.event}'),
                    stage: stage,
                    moment: moment,
                    metrics: m,
                    clock: stage.clock,
                    opening: opening,
                    beside: beside,
                    flat: pane,
                    textTop: m.low ? 14 : 26,
                    gradient: LinearGradient(colors: [under, under]),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _Lap extends CustomClipper<Rect> {
  const _Lap(this.over);
  final double over;
  @override
  Rect getClip(Size size) => Rect.fromLTRB(0, -over, size.width, size.height);
  @override
  bool shouldReclip(_Lap old) => old.over != over;
}

/// The page beside Quran journey's hero. While the day's leaf turns it may
/// pass over the hero, so the page does not clip it.
class HomeLeafRoom extends StatelessWidget {
  const HomeLeafRoom({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    Widget page(DayMoment? day, Widget? child) => SingleChildScrollView(
      clipBehavior: day != null && day.turn > 0 && day.turn < 1
          ? Clip.none
          : Clip.hardEdge,
      child: child,
    );
    final stage = HomeDayStage.of(context);
    if (stage == null) return page(null, child);
    return ValueListenableBuilder(
      valueListenable: stage,
      child: child,
      builder: (context, day, child) => page(day, child),
    );
  }
}

/// The day's light on the page, under the foot. [up] is how far the page's
/// first block stands below the band.
class HomeDayPool extends StatelessWidget {
  const HomeDayPool({super.key, required this.up, required this.child});
  final double up;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final stage = HomeDayStage.of(context);
    if (stage == null) return child;
    final win = MediaQuery.sizeOf(context).width;
    return LayoutBuilder(
      builder: (context, box) {
        final out = math.max(0.0, (win - box.maxWidth) / 2);
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              top: -up - DayMetrics.curve,
              left: -out,
              right: -out,
              height: 260,
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _PoolPainter(
                    stage,
                    dark: Theme.of(context).brightness == Brightness.dark,
                    rtl: Directionality.of(context) == TextDirection.rtl,
                  ),
                ),
              ),
            ),
            child,
          ],
        );
      },
    );
  }
}

/// An ellipse of light that has faded out well inside its box.
class _PoolPainter extends CustomPainter {
  _PoolPainter(this.stage, {required this.dark, required this.rtl})
    : super(repaint: stage);
  final HomeDayController stage;
  final bool dark, rtl;

  @override
  void paint(Canvas canvas, Size size) {
    final moment = stage.value;
    if (moment == null) return;
    final a = (dark ? .15 : .24) * moment.light;
    if (a <= 0) return;
    final color = Color(switch (moment.day.view) {
      DayKind.ramadan => 0xFFE58A78,
      DayKind.lastTen ||
      DayKind.fridayEve ||
      DayKind.whiteDays ||
      DayKind.fast ||
      DayKind.tashreeq => 0xFF7FA6C8,
      _ => 0xFFF2B866,
    });
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(size.width * (rtl ? .3 : .7), 0);
    canvas.scale(math.min(size.width * .62, 620) / size.height, 1);
    canvas.drawCircle(
      Offset.zero,
      size.height,
      Paint()
        ..shader = RadialGradient(
          colors: [
            for (final k in const [1.0, .45, .1, .0])
              color.withValues(alpha: a * k),
          ],
          stops: const [0, .42, .76, 1],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: size.height)),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PoolPainter old) =>
      old.stage != stage || old.dark != dark || old.rtl != rtl;
}

/// The status bar's strip over a page beside its hero. It settles into the
/// day's sky, which starts right under it.
class HomeDayStatus extends StatelessWidget {
  const HomeDayStatus({super.key, required this.height});
  final double height;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    Widget strip(double down) => Container(
      height: height,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            tokens.chrome,
            Color.lerp(tokens.chromeEnd, tokens.chrome, down)!,
          ],
        ),
      ),
    );
    final stage = HomeDayStage.of(context);
    if (stage == null) return strip(0);
    return ValueListenableBuilder(
      valueListenable: stage,
      builder: (context, moment, _) => strip(moment?.foot ?? 0),
    );
  }
}
