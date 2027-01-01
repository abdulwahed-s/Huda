import 'package:hijri_plus/hijri_plus.dart';

/// Ordered editor choices, with the suggested card first.
List<String> occasionCards(String event, {int day = 1, bool iftar = false}) {
  switch (event) {
    case 'friday':
      return const ['01', '02', '03', '04'];
    case 'ramadan':
    case 'last_ten_ramadan':
      final first = iftar
          ? '07'
          : day >= 21 || event == 'last_ten_ramadan'
          ? '06'
          : '05';
      return [
        first,
        for (final id in ['05', '06', '07'])
          if (id != first) id,
      ];
    case 'first_ten_dhul_hijjah':
      return ['08', '09', if (day == 1) '15'];
    case 'day_of_arafah':
      return const ['10'];
    case 'eid_al_fitr':
      return const ['11'];
    case 'eid_al_adha':
      return const ['12'];
    case 'ashura':
      return const ['13'];
    case 'days_of_tashreeq':
      return const ['09'];
    case 'white_days_fasting':
      return const ['17'];
    case 'monday_thursday_fasting':
      return const ['16'];
    case 'white_days_monday_thursday_fasting':
      return const ['17', '16'];
    case 'sacred_month':
      return const ['15'];
    default:
      return const [];
  }
}

enum FridayPeriod { eve, day, afterAsr }

class CardWindow {
  const CardWindow(
    this.event,
    this.key,
    this.cards, {
    this.choose = false,
    this.month,
    this.day,
    this.fridayPeriod = FridayPeriod.day,
  });

  final int? month;

  /// The day of the Hijri month, which turns at Maghrib.
  final int? day;
  final FridayPeriod fridayPeriod;
  final bool choose;
  final String event;
  final String key;
  final List<String> cards;

  bool matches(String? banner) =>
      event == banner || event == 'last_ten_ramadan' && banner == 'ramadan';

  static CardWindow? home(List<CardWindow> active, String? banner) {
    // Advance Eid printing dates must never bring the greeting forward.
    for (final w in active) {
      if (w.matches(banner)) return w;
      if (banner == null && (w.event == 'sacred_month' || w.event == 'friday')) {
        return w;
      }
    }
    return null;
  }

  /// Local civil components come from the saved place. Compare instants for
  /// Maghrib, including an evening that runs past civil midnight.
  static List<CardWindow> at({
    required DateTime local,
    required UmmAlQuraCalendar calendar,
    required DateTime? maghrib,
    DateTime? previousMaghrib,
    DateTime? prayerDate,
    DateTime? asr,
  }) {
    if (maghrib == null) return const [];
    // Manual offsets can move a prayer by several civil days. Its label
    // still belongs to the source timetable, even across a DST change.
    final source = prayerDate ?? local;
    DateTime date(int delta) =>
        DateTime(source.year, source.month, source.day + delta);
    final beforePrevious =
        previousMaghrib != null && local.isBefore(previousMaghrib);
    final civil = date(
      beforePrevious
          ? -1
          : local.isBefore(maghrib)
          ? 0
          : 1,
    );
    HijriDate h;
    try {
      calendar.toHijriDateTime(DateTime(local.year, local.month, local.day));
      h = calendar.toHijriDateTime(civil).date;
    } on UnsupportedCalendarDateError {
      return const [];
    }
    final m = h.month, d = h.day;
    bool near(DateTime sunset) {
      final delta = local.difference(sunset);
      return delta >= const Duration(minutes: -60) &&
          delta < const Duration(minutes: 30);
    }

    // Only a fast on a Ramadan civil day can open the iftar choice.
    final iftar =
        m == 9 &&
        (near(maghrib) && (d > 1 || local.isBefore(maghrib)) ||
            previousMaghrib != null &&
                near(previousMaghrib) &&
                (d > 1 || beforePrevious));
    final result = <CardWindow>[];
    void add(
      String event, {
      String? key,
      FridayPeriod fridayPeriod = FridayPeriod.day,
    }) {
      result.add(
        CardWindow(
          event,
          key ?? '$event/${h.year}',
          occasionCards(event, day: d, iftar: iftar),
          month: m,
          day: d,
          fridayPeriod: fridayPeriod,
          choose: event == 'ramadan' && d > 3 && !iftar,
        ),
      );
    }

    if (m == 12 && d == 9) add('day_of_arafah');
    if (m == 9 && d >= 28 || m == 10 && d == 1) add('eid_al_fitr');
    if (m == 12 && d >= 8 && d <= 10) add('eid_al_adha');
    if (m == 1 && (d == 9 || d == 10)) add('ashura');
    if (m == 9 && d >= 21) add('last_ten_ramadan', key: 'ramadan/${h.year}');
    if (m == 12 && d <= 10) add('first_ten_dhul_hijjah');
    if (m == 9 && d < 21) add('ramadan');
    if (d == 1 && const {1, 7, 11, 12}.contains(m)) {
      add('sacred_month', key: 'sacred_month/${h.year}/$m');
    }
    if (civil.weekday == DateTime.friday) {
      final today = DateTime(local.year, local.month, local.day);
      add(
        'friday',
        key: 'friday/${civil.toIso8601String().split('T').first}',
        fridayPeriod: today.isBefore(civil)
            ? FridayPeriod.eve
            : asr != null && !local.isBefore(asr)
            ? FridayPeriod.afterAsr
            : FridayPeriod.day,
      );
    }
    return result;
  }
}
