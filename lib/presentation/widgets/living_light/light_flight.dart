import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'garden_mesh.dart';
import 'light_item.dart';

/// Something the reader leaves going drops into the flowers: a video as its
/// own small picture, a sound or a download as a coin. It falls once, light
/// spreads over the ground where it lands, and its flower grows there. So
/// it is seen where it went.
class LightFlight extends StatefulWidget {
  const LightFlight({
    super.key,
    required this.kind,
    required this.from,
    required this.to,
    required this.width,
    required this.gold,
    required this.tone,
    required this.ink,
    this.picture,
    required this.onLand,
    required this.onDone,
  });

  final LightKind kind;

  /// The middle of where it starts.
  final Offset from;

  /// Where on the ground it lands; asked every frame, as flowers make room.
  final Offset Function() to;
  final double width;
  final Color gold, tone, ink;

  /// Disposed of here.
  final ui.Image? picture;
  final VoidCallback onLand, onDone;

  /// How far along it lands; the rest is the light spreading.
  static const landing = .62;

  @override
  State<LightFlight> createState() => _LightFlightState();
}

class _LightFlightState extends State<LightFlight>
    with SingleTickerProviderStateMixin {
  late final _run = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1900),
  );
  bool _landed = false;

  @override
  void initState() {
    super.initState();
    _run
      ..addListener(() {
        if (!_landed && _run.value >= LightFlight.landing) _land();
      })
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) widget.onDone();
      })
      ..forward();
  }

  void _land() {
    _landed = true;
    widget.onLand();
  }

  @override
  void dispose() {
    _run.dispose();
    widget.picture?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _FlightPainter(widget, _run),
        ),
      ),
    ),
  );
}

class _FlightPainter extends CustomPainter {
  _FlightPainter(this.f, this.run) : super(repaint: run);
  final LightFlight f;
  final Animation<double> run;

  bool get _card => f.kind == LightKind.video;

  @override
  void paint(Canvas canvas, Size size) {
    final to = f.to(), t = run.value / LightFlight.landing;
    if (t < 1) {
      _fall(canvas, to, t);
    } else {
      final u = (run.value - LightFlight.landing) / (1 - LightFlight.landing);
      _spread(canvas, to, u, size);
    }
  }

  void _fall(Canvas canvas, Offset to, double t) {
    // A small breath upwards, then it falls faster and faster.
    final lift =
        (_card ? 22.0 : 46.0) * math.sin(math.min(1, t / .55) * math.pi);
    final x = mix(f.from.dx, to.dx, smooth(.10, 1, t));
    final y = mix(f.from.dy, to.dy, math.pow(t, 2.6).toDouble()) - lift;
    final small = _card ? .10 : .42;
    final scale = mix(1, small, smooth(.12, 1, t));
    final alpha = smooth(0, .10, t) * (1 - smooth(.95, 1, t));
    final way = (to.dx - f.from.dx).sign;
    final turn = .16 * way * math.sin(smooth(.1, 1, t) * math.pi);
    final warm = smooth(.25, .9, t);
    final r = f.width * (_card ? .5 : .5);

    // The light it turns into on the way.
    final glow = (_card ? mix(90, 46, t) : 40.0);
    canvas.drawCircle(
      Offset(x, y),
      glow,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(x, y),
          glow,
          [
            f.gold.withValues(alpha: .55 * warm * alpha),
            f.tone.withValues(alpha: .22 * warm * alpha),
            f.tone.withValues(alpha: 0),
          ],
          const [0, .45, 1],
        ),
    );
    canvas
      ..save()
      ..translate(x, y)
      ..rotate(turn)
      ..scale(scale);
    if (_card) {
      _paintCard(canvas, alpha, warm);
    } else {
      _paintCoin(canvas, r, alpha);
    }
    canvas.restore();
  }

  void _paintCard(Canvas canvas, double alpha, double warm) {
    final w = f.width, h = w * 16 / 9;
    final box = Rect.fromCenter(center: Offset.zero, width: w, height: h);
    final shape = RRect.fromRectAndRadius(box, Radius.circular(w * .07));
    final p = f.picture;
    if (p != null) {
      // Cut to the shape by its own shader: no layer.
      final k = math.max(w / p.width, h / p.height);
      final m = Matrix4.diagonal3Values(k, k, 1)
        ..setTranslationRaw(-p.width * k / 2, -p.height * k / 2, 0);
      canvas.drawRRect(
        shape,
        Paint()
          ..color = Color.fromRGBO(0, 0, 0, alpha)
          ..shader = ui.ImageShader(
            p,
            TileMode.clamp,
            TileMode.clamp,
            m.storage,
            filterQuality: FilterQuality.medium,
          ),
      );
    } else {
      canvas.drawRRect(
        shape,
        Paint()
          ..shader = ui.Gradient.linear(box.topCenter, box.bottomCenter, [
            f.tone.withValues(alpha: alpha),
            Color.lerp(f.tone, f.ink, .55)!.withValues(alpha: alpha),
          ]),
      );
      _play(canvas, w * .16, f.gold.withValues(alpha: alpha));
    }
    // It turns to gold light as it goes.
    canvas
      ..drawRRect(
        shape,
        Paint()..color = f.gold.withValues(alpha: .55 * warm * alpha),
      )
      ..drawRRect(
        shape,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = f.gold.withValues(alpha: alpha),
      );
  }

  void _paintCoin(Canvas canvas, double r, double alpha) {
    canvas
      ..drawCircle(
        Offset.zero,
        r,
        Paint()
          ..shader = ui.Gradient.radial(Offset(-r * .3, -r * .4), r * 1.7, [
            Color.lerp(f.gold, Colors.white, .35)!.withValues(alpha: alpha),
            f.gold.withValues(alpha: alpha),
          ]),
      )
      ..drawCircle(
        Offset.zero,
        r - 3.5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = f.ink.withValues(alpha: .35 * alpha),
      );
    final ink = f.ink.withValues(alpha: alpha);
    if (f.kind == LightKind.recitation) return _play(canvas, r * .42, ink);
    final line = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * .13
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
      Path()
        ..moveTo(0, -r * .42)
        ..lineTo(0, r * .22)
        ..moveTo(-r * .28, -r * .04)
        ..lineTo(0, r * .24)
        ..lineTo(r * .28, -r * .04)
        ..moveTo(-r * .32, r * .46)
        ..lineTo(r * .32, r * .46),
      line,
    );
  }

  void _play(Canvas canvas, double r, Color color) => canvas.drawPath(
    Path()
      ..moveTo(-r * .62, -r)
      ..lineTo(r, 0)
      ..lineTo(-r * .62, r)
      ..close(),
    Paint()
      ..color = color
      ..strokeJoin = StrokeJoin.round,
  );

  /// Light runs out over the ground to both sides.
  void _spread(Canvas canvas, Offset to, double u, Size size) {
    final a = math.pow(1 - u, 1.6).toDouble() * smooth(0, .10, u);
    final w = mix(
      60,
      math.min(size.width * .75, 420),
      1 - math.pow(1 - u, 3).toDouble(),
    );
    canvas
      ..save()
      ..translate(to.dx, to.dy)
      ..scale(w, mix(76, 130, u))
      ..drawCircle(
        Offset.zero,
        1,
        Paint()
          ..shader = ui.Gradient.radial(
            Offset.zero,
            1,
            [
              Color.lerp(f.gold, Colors.white, .35)!.withValues(alpha: .90 * a),
              f.gold.withValues(alpha: .46 * a),
              f.gold.withValues(alpha: 0),
            ],
            const [0, .42, 1],
          ),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_FlightPainter old) => true;
}
