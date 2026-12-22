import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/l10n/app_localizations.dart';
import '../home_event_scene.dart';

// The height and the hit area stay constant while the paper unfolds.
class OccasionCardButton extends StatefulWidget {
  const OccasionCardButton({super.key, required this.t, required this.onTap});
  final double t;
  final VoidCallback onTap;
  @override
  State<OccasionCardButton> createState() => _OccasionCardButtonState();
}

class _OccasionCardButtonState extends State<OccasionCardButton> {
  bool down = false;
  final node = FocusNode(debugLabel: 'Make a card');
  @override
  void dispose() {
    node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final tk = c.tokens, theme = Theme.of(c);
    final text = AppLocalizations.of(c)!.cardsMake;
    final dark = theme.brightness == Brightness.dark;
    final rtl = Directionality.of(c) == TextDirection.rtl;
    final large = MediaQuery.textScalerOf(c).scale(1) > 1.32;
    final reduce = MediaQuery.disableAnimationsOf(c);
    final cream = mix(tk.gilt, Colors.white, dark ? .65 : .88);
    final ink = mix(tk.chrome, Colors.black, .28);
    final shape = BorderRadius.circular(15);
    return Semantics(
      container: true,
      button: true,
      label: text,
      excludeSemantics: true,
      onTap: widget.onTap,
      sortKey: const OrdinalSortKey(1),
      child: TweenAnimationBuilder<double>(
        duration: tk.motion.of(c, tk.motion.short * .9),
        tween: Tween(begin: 0.0, end: down && !reduce ? 1.0 : 0.0),
        curve: Curves.easeOutCubic,
        builder: (context, press, _) {
          final t = widget.t;
          final lift = part(t, .23, .65);
          final shine = math
              .pow(math.sin(math.pi * part(t, .48, .99)), 2)
              .toDouble();
          final paper = mix(cream, tk.gilt, .15 * press);
          return Transform.translate(
            offset: Offset(0, 1.5 * press - 4 * (1 - lift)),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: shape,
                boxShadow: [
                  BoxShadow(
                    color: dim(ink, .15),
                    blurRadius: 8,
                    offset: Offset(0, 3 - press),
                  ),
                ],
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    mix(tk.gilt, Colors.white, .36),
                    tk.gilt,
                    mix(tk.gilt, tk.ornament, .28),
                    tk.gilt,
                  ],
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(1.15),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        mix(paper, Colors.white, .46 + .38 * shine),
                        paper,
                        mix(paper, tk.gilt, .12),
                      ],
                    ),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      key: const ValueKey('cards-make'),
                      focusNode: node,
                      onHighlightChanged: (v) {
                        if (mounted) setState(() => down = v);
                      },
                      onTap: widget.onTap,
                      borderRadius: shape,
                      focusColor: dim(tk.ornament, .33),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Padding(
                          padding: EdgeInsetsDirectional.fromSTEB(
                            large ? 10 : 12,
                            3,
                            large ? 10 : 15,
                            3,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CustomPaint(
                                size: const Size(37, 40),
                                painter: _FoldedNote(tk, t, press, rtl),
                              ),
                              const SizedBox(width: 9),
                              Flexible(
                                child: Text(
                                  text,
                                  style: theme.textTheme.titleMedium!.copyWith(
                                    fontSize: 16.5,
                                    height: 1.25,
                                    fontWeight: FontWeight.bold,
                                    color: ink,
                                  ),
                                ),
                              ),
                              if (!large) ...[
                                const SizedBox(width: 10),
                                Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 18,
                                  color: ink,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// The back flap hinges first. A little rosette on the insert becomes
// visible as it rises out of the pocket. All coordinates are local dp.
class _FoldedNote extends CustomPainter {
  const _FoldedNote(this.tk, this.t, this.press, this.rtl);
  final HudaTokens tk;
  final bool rtl;
  final double t, press;
  @override
  void paint(Canvas c, Size size) {
    final pine = tk.chrome, teal = tk.chromeEnd, gold = tk.gilt;
    final ink = mix(pine, Colors.black, .52),
        ivory = mix(gold, Colors.white, .85);
    final opening = part(t, .22, .56);
    final rise = part(t, .38, .88);
    final top = 18.0 - 12 * rise - 3.4 * press;
    final tip = 17 + math.cos(math.pi * opening) * 11;
    c.save();
    c.translate(size.width / 2, size.height / 2);
    if (rtl) c.scale(-1, 1);
    c.rotate(-.105 + .08 * press);
    c.translate(-18.5, -20);
    void solid(Path p, Color color) {
      c.drawPath(p, Paint()..color = color);
    }

    void line(Path p, Color col, [double stroke = .84]) {
      c.drawPath(
        p,
        Paint()
          ..color = col
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round,
      );
    }

    void wash(Path path, List<Color> stops) {
      if (path.getBounds().height < .01) return;
      c.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: stops,
          ).createShader(path.getBounds()),
      );
    }

    final back = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(1.5, 16, 34, 21),
          const Radius.circular(2.6),
        ),
      );
    solid(back, ink);
    final flap = Path()
      ..moveTo(1.5, 17)
      ..lineTo(16.4, tip)
      ..quadraticBezierTo(18.5, tip + (opening > .5 ? -2 : 2), 20.6, tip)
      ..lineTo(35.5, 17)
      ..close();
    if (opening > .5) {
      wash(flap, [teal, ink]);
      line(flap, gold);
    }
    c.save();
    c.clipRect(const Rect.fromLTWH(-3, -6, 45, 40));
    c.translate(18.5, top + 10);
    c.rotate(.19 * rise - .08 * press);
    final insert = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-12, -10, 24, 22),
          const Radius.circular(2),
        ),
      );
    solid(insert, ivory);
    line(insert, tk.ornament, .78);
    final symbol = Path();
    for (int i = 0; i < 5; i++) {
      c.save();
      c.rotate(i * 2 * math.pi / 5);
      final petal = Path()
        ..moveTo(0, 0)
        ..cubicTo(-5, -7, 5, -7, 0, 0)
        ..close();
      solid(petal, teal);
      c.restore();
    }
    symbol.addOval(const Rect.fromLTWH(-1.3, -1.3, 2.6, 2.6));
    solid(symbol, tk.gilt);
    c.restore();
    final pocket = Path()
      ..moveTo(1.5, 17)
      ..lineTo(18.5, 28)
      ..lineTo(35.5, 17)
      ..lineTo(35.5, 34)
      ..quadraticBezierTo(35.5, 37, 32, 37)
      ..lineTo(4, 37)
      ..quadraticBezierTo(1.5, 37, 1.5, 34)
      ..close();
    wash(pocket, [mix(teal, Colors.white, .27), pine, ink]);
    line(pocket, gold);
    final lower = Path()
      ..moveTo(2.4, 35.7)
      ..lineTo(16, 25.5)
      ..quadraticBezierTo(18.5, 23.6, 21, 25.5)
      ..lineTo(34.5, 35.7);
    wash(lower, [teal, pine]);
    line(lower, gold, .78);
    if (opening <= .5) {
      wash(flap, [teal, pine]);
      line(flap, gold);
    }
    c.drawCircle(const Offset(18.5, 27.5), 2.65, Paint()..color = gold);
    c.drawCircle(const Offset(18.5, 27.5), 1.6, Paint()..color = tk.ornament);
    c.drawCircle(const Offset(18, 27), .7, Paint()..color = ivory);
    c.restore();
  }

  @override
  bool shouldRepaint(_FoldedNote old) =>
      old.t != t || old.tk != tk || old.rtl != rtl || old.press != press;
}
