import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/huda_format.dart';

class SliderSemantics extends StatefulWidget {
  const SliderSemantics({
    super.key,
    this.adaptive = false,
    required this.child,
  });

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
