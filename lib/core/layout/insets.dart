import 'package:flutter/widgets.dart';

extension HudaInsetsContext on BuildContext {
  EdgeInsets scrollPadding(EdgeInsets base, {bool includeTop = false}) {
    final insets = MediaQuery.paddingOf(this);
    return base +
        EdgeInsets.only(
          left: insets.left,
          right: insets.right,
          bottom: insets.bottom,
          top: includeTop ? insets.top : 0,
        );
  }

  double get bottomInset => MediaQuery.paddingOf(this).bottom;
}
