import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/l10n/app_localizations.dart';
import '../../cards/envelope.dart';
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
                                painter: EnvelopeMark(
                                  EnvelopeInk.of(tk),
                                  open: part(t, .18, .8),
                                  press: press,
                                  tilt: -.07,
                                  rtl: rtl,
                                ),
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
