import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:hijri_plus/hijri_plus.dart';
import 'package:huda/core/theme/huda_format.dart';
import 'package:huda/core/utils/hijri_date_utils.dart';
import 'package:huda/data/models/cards/card_window.dart';
import 'package:huda/data/models/cards/card_wording.dart';
import 'package:huda/data/models/home/home_preferences.dart';
import 'package:huda/data/models/islamic_event_config.dart';
import 'package:huda/l10n/app_localizations.dart';
import 'package:huda/presentation/widgets/share/shared_text.dart';

import 'event_visual_identity.dart';

typedef OccasionReading = ({
  String text,
  String? meaning,
  String source,
  bool verse,
});

/// The sheet keeps this snapshot even if Home changes at Maghrib while the
/// user is picking a wording or preparing an image.
@immutable
class HomeOccasion {
  const HomeOccasion._(this.theme, this.window, this.thursday);

  final HomeThemeId theme;
  final CardWindow window;
  final bool thursday;

  IslamicEventKind? get kind => IslamicEventKind.tryParse(window.event);
  bool get gentle =>
      (kind?.isFast ?? false) || kind == IslamicEventKind.sacredMonth;
  bool get eid => kind?.isEid ?? false;
  bool get classic => theme == HomeThemeId.classic;
  bool get prayer => theme == HomeThemeId.prayerToday;
  bool get book => theme == HomeThemeId.quranJourney;
  bool get night => window.fridayPeriod == FridayPeriod.eve;
  bool get afterAsr => window.fridayPeriod == FridayPeriod.afterAsr;
  List<String> get ids => window.cards;

  /// Nothing Home shows would differ.
  bool sameAs(HomeOccasion other) =>
      other.theme == theme &&
      other.thursday == thursday &&
      other.window.event == window.event &&
      other.window.key == window.key &&
      other.window.month == window.month &&
      other.window.day == window.day &&
      other.window.choose == window.choose &&
      other.window.fridayPeriod == window.fridayPeriod &&
      listEquals(other.ids, ids);
  List<CardWording> get choices => [
    for (final id in ids) ...CardWording.available(id),
  ];

  /// A live Home event owns the slot. Only a Friday or a sacred-month
  /// opening can stand alone. A print window can start before the occasion.
  static HomeOccasion? resolve({
    required HomeThemeId theme,
    required IslamicEventConfig? event,
    required List<CardWindow>? windows,
    required DateTime now,
  }) {
    final match = CardWindow.home(windows ?? const [], event?.eventKey);
    if (match != null) return HomeOccasion._(theme, match, false);
    if (event == null) return null;

    // Recurring reminders are already bounded by Maghrib and Fajr in the
    // event service. A confirmed event still has a reading and wording list
    // when an adjusted prayer schedule is unavailable.
    final local = now.toLocal();
    HijriDate? hijri;
    try {
      hijri = hijriDateFromDateTime(local);
    } on UnsupportedCalendarDateError {
      // Do not guess a day-specific suggestion outside the calendar range.
    }
    final kind = IslamicEventKind.tryParse(event.eventKey);
    final fast = kind?.isFast ?? false;
    final day = hijri?.day;
    final year = hijri?.year ?? local.year;
    final month = event.hijriMonth;
    if (kind == IslamicEventKind.sacredMonth && (month < 1 || month > 12)) {
      return null;
    }
    final identity = switch (kind) {
      IslamicEventKind.ramadan ||
      IslamicEventKind.lastTenRamadan => 'ramadan/$year',
      IslamicEventKind.sacredMonth => 'sacred_month/$year/$month',
      _ when fast => '${event.eventKey}/$year/$month/${event.hijriDayStart}',
      _ => '${event.eventKey}/$year',
    };
    final weekday = event.fastingWeekday ?? local.weekday;
    return HomeOccasion._(
      theme,
      CardWindow(
        event.eventKey,
        identity,
        occasionCards(event.eventKey, day: day ?? 0),
        month: month,
        day: day,
        choose:
            kind == IslamicEventKind.ramadan &&
            (day == null || day > 3 && day < 21),
      ),
      weekday == DateTime.thursday || weekday == DateTime.wednesday,
    );
  }

  String title(AppLocalizations l) => switch (kind) {
    IslamicEventKind.friday => night ? l.occasionFridayEve : l.occasionFriday,
    IslamicEventKind.ramadan => l.occasionRamadan,
    IslamicEventKind.lastTenRamadan => l.cardsTitle06,
    IslamicEventKind.eidAlFitr => l.occasionFitr,
    IslamicEventKind.eidAlAdha => l.occasionAdha,
    IslamicEventKind.dayOfArafah => l.eventDayOfArafah,
    IslamicEventKind.firstTenDhulHijjah => l.occasionFirstTen,
    IslamicEventKind.ashura => l.occasionAshura,
    IslamicEventKind.daysOfTashreeq => l.eventDaysTashreeq,
    IslamicEventKind.whiteDaysFasting => l.cardsTitle17,
    IslamicEventKind.mondayThursdayFasting =>
      thursday ? l.occasionThursday : l.occasionMonday,
    IslamicEventKind.whiteDaysMondayThursdayFasting =>
      thursday ? l.occasionWhiteThursday : l.occasionWhiteMonday,
    IslamicEventKind.sacredMonth => l.occasionMonth(
      hijriMonthName(l, window.month!),
    ),
    null => l.eventSpecialOccasion,
  };

  String wish(AppLocalizations l) => switch (kind) {
    IslamicEventKind.friday => afterAsr ? l.occasionDua : l.occasionSalawat,
    IslamicEventKind.ramadan => l.occasionRamadanWish,
    IslamicEventKind.lastTenRamadan => l.occasionLastWish,
    IslamicEventKind.eidAlFitr => l.occasionFitrWish,
    IslamicEventKind.eidAlAdha => l.occasionAdhaWish,
    IslamicEventKind.dayOfArafah => l.occasionArafahWish,
    IslamicEventKind.firstTenDhulHijjah => l.occasionFirstWish,
    IslamicEventKind.ashura => l.occasionAshuraWish,
    IslamicEventKind.daysOfTashreeq => l.occasionTashreeqWish,
    IslamicEventKind.whiteDaysFasting ||
    IslamicEventKind.whiteDaysMondayThursdayFasting => l.occasionWhiteWish,
    IslamicEventKind.mondayThursdayFasting => l.occasionFastWish,
    IslamicEventKind.sacredMonth => l.occasionMonthWish,
    null => l.eventSpecialOccasionSubtitle,
  };

  String guidance(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return context.hudaFormat.localize(switch (kind) {
      IslamicEventKind.friday => l.occasionFridayGuide,
      IslamicEventKind.ramadan => l.eventRamadanGuidance,
      IslamicEventKind.lastTenRamadan => l.occasionLastGuide,
      IslamicEventKind.eidAlFitr => l.eventEidAlFitrGuidance,
      IslamicEventKind.eidAlAdha => l.eventEidAlAdhaGuidance,
      IslamicEventKind.dayOfArafah => l.occasionArafahGuide,
      IslamicEventKind.firstTenDhulHijjah => l.eventFirstTenDhulHijjahGuidance,
      IslamicEventKind.ashura => l.eventAshuraGuidance,
      IslamicEventKind.daysOfTashreeq => l.eventDaysTashreeqGuidance,
      IslamicEventKind.whiteDaysFasting => l.occasionWhiteGuide,
      IslamicEventKind.mondayThursdayFasting => l.occasionFastGuide,
      IslamicEventKind.whiteDaysMondayThursdayFasting =>
        thursday ? l.occasionThursdayGuide : l.occasionMondayGuide,
      IslamicEventKind.sacredMonth => l.occasionMonthGuide(
        hijriMonthName(l, window.month!),
      ),
      null => l.eventSpecialOccasionGuidance,
    });
  }

  List<OccasionReading> readings(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final lang = Localizations.localeOf(context).languageCode;
    OccasionReading existing(String id) {
      final w = CardWording.available(id).first;
      return (
        text: w.arabic,
        meaning: w.meaning(lang),
        source: wordingReference(context, w),
        verse: w.kind == WordingKind.quran,
      );
    }

    OccasionReading passage(
      String text,
      String meaning,
      String source, {
      bool verse = true,
    }) => (
      text: text,
      meaning: lang == 'ar' ? null : meaning,
      source: sharedReference(context.hudaFormat, source),
      verse: verse,
    );
    return switch (kind) {
      IslamicEventKind.friday => [existing('01')],
      IslamicEventKind.sacredMonth => [existing('15')],
      IslamicEventKind.firstTenDhulHijjah => [existing('08')],
      IslamicEventKind.dayOfArafah => [existing('10')],
      IslamicEventKind.ashura => [existing('13')],
      IslamicEventKind.whiteDaysFasting => [existing('17')],
      IslamicEventKind.whiteDaysMondayThursdayFasting => [
        existing('17'),
        existing('16'),
      ],
      IslamicEventKind.mondayThursdayFasting => [existing('16')],
      IslamicEventKind.eidAlFitr => [
        passage(
          l.eventEidAlFitrArabic,
          l.eventEidAlFitrTranslation,
          l.eventEidAlFitrSource,
          verse: false,
        ),
      ],
      IslamicEventKind.eidAlAdha => [
        passage(
          l.eventEidAlAdhaArabic,
          l.eventEidAlAdhaTranslation,
          l.eventEidAlAdhaSource,
        ),
      ],
      IslamicEventKind.ramadan => [
        passage(
          l.eventRamadanArabic,
          l.eventRamadanTranslation,
          l.eventRamadanSource,
        ),
      ],
      IslamicEventKind.lastTenRamadan => [
        passage(
          l.eventLastTenRamadanArabic,
          l.eventLastTenRamadanTranslation,
          l.eventLastTenRamadanSource,
        ),
      ],
      IslamicEventKind.daysOfTashreeq => [
        passage(
          l.eventDaysTashreeqArabic,
          l.eventDaysTashreeqTranslation,
          l.eventDaysTashreeqSource,
        ),
      ],
      null => [],
    };
  }
}

String wordingReference(BuildContext context, CardWording w) {
  final l = AppLocalizations.of(context)!;
  final lang = Localizations.localeOf(context).languageCode;
  final source = switch (w.id) {
    '01' => l.occasionRefSalawat,
    '02' => l.occasionRefKahf,
    '03' => l.occasionRefHour,
    '03b' => l.occasionRefAsr,
    '05' => l.occasionRefGates,
    '06' => l.occasionRefPardon,
    '07' => l.occasionRefIftar,
    '08' => l.occasionRefGoodDeeds,
    '10' || '13' => l.occasionRefExpiation,
    '13c' => l.occasionRefAshura,
    '16b' => l.occasionRefWeekly,
    '09' => l.occasionRefMasud,
    '09b' => l.occasionRefSalman,
    '11' || '12' => l.occasionRefEid,
    '11b' || '12b' => l.occasionCustomary,
    '15-support' => l.occasionRefMonths,
    '16' => l.occasionRefFast,
    '17' => l.occasionRefWhite,
    '17b' => l.occasionRefWhiteReward,
    _ => w.attribution(lang),
  };
  return sharedReference(context.hudaFormat, source);
}
