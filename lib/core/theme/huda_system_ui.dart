import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

abstract final class HudaSystemUi {
  static const base = SystemUiOverlayStyle(
    statusBarColor: Color(0x00000000),
    systemNavigationBarColor: Color(0x00000000),
    systemNavigationBarDividerColor: Color(0x00000000),
    systemNavigationBarContrastEnforced: false,
    systemStatusBarContrastEnforced: false,
  );

  static SystemUiOverlayStyle over({
    required Brightness top,
    required Brightness bottom,
  }) => base.copyWith(
    statusBarIconBrightness: _icons(top),
    statusBarBrightness: top,
    systemNavigationBarIconBrightness: _icons(bottom),
  );

  static SystemUiOverlayStyle overColors({
    required Color top,
    required Color bottom,
  }) => over(
    top: ThemeData.estimateBrightnessForColor(top),
    bottom: ThemeData.estimateBrightnessForColor(bottom),
  );

  static Brightness _icons(Brightness surface) =>
      surface == Brightness.light ? Brightness.dark : Brightness.light;

  static Future<void> enableEdgeToEdge() =>
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
}
