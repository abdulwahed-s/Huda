import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/huda_format.dart';

/// Reads [child] to screen readers in place of the slider itself on iOS and
/// Windows.
///
/// Flutter's own node for a [Slider] makes iOS lose every label in the app
/// once the slider scrolls (seen on an iPhone 11 with Flutter 3.44.2, on a
/// bare page too). On Windows its value bubble sends a node that no parent
/// lists, and Narrator then hears nothing of the whole page ("Failed to update
/// ui::AXTree"). This one says and adjusts the same.
class SliderSemantics extends StatefulWidget {
  const SliderSemantics({
    super.key,
    this.adaptive = false,
    required this.child,
  });

  /// [child] is a [Slider.adaptive]: iOS draws its own, whose node is fine.
  final bool adaptive;
  final Slider child;

  @override
  State<SliderSemantics> createState() => _SliderSemanticsState();
}

class _SliderSemanticsState extends State<SliderSemantics> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final child = widget.child;
    final windows = defaultTargetPlatform == TargetPlatform.windows;
    final iOS = !widget.adaptive && defaultTargetPlatform == TargetPlatform.iOS;
    if (!windows && !iOS) return child;
    final Slider(:value, :min, :max, :divisions, :onChanged) = child;
    final step = divisions == null ? (max - min) / 10 : (max - min) / divisions;
    final more = (value + step).clamp(min, max);
    final less = (value - step).clamp(min, max);
    String say(double v) =>
        child.semanticFormatterCallback?.call(v) ??
        context.hudaFormat.percent(max > min ? (v - min) / (max - min) : 0);
    VoidCallback? move(double to) => onChanged == null
        ? null
        : () {
            child.onChangeStart?.call(value);
            onChanged(to);
            child.onChangeEnd?.call(to);
          };
    return Semantics(
      slider: true,
      enabled: onChanged != null,
      // Narrator follows the keyboard: tell it when Tab reaches the slider.
      focusable: windows && onChanged != null ? true : null,
      focused: windows && onChanged != null ? _focused : null,
      value: say(value),
      increasedValue: say(more),
      decreasedValue: say(less),
      onIncrease: move(more),
      onDecrease: move(less),
      excludeSemantics: true,
      child: windows
          ? Focus(
              canRequestFocus: false,
              skipTraversal: true,
              includeSemantics: false,
              onFocusChange: (focused) => setState(() => _focused = focused),
              // Keeps the bubble's node in here, where it is left out too.
              child: Overlay.wrap(
                clipBehavior: Clip.none,
                alwaysSizeToContent: true,
                child: child,
              ),
            )
          : child,
    );
  }
}
