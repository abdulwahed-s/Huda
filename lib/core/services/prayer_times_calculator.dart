import 'package:prayer_time_plus/prayer_time_plus.dart';
import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/core/services/prayer_time_zone_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hijri_plus/hijri_plus.dart';

class CustomPrayerAngles {
  const CustomPrayerAngles({
    required this.fajr,
    required this.maghrib,
    required this.isha,
  });

  static const double defaultFajr = 18;
  static const double defaultMaghrib = 0;
  static const double defaultIsha = 17;
  static const double maximum = 30;

  static const CustomPrayerAngles defaults = CustomPrayerAngles(
    fajr: defaultFajr,
    maghrib: defaultMaghrib,
    isha: defaultIsha,
  );

  final double fajr;
  final double maghrib;
  final double isha;

  bool get isValid =>
      isValidTwilightAngle(fajr) &&
      isValidMaghribAngle(maghrib) &&
      isValidTwilightAngle(isha);

  static bool isValidTwilightAngle(double? value) =>
      value != null && value.isFinite && value > 0 && value <= maximum;

  static bool isValidMaghribAngle(double? value) =>
      value != null && value.isFinite && value >= 0 && value <= maximum;

  static double? tryParseLocalized(Object? raw) {
    if (raw is num) {
      final value = raw.toDouble();
      return value.isFinite ? value : null;
    }
    if (raw is! String) return null;

    const arabicIndic = '٠١٢٣٤٥٦٧٨٩';
    const easternArabic = '۰۱۲۳۴۵۶۷۸۹';
    var normalized = raw.trim();
    for (var index = 0; index < 10; index++) {
      normalized = normalized
          .replaceAll(arabicIndic[index], '$index')
          .replaceAll(easternArabic[index], '$index');
    }
    normalized = normalized.replaceAll('٫', '.').replaceAll(',', '.');
    final value = double.tryParse(normalized);
    return value != null && value.isFinite ? value : null;
  }

  static String canonical(double value) {
    final fixed = value.toStringAsFixed(1);
    return fixed.endsWith('.0') ? fixed.substring(0, fixed.length - 2) : fixed;
  }

  static double _toTenths(double value) => (value * 10).round() / 10;

  factory CustomPrayerAngles.fromStoredValues({
    Object? fajr,
    Object? maghrib,
    Object? isha,
  }) {
    final parsedFajr = tryParseLocalized(fajr);
    final parsedMaghrib = tryParseLocalized(maghrib);
    final parsedIsha = tryParseLocalized(isha);
    return CustomPrayerAngles(
      fajr: isValidTwilightAngle(parsedFajr)
          ? _toTenths(parsedFajr!)
          : defaultFajr,
      maghrib: isValidMaghribAngle(parsedMaghrib)
          ? _toTenths(parsedMaghrib!)
          : defaultMaghrib,
      isha: isValidTwilightAngle(parsedIsha)
          ? _toTenths(parsedIsha!)
          : defaultIsha,
    );
  }

  CustomPrayerAngles copyWith({double? fajr, double? maghrib, double? isha}) {
    return CustomPrayerAngles(
      fajr: fajr ?? this.fajr,
      maghrib: maghrib ?? this.maghrib,
      isha: isha ?? this.isha,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CustomPrayerAngles &&
      other.fajr == fajr &&
      other.maghrib == maghrib &&
      other.isha == isha;

  @override
  int get hashCode => Object.hash(fajr, maghrib, isha);
}

typedef _CivilPrayerDay = ({List<DateTime?> times, bool estimated});

class DailyPrayerTimes {
  const DailyPrayerTimes({
    this.fajr,
    this.sunrise,
    this.dhuhr,
    this.asr,
    this.maghrib,
    this.isha,
    this.fajrInstantUtc,
    this.sunriseInstantUtc,
    this.dhuhrInstantUtc,
    this.asrInstantUtc,
    this.maghribInstantUtc,
    this.ishaInstantUtc,
  });

  final DateTime? fajr;
  final DateTime? sunrise;
  final DateTime? dhuhr;
  final DateTime? asr;
  final DateTime? maghrib;
  final DateTime? isha;
  final DateTime? fajrInstantUtc;
  final DateTime? sunriseInstantUtc;
  final DateTime? dhuhrInstantUtc;
  final DateTime? asrInstantUtc;
  final DateTime? maghribInstantUtc;
  final DateTime? ishaInstantUtc;

  DateTime? timeForPrayer(Prayer prayer) {
    switch (prayer) {
      case Prayer.fajr:
        return fajr;
      case Prayer.sunrise:
        return sunrise;
      case Prayer.dhuhr:
        return dhuhr;
      case Prayer.asr:
        return asr;
      case Prayer.maghrib:
        return maghrib;
      case Prayer.isha:
        return isha;
      case Prayer.none:
        return null;
    }
  }

  DateTime? instantForPrayer(Prayer prayer) {
    switch (prayer) {
      case Prayer.fajr:
        return fajrInstantUtc;
      case Prayer.sunrise:
        return sunriseInstantUtc;
      case Prayer.dhuhr:
        return dhuhrInstantUtc;
      case Prayer.asr:
        return asrInstantUtc;
      case Prayer.maghrib:
        return maghribInstantUtc;
      case Prayer.isha:
        return ishaInstantUtc;
      case Prayer.none:
        return null;
    }
  }
}

class PrayerTimesCalculator {
  PrayerTimesCalculator._();

  static const String latKey = 'latitude';
  static const String lonKey = 'longitude';
  static const String countryCodeKey = 'country_code';
  static const String timeZoneIdKey = 'prayer_time_zone_id';
  static const String locationModeKey = 'prayer_location_mode';

  static const String methodKey = 'calculation_method';
  static const String madhabKey = 'madhab';
  static const String highLatitudeRuleKey = 'high_latitude_rule';
  static const String customFajrAngleKey = 'custom_fajr_angle';
  static const String customMaghribAngleKey = 'custom_maghrib_angle';
  static const String customIshaAngleKey = 'custom_isha_angle';

  static const String autoMethodToken = 'auto';
  static const String defaultMethodToken = autoMethodToken;
  static const String defaultMadhabToken = 'shafi';
  static const String defaultHighLatitudeToken = 'automatic';

  static const Map<String, String> _countryTimeZoneIds = {
    'AE': 'Asia/Dubai',
    'BH': 'Asia/Bahrain',
    'DE': 'Europe/Berlin',
    'EG': 'Africa/Cairo',
    'ES': 'Europe/Madrid',
    'FR': 'Europe/Paris',
    'GB': 'Europe/London',
    'ID': 'Asia/Jakarta',
    'IN': 'Asia/Kolkata',
    'JP': 'Asia/Tokyo',
    'KW': 'Asia/Kuwait',
    'MY': 'Asia/Kuala_Lumpur',
    'NP': 'Asia/Kathmandu',
    'OM': 'Asia/Muscat',
    'PK': 'Asia/Karachi',
    'QA': 'Asia/Qatar',
    'SA': 'Asia/Riyadh',
    'TR': 'Europe/Istanbul',
    'UK': 'Europe/London',
  };

  static final List<String> pickerMethodTokens = [
    autoMethodToken,
    for (final method in CalculationMethod.values) method.name,
  ];

  static const String fajrOffsetKey = 'prayer_offset_fajr';
  static const String sunriseOffsetKey = 'prayer_offset_sunrise';
  static const String dhuhrOffsetKey = 'prayer_offset_dhuhr';
  static const String asrOffsetKey = 'prayer_offset_asr';
  static const String maghribOffsetKey = 'prayer_offset_maghrib';
  static const String ishaOffsetKey = 'prayer_offset_isha';

  static const List<String> offsetPrayerKeys = [
    'fajr',
    'sunrise',
    'dhuhr',
    'asr',
    'maghrib',
    'isha',
  ];

  static const int maxManualOffsetMinutes = 7 * 24 * 60;

  static String offsetKeyFor(String prayerKey) => 'prayer_offset_$prayerKey';

  static Madhab madhabFromToken(String? token) {
    return token == 'hanafi' ? Madhab.hanafi : Madhab.shafi;
  }

  static HighLatitudeRule highLatitudeRuleFromToken(String? token) {
    switch (token) {
      case 'middleOfTheNight':
        return HighLatitudeRule.middleOfTheNight;
      case 'seventhOfTheNight':
        return HighLatitudeRule.seventhOfTheNight;
      case 'twilightAngle':
        return HighLatitudeRule.twilightAngle;
      case 'none':
        return HighLatitudeRule.none;
      default:
        return HighLatitudeRule.twilightAngle;
    }
  }

  static CalculationMethod _methodFromToken(String token) {
    for (final method in CalculationMethod.values) {
      if (method.name == token) return method;
    }
    return CalculationMethod.ummAlQura;
  }

  static bool requiresCountry(String methodToken) =>
      methodToken == autoMethodToken ||
      resolveMethod(methodToken, '') == CalculationMethod.ummAlQura;

  static CalculationMethod resolveMethod(
    String methodToken,
    String countryCode,
  ) {
    if (methodToken == autoMethodToken) {
      if (countryCode.trim().isEmpty) return CalculationMethod.ummAlQura;
      return AutoMethod.forCountry(countryCode.trim());
    }
    return _methodFromToken(methodToken);
  }

  static CalculationParameters buildParameters({
    String methodToken = defaultMethodToken,
    String countryCode = '',
    Madhab madhab = Madhab.shafi,
    HighLatitudeRule highLatitudeRule = HighLatitudeRule.automatic,
    CustomPrayerAngles customAngles = CustomPrayerAngles.defaults,
    bool isRamadan = false,
  }) {
    final method = resolveMethod(methodToken, countryCode);
    final effectiveCustomAngles = CustomPrayerAngles.fromStoredValues(
      fajr: customAngles.fajr,
      maghrib: customAngles.maghrib,
      isha: customAngles.isha,
    );
    final params = method.getParameters()
      ..madhab = madhab
      ..highLatitudeRule = highLatitudeRule == HighLatitudeRule.automatic
          ? HighLatitudeRule.twilightAngle
          : highLatitudeRule
      ..isRamadan = isRamadan;
    if (method == CalculationMethod.ummAlQura &&
        isRamadan &&
        countryCode.trim().toUpperCase() != 'SA') {
      params.ishaValue = 120;
    }
    if (method == CalculationMethod.other) {
      params
        ..fajrAngle = effectiveCustomAngles.fajr
        ..maghribIsInterval = false
        ..maghribValue = effectiveCustomAngles.maghrib
        ..ishaIsInterval = false
        ..ishaValue = effectiveCustomAngles.isha;
    }
    return params;
  }

  static DateTime? _localWallClock(DateTime? t) {
    if (t == null) return null;
    return DateTime(t.year, t.month, t.day, t.hour, t.minute, t.second);
  }

  static DateTime? _instantUtc(DateTime? wallClock, Duration offset) {
    return wallClock?.subtract(offset).toUtc();
  }

  static DateTime? _wallClockAtInstant(
    DateTime? instantUtc,
    String? timeZoneName,
    DateTime? fixedOffsetWallClock,
  ) {
    if (instantUtc == null) return null;
    if (timeZoneName == null) return _localWallClock(fixedOffsetWallClock);
    return PrayerTimeZoneService.wallClockAtInstant(instantUtc, timeZoneName);
  }

  static String? timeZoneNameForCountry(String countryCode) =>
      _countryTimeZoneIds[countryCode.trim().toUpperCase()];

  static String resolveTimeZoneName({
    required String countryCode,
    required String fallbackTimeZoneName,
  }) {
    return timeZoneNameForCountry(countryCode) ?? fallbackTimeZoneName;
  }

  static Duration offsetForTimeZone(String timeZoneName, DateTime date) {
    final midday = DateTime(date.year, date.month, date.day, 12);
    return PrayerTimeZoneService.fromWallClock(
      midday,
      timeZoneName,
    ).timeZoneOffset;
  }

  static Duration _calculationOffset({
    required String countryCode,
    required DateTime date,
    String? timeZoneName,
  }) {
    final zoneId = timeZoneName ?? timeZoneNameForCountry(countryCode);
    if (zoneId == null) return date.timeZoneOffset;
    try {
      return offsetForTimeZone(zoneId, date);
    } catch (_) {
      if (timeZoneName != null) rethrow;
      return date.timeZoneOffset;
    }
  }

  static DailyPrayerTimes compute(
    Coordinates coordinates,
    DateTime date, {
    String methodToken = defaultMethodToken,
    String countryCode = '',
    String? timeZoneName,
    Madhab madhab = Madhab.shafi,
    HighLatitudeRule highLatitudeRule = HighLatitudeRule.automatic,
    CustomPrayerAngles customAngles = CustomPrayerAngles.defaults,
  }) {
    final params = buildParameters(
      methodToken: methodToken,
      countryCode: countryCode,
      madhab: madhab,
      highLatitudeRule: highLatitudeRule,
      customAngles: customAngles,
      isRamadan:
          UmmAlQuraCalendar()
              .toHijriDateTime(DateTime(date.year, date.month, date.day, 12))
              .date
              .month ==
          9,
    );
    final calculationOffset = _calculationOffset(
      countryCode: countryCode,
      date: date,
      timeZoneName: timeZoneName,
    );
    final allowMissingTwilight =
        params.highLatitudeRule == HighLatitudeRule.none;
    final civilDay = DateTime.utc(date.year, date.month, date.day);
    _CivilPrayerDay solve(DateTime day) {
      final components = DateComponents(day.year, day.month, day.day);
      PrayerTimes solarTimes(double latitude) => PrayerTimes(
        Coordinates(
          latitude,
          coordinates.longitude,
          altitude: coordinates.altitude,
        ),
        components,
        params,
        utcOffset: calculationOffset,
        countryCode: countryCode.trim(),
      );

      final raw = solarTimes(coordinates.latitude);
      final times = _civilTimes(raw);
      final rawDhuhr = raw.dhuhr;
      final polarTwilightTie =
          coordinates.latitude.abs() >= 60 &&
          ((times[0] != null && times[0] == times[1]) ||
              (times[5] != null && times[5] == times[4]));
      if (raw.sunrise != null &&
          raw.sunset != null &&
          rawDhuhr != null &&
          raw.asr?.isAfter(rawDhuhr) == true &&
          !polarTwilightTie) {
        return (times: times, estimated: false);
      }

      // An entire solar day from one latitude preserves the order of the
      // prayers and their relation to sunrise and sunset.
      final direction = coordinates.latitude.sign;
      var latitude = coordinates.latitude.abs();
      while (latitude.isFinite && latitude > 0) {
        latitude = latitude > 0.5 ? latitude - 0.5 : 0;
        final candidate = solarTimes(latitude * direction);
        final candidateTimes = _civilTimes(candidate);
        if (candidate.sunset != null &&
            _orderedTimes(candidateTimes, allowMissingTwilight)) {
          return (times: candidateTimes, estimated: true);
        }
      }
      return (times: times, estimated: false);
    }

    final center = solve(civilDay);
    final civil = center.estimated || coordinates.latitude.abs() >= 60
        ? _blendPolarDays(civilDay, center, solve)
        : center.times;
    final calculationTimeZoneName =
        timeZoneName ?? timeZoneNameForCountry(countryCode);
    DateTime? instant(DateTime? wallClock) {
      if (wallClock == null) return null;
      if (calculationTimeZoneName != null) {
        return PrayerTimeZoneService.fromWallClock(
          wallClock,
          calculationTimeZoneName,
        ).toUtc();
      }
      return _instantUtc(wallClock, calculationOffset);
    }

    final [fajr, sunrise, dhuhr, asrTime, maghrib, isha] = civil;
    final fajrInstant = instant(fajr);
    final sunriseInstant = instant(sunrise);
    final dhuhrInstant = instant(dhuhr);
    final asrInstant = instant(asrTime);
    final maghribInstant = instant(maghrib);
    final ishaInstant = instant(isha);
    return DailyPrayerTimes(
      fajr: _wallClockAtInstant(fajrInstant, calculationTimeZoneName, fajr),
      sunrise: _wallClockAtInstant(
        sunriseInstant,
        calculationTimeZoneName,
        sunrise,
      ),
      dhuhr: _wallClockAtInstant(dhuhrInstant, calculationTimeZoneName, dhuhr),
      asr: _wallClockAtInstant(asrInstant, calculationTimeZoneName, asrTime),
      maghrib: _wallClockAtInstant(
        maghribInstant,
        calculationTimeZoneName,
        maghrib,
      ),
      isha: _wallClockAtInstant(ishaInstant, calculationTimeZoneName, isha),
      fajrInstantUtc: fajrInstant,
      sunriseInstantUtc: sunriseInstant,
      dhuhrInstantUtc: dhuhrInstant,
      asrInstantUtc: asrInstant,
      maghribInstantUtc: maghribInstant,
      ishaInstantUtc: ishaInstant,
    );
  }

  static List<DateTime?> _blendPolarDays(
    DateTime day,
    _CivilPrayerDay center,
    _CivilPrayerDay Function(DateTime) solve,
  ) {
    // Blend 3 days either side where an estimate contributes. The center
    // keeps the greatest weight. Every sample uses today's offset and
    // method parameters so the blend never averages a DST or Ramadan change.
    const radius = 3;
    final samples = [
      for (var delta = -radius; delta <= radius; delta++)
        (delta, delta == 0 ? center : solve(day.add(Duration(days: delta)))),
    ];
    if (!samples.any((sample) => sample.$2.estimated)) return center.times;
    final blended = <DateTime?>[];
    for (var index = 0; index < center.times.length; index++) {
      if (center.times[index] == null) {
        blended.add(null);
        continue;
      }
      var minutes = 0;
      var weights = 0;
      for (final (delta, sample) in samples) {
        final time = sample.times[index];
        if (time == null) continue;
        final weight = radius + 1 - delta.abs();
        minutes += (time.difference(day).inMinutes - 1440 * delta) * weight;
        weights += weight;
      }
      blended.add(
        day.add(Duration(minutes: (minutes / weights + 0.5).floor())),
      );
    }
    return blended;
  }

  static bool _orderedTimes(List<DateTime?> times, bool allowMissingTwilight) {
    DateTime? previous;
    for (var index = 0; index < times.length; index++) {
      final time = times[index];
      if (time == null) {
        if (allowMissingTwilight && (index == 0 || index == times.length - 1)) {
          continue;
        }
        return false;
      }
      if (previous != null && !time.isAfter(previous)) return false;
      previous = time;
    }
    return true;
  }

  static List<DateTime?> _civilTimes(PrayerTimes times) {
    // The engine returns minutes modulo 24 hours on the requested date.
    // Restore the civil day before translating the wall clock into an instant.
    const halfDay = Duration(hours: 12);
    const oneDay = Duration(days: 1);
    final rawFajr = times.fajr;
    final sunrise = times.sunrise;
    final fajr =
        rawFajr != null &&
            sunrise != null &&
            rawFajr.difference(sunrise) > halfDay
        ? rawFajr.subtract(oneDay)
        : rawFajr;
    final rawIsha = times.isha;
    final rawMaghrib = times.maghrib ?? times.sunset;
    final afternoon = times.asr ?? times.dhuhr;
    // At the edge of polar day, sunset can be after civil midnight.
    final eveningShift =
        afternoon != null &&
            rawMaghrib != null &&
            afternoon.difference(rawMaghrib) > const Duration(hours: 6)
        ? oneDay
        : Duration.zero;
    final isha =
        rawIsha != null &&
            rawMaghrib != null &&
            rawMaghrib.difference(rawIsha) > halfDay
        ? rawIsha.add(oneDay)
        : rawIsha;
    return [
      fajr,
      sunrise,
      times.dhuhr,
      times.asr,
      times.maghrib?.add(eveningShift),
      isha?.add(eveningShift),
    ];
  }

  static DailyPrayerTimes computeFromCache(
    CacheHelper cache,
    Coordinates coordinates,
    DateTime date, {
    String? timeZoneName,
  }) {
    return compute(
      coordinates,
      date,
      methodToken: methodTokenFromCache(cache),
      countryCode: countryCodeFromCache(cache),
      timeZoneName: timeZoneName,
      madhab: madhabFromToken(cache.getDataString(key: madhabKey)),
      highLatitudeRule: highLatitudeRuleFromToken(
        cache.getDataString(key: highLatitudeRuleKey),
      ),
      customAngles: customAnglesFromCache(cache),
    );
  }

  static DailyPrayerTimes computeFromPrefs(
    SharedPreferences prefs,
    Coordinates coordinates,
    DateTime date, {
    String? timeZoneName,
  }) {
    return compute(
      coordinates,
      date,
      methodToken: methodTokenFromPrefs(prefs),
      countryCode: countryCodeFromPrefs(prefs),
      timeZoneName: timeZoneName,
      madhab: madhabFromToken(prefs.getString(madhabKey)),
      highLatitudeRule: highLatitudeRuleFromToken(
        prefs.getString(highLatitudeRuleKey),
      ),
      customAngles: customAnglesFromPrefs(prefs),
    );
  }

  static Coordinates? coordinatesFromStrings(String? latStr, String? lonStr) {
    if (latStr == null || lonStr == null) return null;
    final lat = double.tryParse(latStr);
    final lon = double.tryParse(lonStr);
    if (lat == null || lon == null) return null;
    if (!lat.isFinite || !lon.isFinite) return null;
    if (lat < -90 || lat > 90 || lon < -180 || lon > 180) return null;
    return Coordinates(lat, lon);
  }

  static Coordinates? coordinatesFromCache(CacheHelper cache) {
    return _storedCoordinates(
      cache.getData(key: latKey),
      cache.getData(key: lonKey),
    );
  }

  static Coordinates? coordinatesFromPrefs(SharedPreferences prefs) {
    return _storedCoordinates(prefs.get(latKey), prefs.get(lonKey));
  }

  static Coordinates? _storedCoordinates(Object? lat, Object? lon) =>
      lat is String && lon is String ? coordinatesFromStrings(lat, lon) : null;

  static String countryCodeFromCache(CacheHelper cache) =>
      cache.getDataString(key: countryCodeKey) ?? '';

  static String countryCodeFromPrefs(SharedPreferences prefs) =>
      prefs.getString(countryCodeKey) ?? '';

  static String? timeZoneNameFromCache(CacheHelper cache) {
    final value = cache.getDataString(key: timeZoneIdKey)?.trim();
    return value == null || value.isEmpty ? null : value;
  }

  static String? timeZoneNameFromPrefs(SharedPreferences prefs) {
    final value = prefs.getString(timeZoneIdKey)?.trim();
    return value == null || value.isEmpty ? null : value;
  }

  static String methodTokenFromCache(CacheHelper cache) =>
      cache.getDataString(key: methodKey) ?? defaultMethodToken;

  static String methodTokenFromPrefs(SharedPreferences prefs) =>
      prefs.getString(methodKey) ?? defaultMethodToken;

  static CustomPrayerAngles customAnglesFromCache(CacheHelper cache) {
    return CustomPrayerAngles.fromStoredValues(
      fajr: cache.getData(key: customFajrAngleKey),
      maghrib: cache.getData(key: customMaghribAngleKey),
      isha: cache.getData(key: customIshaAngleKey),
    );
  }

  static CustomPrayerAngles customAnglesFromPrefs(SharedPreferences prefs) {
    return CustomPrayerAngles.fromStoredValues(
      fajr: prefs.get(customFajrAngleKey),
      maghrib: prefs.get(customMaghribAngleKey),
      isha: prefs.get(customIshaAngleKey),
    );
  }

  static Map<String, int> zeroOffsets() => {
    for (final k in offsetPrayerKeys) k: 0,
  };

  static int sanitizeOffset(int value) =>
      value.clamp(-maxManualOffsetMinutes, maxManualOffsetMinutes).toInt();

  static Map<String, int> sanitizeOffsets(Map<String, int> offsets) => {
    for (final k in offsetPrayerKeys) k: sanitizeOffset(offsets[k] ?? 0),
  };

  static Map<String, int> offsetsFromCache(CacheHelper cache) {
    return {
      for (final k in offsetPrayerKeys)
        k: sanitizeOffset((cache.getData(key: offsetKeyFor(k)) as int?) ?? 0),
    };
  }

  static Map<String, int> offsetsFromPrefs(SharedPreferences prefs) {
    return {
      for (final k in offsetPrayerKeys)
        k: sanitizeOffset(prefs.getInt(offsetKeyFor(k)) ?? 0),
    };
  }

  static String keyOf(Prayer prayer) {
    switch (prayer) {
      case Prayer.fajr:
        return 'fajr';
      case Prayer.sunrise:
        return 'sunrise';
      case Prayer.dhuhr:
        return 'dhuhr';
      case Prayer.asr:
        return 'asr';
      case Prayer.maghrib:
        return 'maghrib';
      case Prayer.isha:
        return 'isha';
      case Prayer.none:
        return 'none';
    }
  }

  static DateTime? adjustedTimeFor(
    DailyPrayerTimes prayerTimes,
    Prayer prayer,
    Map<String, int> offsets,
  ) {
    final base = prayerTimes.timeForPrayer(prayer);
    if (base == null) return null;
    final offset = sanitizeOffset(offsets[keyOf(prayer)] ?? 0);
    return base.add(Duration(minutes: offset));
  }

  static DateTime? adjustedInstantFor(
    DailyPrayerTimes prayerTimes,
    Prayer prayer,
    Map<String, int> offsets,
  ) {
    final base = prayerTimes.instantForPrayer(prayer);
    if (base == null) return null;
    final offset = sanitizeOffset(offsets[keyOf(prayer)] ?? 0);
    return base.add(Duration(minutes: offset)).toUtc();
  }

  static Map<Prayer, DateTime> dailyAdjustedTimes(
    DailyPrayerTimes prayerTimes,
    Map<String, int> offsets,
  ) {
    final result = <Prayer, DateTime>{};
    for (final p in const [
      Prayer.fajr,
      Prayer.dhuhr,
      Prayer.asr,
      Prayer.maghrib,
      Prayer.isha,
    ]) {
      final t = adjustedTimeFor(prayerTimes, p, offsets);
      if (t != null) result[p] = t;
    }
    return result;
  }

  static Map<Prayer, DateTime> dailyAdjustedInstants(
    DailyPrayerTimes prayerTimes,
    Map<String, int> offsets,
  ) {
    final result = <Prayer, DateTime>{};
    for (final p in const [
      Prayer.fajr,
      Prayer.dhuhr,
      Prayer.asr,
      Prayer.maghrib,
      Prayer.isha,
    ]) {
      final instant = adjustedInstantFor(prayerTimes, p, offsets);
      if (instant != null) result[p] = instant;
    }
    return result;
  }
}
