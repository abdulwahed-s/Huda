enum HudaTimeFormat {
  automatic,
  twelveHour,
  twentyFourHour;

  static const storageKey = 'app_time_format';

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

  String get legacyWidgetValue => switch (this) {
    HudaTimeFormat.automatic => 'system',
    HudaTimeFormat.twelveHour => '12h',
    HudaTimeFormat.twentyFourHour => '24h',
  };

  bool use24Hour({required bool device}) => switch (this) {
    HudaTimeFormat.automatic => device,
    HudaTimeFormat.twelveHour => false,
    HudaTimeFormat.twentyFourHour => true,
  };
}
