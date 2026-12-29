import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/presentation/widgets/cards/cards_identity.dart';

double _part(double t, double a, double b) =>
    Curves.easeInOut.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

/// The occasion's living light, over its scene.
///
/// On arrival ([enter] 0→1) a soft band of light sweeps across once and
/// jasmine opens around the art. Then, while [loop] runs, the light
/// breathes and the blossoms drift up slowly. Without a loop (reduce
/// motion, off screen) it rests on one still frame.
class EventAmbientPainter extends CustomPainter {
  EventAmbientPainter({
    required this.enter,
    required this.loop,
    required this.gilt,
    required this.light,
    required this.art,
  }) : super(repaint: Listenable.merge([enter, ?loop]));

  final Animation<double> enter;
  final Animation<double>? loop;
  final Color gilt, light;

  /// Where the art sits, as a fraction of the box.
  final Offset art;

  static const _seeds = [
    (dx: -.30, dy: .10, r: 5.5, at: .0),
    (dx: .26, dy: -.18, r: 4.2, at: .22),
    (dx: -.12, dy: -.34, r: 3.6, at: .44),
    (dx: .34, dy: .22, r: 4.8, at: .63),
    (dx: .06, dy: .30, r: 3.2, at: .81),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final e = enter.value;
    // A paused loop keeps its frame; with no loop the scene rests.
    final p = loop?.value;
    final c = Offset(size.width * art.dx, size.height * art.dy);
    final reach = size.shortestSide * .55;
    canvas.save();
    canvas.clipRect(Offset.zero & size);

    // The sweep: crosses once on arrival.
    final sweep = _part(e, .12, .78);
    if (sweep > 0 && sweep < 1) {
      final x = -size.width * .4 + size.width * 1.8 * sweep;
      final band = Rect.fromLTWH(x - 90, 0, 180, size.height);
      canvas.drawRect(
        band,
        Paint()
          ..shader = LinearGradient(
            colors: [
              gilt.withValues(alpha: 0),
              gilt.withValues(alpha: .16 * math.sin(math.pi * sweep)),
              gilt.withValues(alpha: 0),
            ],
          ).createShader(band),
      );
    }

    // The breath: a halo behind the art.
    final breath = p == null ? .5 : (math.sin(2 * math.pi * p) + 1) / 2;
    final halo = (.10 + .10 * breath) * _part(e, .35, .9);
    if (halo > 0) {
      final r = reach * (1 + .06 * breath);
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [
              gilt.withValues(alpha: halo),
              gilt.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }

    // Blossoms open on arrival, then drift up and sway.
    for (final (i, s) in _seeds.indexed) {
      final open = Curves.easeOutBack.transform(
        _part(e, .45 + i * .07, .75 + i * .05),
      );
      if (open <= 0) continue;
      var pos = c + Offset(s.dx, s.dy) * reach * 1.4;
      var alpha = .55;
      var turn = i * .4;
      final q = ((p ?? 0) + s.at) % 1;
      pos += Offset(
        math.sin(2 * math.pi * (q * 2 + i)) * 6,
        -q * reach * .5 + reach * .12,
      );
      alpha *= math.sin(math.pi * q).clamp(0.0, 1.0) * .8 + .2;
      turn += q * math.pi * .6;
      final r = s.r * open;
      canvas.drawPath(
        jasmine(pos, r, turn),
        Paint()..color = gilt.withValues(alpha: alpha * .75),
      );
      canvas.drawCircle(
        pos,
        r * .22,
        Paint()..color = light.withValues(alpha: alpha),
      );
    }

    // Twinkles near the art, out of step with each other.
    for (var i = 0; i < 4; i++) {
      final a = i * 1.7;
      final at = c + Offset(math.cos(a), math.sin(a)) * reach * (.55 + i * .1);
      final k = p == null
          ? _part(e, .7 + i * .05, .95) * (i.isEven ? 1 : .5)
          : (math.sin(2 * math.pi * (p * 2 + i * .27)) + 1) / 2;
      final r = 3.2 * k * _part(e, .6, 1);
      if (r <= .2) continue;
      final star = Path()
        ..moveTo(at.dx, at.dy - r * 2)
        ..quadraticBezierTo(at.dx, at.dy, at.dx + r * 2, at.dy)
        ..quadraticBezierTo(at.dx, at.dy, at.dx, at.dy + r * 2)
        ..quadraticBezierTo(at.dx, at.dy, at.dx - r * 2, at.dy)
        ..quadraticBezierTo(at.dx, at.dy, at.dx, at.dy - r * 2);
      canvas.drawPath(star, Paint()..color = light.withValues(alpha: .7 * k));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(EventAmbientPainter old) =>
      old.enter != enter ||
      old.loop != loop ||
      old.gilt != gilt ||
      old.light != light ||
      old.art != art;
}

/// Runs the calm loop for an [EventAmbientPainter]: only while the scene
/// can be seen (on screen, its route on top, motion allowed). Mix into the
/// State that owns the scene and call [startAmbient] once it has arrived.
mixin EventAmbientLoop<T extends StatefulWidget>
    on TickerProviderStateMixin<T> {
  late final AnimationController ambient = AnimationController(vsync: this);
  ScrollPosition? _scroll;
  bool _wanted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final position = Scrollable.maybeOf(context)?.position;
    if (position != _scroll) {
      _scroll?.removeListener(_follow);
      _scroll = position?..addListener(_follow);
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      ambient.stop();
    } else if (_wanted) {
      _follow();
    }
  }

  @override
  void dispose() {
    _scroll?.removeListener(_follow);
    ambient.dispose();
    super.dispose();
  }

  /// Starts the loop (after the arrival); it then pauses and resumes with
  /// what can be seen.
  void startAmbient() {
    _wanted = true;
    ambient.duration = context.tokens.motion.ambient;
    _follow();
  }

  bool get _shown {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return true;
    final top = box.localToGlobal(Offset.zero).dy;
    final bottom = top + box.size.height;
    return bottom > 0 && top < MediaQuery.sizeOf(context).height;
  }

  bool _pending = false;

  void _follow() {
    // localToGlobal also needs every ancestor's layout (in particular
    // FractionalTranslation). Scroll and dependency callbacks can run
    // before that layout has finished, even when this box has a size.
    if (!mounted || !_wanted || _pending) return;
    _pending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pending = false;
      if (mounted) _updateVisibility();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _updateVisibility() {
    final run = !MediaQuery.disableAnimationsOf(context) && _shown;
    if (run && !ambient.isAnimating) {
      ambient.repeat();
    } else if (!run && ambient.isAnimating) {
      ambient.stop();
    }
  }
}
