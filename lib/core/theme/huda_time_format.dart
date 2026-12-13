/// The app-wide "Time format" setting (Settings › Appearance). It replaced
/// the widget-only `prayer_widget_time_format`, which still carries the
/// native widgets' and companions' value (see [legacyWidgetValue]).
enum HudaTimeFormat {
  automatic,
  twelveHour,
  twentyFourHour;

  static const storageKey = 'app_time_format';

  /// The old widget key, still read by the native widgets and companions.
  static const legacyWidgetKey = 'prayer_widget_time_format';

  static HudaTimeFormat fromStorage(String? raw, {String? legacyWidget}) {
    for (final value in values) {
      if (value.name == raw) return value;
    }
    return switch (legacyWidget) {
      '12h' => HudaTimeFormat.twelveHour,
      '24h' => HudaTimeFormat.twentyFourHour,
      _ => HudaTimeFormat.automatic,
    };
  }

  /// What the native widgets/companions understand (system, 12h, 24h).
  String get legacyWidgetValue => switch (this) {
    HudaTimeFormat.automatic => 'system',
    HudaTimeFormat.twelveHour => '12h',
    HudaTimeFormat.twentyFourHour => '24h',
  };

  /// Whether times use the 24-hour clock, given the device's own choice.
  bool use24Hour({required bool device}) => switch (this) {
    HudaTimeFormat.automatic => device,
    HudaTimeFormat.twelveHour => false,
    HudaTimeFormat.twentyFourHour => true,
  };
}
