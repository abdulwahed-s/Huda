import 'package:huda/core/theme/huda_numerals.dart';
import 'package:huda/l10n/app_localizations.dart';

/// Short unit labels for countdowns (h / m / s and their translations).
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

/// One number or unit of a countdown. Roles stay stable so the rolling text
/// keeps unchanged digits still and eases a piece's width when it comes or
/// goes (the hours in `1h 0m` → `59m`).
class CountdownPiece {
  const CountdownPiece(this.role, this.text, {this.small = false});

  final CountdownRole role;
  final String text;

  /// The seconds unit is a step smaller.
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
  /// At or below this a countdown shows (and ticks) seconds.
  static const finalStretch = Duration(minutes: 10);

  static bool needsSeconds(Duration left) =>
      left > Duration.zero && left <= finalStretch;

  /// Event countdown: `2h 14m`, `59m`; in the last ten minutes `9m 05s`,
  /// then `42s` in the final minute. Minutes round up, so `1m` never shows
  /// while less than a minute is left.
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

  /// When the text of [event] next changes, measured from now. Used to tick
  /// once a minute normally and once a second in the final stretch.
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

  /// Media clock, counting up or down: `0:58`, `12:04`, `1:02:09`.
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

  /// Focus timer (Miqaat lock), like the macOS Focus panel: `08:24`, always
  /// with seconds; hours only past an hour (`1:05:00`).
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

  /// The text as one plain string (for places that don't animate).
  static String plain(List<CountdownPiece> pieces) {
    final out = StringBuffer();
    for (final p in pieces) {
      out.write(p.unit ? ' ${p.text} ' : p.text);
    }
    return out.toString().trimRight();
  }

  /// Screen-reader phrase at minute precision ("2 hours 14 minutes"); only
  /// the final minute speaks seconds. Never announced as a live region.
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
