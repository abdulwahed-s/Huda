import 'package:flutter/foundation.dart';

const prayerAlertPrayers = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'];

enum PrayerAlertStyle {
  off,

  silent,

  short,

  full,

  alarm,

  focus,
}

@immutable
class PrayerAlertPrayer {
  const PrayerAlertPrayer({
    required this.style,
    required this.reciterId,
    this.beforeMinutes = 0,
    this.ownStyle = false,
    this.ownReciter = false,
    this.ownBefore = false,
    this.ownTuning = false,
    this.tuning = const {},
    this.openingOnly = false,
  });

  final PrayerAlertStyle style;
  final String reciterId;
  final int beforeMinutes;
  final bool ownStyle, ownReciter, ownBefore;

  final bool ownTuning;

  final Map<String, Object?> tuning;

  final bool openingOnly;

  bool get custom => ownStyle || ownReciter || ownBefore || ownTuning;
}

@immutable
class PrayerAlertSettings {
  const PrayerAlertSettings({
    required this.enabled,
    required this.style,
    required this.reciterId,
    required this.audioVersion,
    required this.prayers,
    this.volume = 1,
    this.stopAfterSeconds,
    this.fadeInSeconds = 0,
    this.beforeMinutes = 0,
    this.beforeStyle = PrayerAlertStyle.silent,
    this.fallbackStyle = PrayerAlertStyle.short,
    this.focusDurationSeconds = 600,
    this.focusAudio = false,
    this.focusCommitment = false,
    this.focusImmersive = false,
    this.toggles = const {},
    this.openingOnly = false,
  });

  final bool enabled;

  final bool openingOnly;
  final PrayerAlertStyle style;
  final String reciterId, audioVersion;
  final Map<String, PrayerAlertPrayer> prayers;
  final double volume;

  final int? stopAfterSeconds;
  final int fadeInSeconds;
  final int beforeMinutes;

  final PrayerAlertStyle beforeStyle;

  final PrayerAlertStyle fallbackStyle;
  final int focusDurationSeconds;
  final bool focusAudio, focusCommitment, focusImmersive;

  final Map<String, bool> toggles;

  bool get usesAudio =>
      const {
        PrayerAlertStyle.short,
        PrayerAlertStyle.full,
        PrayerAlertStyle.alarm,
      }.contains(style) ||
      style == PrayerAlertStyle.focus && focusAudio;

  Set<String> get reciters => {
    for (final prayer in prayers.values)
      if (prayer.style != PrayerAlertStyle.off &&
          prayer.style != PrayerAlertStyle.silent)
        prayer.reciterId,
  };
}

sealed class PrayerAlertChange {
  const PrayerAlertChange({this.prayer});

  final String? prayer;
}

class SetPrayerAlertsEnabled extends PrayerAlertChange {
  const SetPrayerAlertsEnabled(this.enabled);
  final bool enabled;
}

class SetPrayerAlertStyle extends PrayerAlertChange {
  const SetPrayerAlertStyle(this.style, {super.prayer});
  final PrayerAlertStyle? style;
}

class SetPrayerAlertReciter extends PrayerAlertChange {
  const SetPrayerAlertReciter(
    this.reciterId,
    this.audioVersion, {
    super.prayer,
  });
  final String? reciterId;
  final String audioVersion;
}

class SetPrayerAlertVolume extends PrayerAlertChange {
  const SetPrayerAlertVolume(this.volume, {super.prayer});
  final double? volume;
}

class SetPrayerAlertLength extends PrayerAlertChange {
  const SetPrayerAlertLength(
    this.seconds, {
    super.prayer,
    this.inherit = false,
    this.opening = false,
  });
  final int? seconds;

  final bool opening;

  final bool inherit;
}

class SetPrayerAlertFadeIn extends PrayerAlertChange {
  const SetPrayerAlertFadeIn(this.seconds, {super.prayer});
  final int? seconds;
}

class SetPrayerAlertBefore extends PrayerAlertChange {
  const SetPrayerAlertBefore(this.minutes, {super.prayer});
  final int? minutes;
}

class SetPrayerAlertBeforeStyle extends PrayerAlertChange {
  const SetPrayerAlertBeforeStyle(this.style);
  final PrayerAlertStyle style;
}

class SetPrayerAlertFallback extends PrayerAlertChange {
  const SetPrayerAlertFallback(this.style);
  final PrayerAlertStyle style;
}

class SetPrayerAlertToggle extends PrayerAlertChange {
  const SetPrayerAlertToggle(this.key, this.value, {super.prayer});
  final String key;
  final bool? value;
}

class SetPrayerAlertFocus extends PrayerAlertChange {
  const SetPrayerAlertFocus({
    this.durationSeconds,
    this.audio,
    this.commitment,
    this.immersive,
  });
  final int? durationSeconds;
  final bool? audio, commitment, immersive;
}

class ResetPrayerAlert extends PrayerAlertChange {
  const ResetPrayerAlert(String prayer) : super(prayer: prayer);
}

@immutable
class PrayerAlertToggle {
  const PrayerAlertToggle(this.key, {this.perPrayer = false});

  final String key;

  final bool perPrayer;
}

@immutable
class PrayerAlertCapabilities {
  const PrayerAlertCapabilities({
    required this.styles,
    this.unavailable = const {},
    this.perPrayer = false,
    this.perPrayerReciter = false,
    this.perPrayerTuning = false,
    this.volume = false,
    this.length = false,
    this.fadeIn = false,
    this.beforeMinutes = const [],
    this.beforeStyle = false,
    this.fallback = false,
    this.focusStyle = false,
    this.toggles = const [],
    this.needsCompanion = false,
    this.lengthOpening = false,
    this.lengths = const [null, 30, 60, 120, 180, 300],
    bool? perPrayerLength,
    this.styleNames = const {},
    this.styleHints = const {},
    this.fullVolumeKey,
    this.phoneVolume,
  }) : perPrayerLength = perPrayerLength ?? perPrayerTuning;

  final String? fullVolumeKey;

  final double? phoneVolume;

  final bool lengthOpening;

  final List<int?> lengths;

  final bool perPrayerLength;

  static bool playsForLength(
    PrayerAlertStyle style, {
    bool focusAudio = false,
  }) =>
      style == PrayerAlertStyle.full ||
      style == PrayerAlertStyle.alarm ||
      style == PrayerAlertStyle.focus && focusAudio;

  final Map<PrayerAlertStyle, String> styleNames, styleHints;

  final List<PrayerAlertStyle> styles;

  final Map<PrayerAlertStyle, String> unavailable;
  final bool perPrayer, perPrayerReciter, perPrayerTuning;
  final bool volume, length, fadeIn;

  final List<int> beforeMinutes;
  final bool beforeStyle, fallback;

  final bool focusStyle;
  final List<PrayerAlertToggle> toggles;

  final bool needsCompanion;

  bool get beforePrayer => beforeMinutes.isNotEmpty;
}

enum PrayerTestOutcome {
  scheduled,
  notificationsOff,
  exactAlarmsOff,
  prayerOff,
  alarmPermission,
  serviceNotRunning,
  audioMissing,
  failed,
}

enum PrayerAlertSaveFailure {
  companionUnavailable,
  serviceUnavailable,
  scheduleFailed,
  unknown,
}

class PrayerAlertApplyException implements Exception {
  const PrayerAlertApplyException(this.failure, [this.cause]);
  final PrayerAlertSaveFailure failure;
  final Object? cause;

  @override
  String toString() => 'PrayerAlertApplyException($failure, $cause)';
}
