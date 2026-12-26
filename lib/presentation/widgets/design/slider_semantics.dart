import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:huda/core/theme/huda_format.dart';

/// Reads [child] to screen readers in place of the slider itself on iOS.
///
/// Flutter's own node for a [Slider] makes iOS lose every label in the app
/// once the slider scrolls (seen on an iPhone 11 with Flutter 3.44.2, on a
/// bare page too). This one says and adjusts the same.
class SliderSemantics extends StatelessWidget {
  const SliderSemantics({super.key, required this.child});

  final Slider child;

  @override
  Widget build(BuildContext context) {
    if (defaultTargetPlatform != TargetPlatform.iOS) return child;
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
      value: say(value),
      increasedValue: say(more),
      decreasedValue: say(less),
      onIncrease: move(more),
      onDecrease: move(less),
      excludeSemantics: true,
      child: child,
    );
  }
}
