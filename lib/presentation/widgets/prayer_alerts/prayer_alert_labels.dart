import 'package:flutter/material.dart';
import 'package:huda/core/services/prayer_alerts/prayer_alerts.dart';
import 'package:huda/core/services/prayer_audio_library.dart';
import 'package:huda/core/services/prayer_display_name.dart';
import 'package:huda/l10n/app_localizations.dart';

extension PrayerAlertLabels on AppLocalizations {
  /// The catalog only names reciters in English and Arabic; the bundled
  /// adhan has a generic name, so it is translated for every locale.
  String? reciterName(PrayerAudioReciter? reciter, String locale) =>
      reciter == null
      ? null
      : reciter.isBundled
      ? prayerAlertDefaultAdhan
      : reciter.name(locale);

  /// The prayer slot's name for settings (Dhuhr stays Dhuhr). Pass [date]
  /// when the text is about that day's prayer, so Friday reads Jumu'ah.
  String prayerName(String prayer, [DateTime? date]) =>
      prayerDisplayNameForKey(this, prayer == 'fajr' || prayer == 'dhuhr' ||
              prayer == 'asr' || prayer == 'maghrib' ? prayer : 'isha', date);

  String alertStyle(PrayerAlertStyle style) => switch (style) {
    PrayerAlertStyle.off => prayerAlertStyleOff,
    PrayerAlertStyle.silent => prayerAlertStyleSilent,
    PrayerAlertStyle.short => prayerAlertStyleShort,
    PrayerAlertStyle.full => prayerAlertStyleFull,
    PrayerAlertStyle.alarm => prayerAlertStyleAlarm,
    PrayerAlertStyle.focus => prayerAlertStyleFocus,
  };

  String alertStyleOn(PrayerAlertStyle style, PrayerAlertCapabilities? on) =>
      _named(on?.styleNames[style]) ?? alertStyle(style);

  String alertStyleHintOn(
    PrayerAlertStyle style,
    PrayerAlertCapabilities? on,
  ) => _named(on?.styleHints[style]) ?? alertStyleHint(style);

  String? _named(String? key) => switch (key) {
    'prayerAlertStyleAdhan' => prayerAlertStyleAdhan,
    'prayerAlertStyleAdhanHint' => prayerAlertStyleAdhanHint,
    'prayerAlertStyleNotificationAdhan' => prayerAlertStyleNotificationAdhan,
    'prayerAlertStyleNotificationAdhanHint' =>
      prayerAlertStyleNotificationAdhanHint,
    'prayerAlertStyleMacFullHint' => prayerAlertStyleMacFullHint,
    'prayerAlertStyleMacFocusHint' => prayerAlertStyleMacFocusHint,
    _ => null,
  };

  String alertStyleSummary(
    PrayerAlertStyle style,
    PrayerAlertCapabilities? on, {
    bool opening = false,
  }) => [
    alertStyleOn(style, on),
    if (opening &&
        (style == PrayerAlertStyle.full || style == PrayerAlertStyle.alarm))
      prayerAlertLengthOpening,
  ].join(' · ');

  String alertStyleHint(PrayerAlertStyle style) => switch (style) {
    PrayerAlertStyle.off => prayerAlertStyleOffHint,
    PrayerAlertStyle.silent => prayerAlertStyleSilentHint,
    PrayerAlertStyle.short => prayerAlertStyleShortHint,
    PrayerAlertStyle.full => prayerAlertStyleFullHint,
    PrayerAlertStyle.alarm => prayerAlertStyleAlarmHint,
    PrayerAlertStyle.focus => prayerAlertStyleFocusHint,
  };

  (String, String?) alertToggle(String key) => switch (key) {
    'alarmScreenEnabled' => (
      prayerAlertToggleAlarmScreen,
      prayerAlertToggleAlarmScreenHint,
    ),
    'flipToStopEnabled' => (prayerAlertToggleFlip, prayerAlertToggleFlipHint),
    'vibrate' => (prayerAlertToggleVibrate, null),
    'respectRingerMode' => (
      prayerAlertToggleRinger,
      prayerAlertToggleRingerHint,
    ),
    'stopOnHeadsetDisconnect' => (prayerAlertToggleHeadset, null),
    'showMissedSummary' => (prayerAlertToggleMissed, null),
    'timeSensitive' => (
      prayerAlertToggleTimeSensitive,
      prayerAlertToggleTimeSensitiveHint,
    ),
    'allowLockedAudio' => (prayerAlertToggleLockedAudio, null),
    'quiet' => (prayerAlertToggleQuiet, prayerAlertToggleQuietHint),
    'backgroundEnabled' => (
      prayerAlertToggleBackground,
      prayerAlertToggleBackgroundHint,
    ),
    'startAtLogin' => (prayerAlertToggleStartAtLogin, null),
    _ => (key, null),
  };

  String alertSaveFailure(PrayerAlertSaveFailure? failure) => switch (failure) {
    PrayerAlertSaveFailure.companionUnavailable => prayerAlertFailureCompanion,
    PrayerAlertSaveFailure.serviceUnavailable => prayerAlertFailureService,
    PrayerAlertSaveFailure.scheduleFailed => prayerAlertFailureSchedule,
    _ => prayerAlertFailureUnknown,
  };

  String downloadFailure(PrayerAudioDownloadFailure? failure) =>
      switch (failure) {
        PrayerAudioDownloadFailure.server => prayerAlertDownloadServer,
        PrayerAudioDownloadFailure.integrity => prayerAlertDownloadIntegrity,
        PrayerAudioDownloadFailure.storage => prayerAlertDownloadStorage,
        PrayerAudioDownloadFailure.setup => prayerAlertDownloadSetup,
        _ => prayerAlertDownloadNetwork,
      };

  String testOutcome(PrayerTestOutcome outcome, {required bool delayed}) =>
      switch (outcome) {
        PrayerTestOutcome.scheduled =>
          delayed ? prayerAlertTestShown : prayerAlertTestScheduled,
        PrayerTestOutcome.notificationsOff => prayerAlertTestNotificationsOff,
        PrayerTestOutcome.exactAlarmsOff => prayerAlertTestExactOff,
        PrayerTestOutcome.prayerOff => prayerAlertTestPrayerOff,
        PrayerTestOutcome.alarmPermission => prayerAlertTestAlarmPermission,
        PrayerTestOutcome.serviceNotRunning => prayerAlertTestServiceOff,
        PrayerTestOutcome.audioMissing => prayerAlertTestAudioMissing,
        PrayerTestOutcome.failed => prayerAlertTestFailed,
      };

  String alertLength(int? seconds, String Function(int) number) {
    if (seconds == null || seconds >= 3600) return prayerAlertLengthWhole;
    if (seconds % 60 == 0) {
      return prayerAlertLengthMinutes(number(seconds ~/ 60));
    }
    return prayerAlertLengthSeconds(number(seconds));
  }

  String alertWarning(String key) => switch (key) {
    'prayerAlertStartupWarning' => prayerAlertStartupWarning,
    _ => key,
  };
}

IconData prayerAlertStyleIcon(PrayerAlertStyle style) => switch (style) {
  PrayerAlertStyle.off => Icons.notifications_off_outlined,
  PrayerAlertStyle.silent => Icons.notifications_none_rounded,
  PrayerAlertStyle.short => Icons.music_note_rounded,
  PrayerAlertStyle.full => Icons.volume_up_rounded,
  PrayerAlertStyle.alarm => Icons.alarm_rounded,
  PrayerAlertStyle.focus => Icons.center_focus_strong_rounded,
};

String prayerAlertNumber(BuildContext context, int value) {
  final language = Localizations.localeOf(context).languageCode;
  final digits = switch (language) {
    'ar' => '٠١٢٣٤٥٦٧٨٩',
    'ur' => '۰۱۲۳۴۵۶۷۸۹',
    'bn' => '০১২৩৪৫৬৭৮৯',
    _ => null,
  };
  final text = '$value';
  if (digits == null) return text;
  return String.fromCharCodes(
    text.codeUnits.map((unit) => digits.codeUnitAt(unit - 0x30)),
  );
}

String prayerAlertSize(BuildContext context, int bytes) {
  final megabytes = bytes / (1024 * 1024);
  final text = megabytes < 10
      ? megabytes.toStringAsFixed(1)
      : megabytes.round().toString();
  final language = Localizations.localeOf(context).languageCode;
  final digits = switch (language) {
    'ar' => '٠١٢٣٤٥٦٧٨٩',
    'ur' => '۰۱۲۳۴۵۶۷۸۹',
    'bn' => '০১২৩৪৫৬৭৮৯',
    _ => null,
  };
  final localized = digits == null
      ? text
      : text.replaceAllMapped(
          RegExp(r'[0-9]'),
          (match) => digits[int.parse(match[0]!)],
        );
  return '$localized MB';
}
