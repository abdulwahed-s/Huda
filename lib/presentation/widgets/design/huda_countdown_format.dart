import 'package:huda/core/theme/huda_numerals.dart';
import 'package:huda/l10n/app_localizations.dart';

class CountdownUnits {
  const CountdownUnits(this.hour, this.minute, this.second);

  CountdownUnits.of(AppLocalizations l10n)
    : hour = l10n.macPrayerMenuHourShort,
      minute = l10n.macPrayerMenuMinuteShort,
      second = l10n.countdownSecondShort;

  final String hour;
  final String minute;
  final String second;
}

enum CountdownRole {
  hours,
  hourUnit,
  minutes,
  minuteUnit,
  seconds,
  secondUnit,
  clock,
}

class CountdownPiece {
  const CountdownPiece(this.role, this.text, {this.small = false});

  final CountdownRole role;
  final String text;

  final bool small;

  bool get unit =>
      role == CountdownRole.hourUnit ||
      role == CountdownRole.minuteUnit ||
      role == CountdownRole.secondUnit;

  @override
  bool operator ==(Object other) =>
      other is CountdownPiece &&
      other.role == role &&
      other.text == text &&
      other.small == small;

  @override
  int get hashCode => Object.hash(role, text, small);

  @override
  String toString() => unit ? '[$text]' : text;
}

abstract final class CountdownFormat {
  static const finalStretch = Duration(minutes: 10);

  static bool needsSeconds(Duration left) =>
      left > Duration.zero && left <= finalStretch;

  static List<CountdownPiece> event(
    Duration left, {
    required CountdownUnits units,
    required DigitSystem digits,
  }) {
    final ms = left.inMilliseconds;
    if (ms > 0 && left <= finalStretch) {
      final s = (ms / 1000).ceil();
      return [
        if (s >= 60) ...[
          CountdownPiece(CountdownRole.minutes, digits.number(s ~/ 60)),
          CountdownPiece(CountdownRole.minuteUnit, units.minute),
        ],
        CountdownPiece(
          CountdownRole.seconds,
          digits.digits((s % 60).toString().padLeft(s >= 60 ? 2 : 1, '0')),
        ),
        CountdownPiece(CountdownRole.secondUnit, units.second, small: true),
      ];
    }
    final minutes = ms <= 0 ? 0 : (ms / 60000).ceil();
    final hours = minutes ~/ 60;
    return [
      if (hours > 0) ...[
        CountdownPiece(CountdownRole.hours, digits.number(hours)),
        CountdownPiece(CountdownRole.hourUnit, units.hour),
      ],
      CountdownPiece(CountdownRole.minutes, digits.number(minutes % 60)),
      CountdownPiece(CountdownRole.minuteUnit, units.minute),
    ];
  }

  static Duration untilNextChange(Duration left) {
    if (left <= Duration.zero) return Duration.zero;
    final step = needsSeconds(left)
        ? const Duration(seconds: 1)
        : const Duration(minutes: 1);
    final stepUs = step.inMicroseconds;
    final leftUs = left.inMicroseconds;
    final shown = (leftUs + stepUs - 1) ~/ stepUs;
    return Duration(microseconds: leftUs - (shown - 1) * stepUs);
  }

  static List<CountdownPiece> media(
    Duration at, {
    required DigitSystem digits,
  }) => [CountdownPiece(CountdownRole.clock, mediaText(at, digits: digits))];

  static String mediaText(Duration at, {DigitSystem digits = DigitSystem.western}) {
    final s = at.isNegative ? 0 : at.inSeconds;
    final mm = (s % 3600 ~/ 60).toString().padLeft(s >= 3600 ? 2 : 1, '0');
    final ss = (s % 60).toString().padLeft(2, '0');
    return digits.digits(s >= 3600 ? '${s ~/ 3600}:$mm:$ss' : '$mm:$ss');
  }

  static List<CountdownPiece> focus(
    Duration left, {
    required DigitSystem digits,
  }) {
    final ms = left.inMilliseconds;
    final s = ms <= 0 ? 0 : (ms / 1000).ceil();
    final mm = (s % 3600 ~/ 60).toString().padLeft(2, '0');
    final ss = (s % 60).toString().padLeft(2, '0');
    final text = s >= 3600 ? '${s ~/ 3600}:$mm:$ss' : '$mm:$ss';
    return [CountdownPiece(CountdownRole.clock, digits.digits(text))];
  }

  static String plain(List<CountdownPiece> pieces) {
    final out = StringBuffer();
    for (final p in pieces) {
      out.write(p.unit ? ' ${p.text} ' : p.text);
    }
    return out.toString().trimRight();
  }

  static String spoken(Duration left, AppLocalizations l10n) {
    final s = left.inMilliseconds <= 0
        ? 0
        : (left.inMilliseconds / 1000).ceil();
    if (s < 60) return l10n.countdownSpokenSeconds(s);
    final minutes = (s / 60).ceil();
    final h = minutes ~/ 60;
    final m = minutes % 60;
    return [
      if (h > 0) l10n.countdownSpokenHours(h),
      if (m > 0 || h == 0) l10n.countdownSpokenMinutes(m),
    ].join(' ');
  }
}
