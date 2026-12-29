enum IslamicEventKind {
  friday('friday'),
  sacredMonth('sacred_month'),
  ramadan('ramadan'),
  lastTenRamadan('last_ten_ramadan'),
  eidAlFitr('eid_al_fitr'),
  eidAlAdha('eid_al_adha'),
  dayOfArafah('day_of_arafah'),
  firstTenDhulHijjah('first_ten_dhul_hijjah'),
  ashura('ashura'),
  daysOfTashreeq('days_of_tashreeq'),
  whiteDaysFasting('white_days_fasting'),
  mondayThursdayFasting('monday_thursday_fasting'),
  whiteDaysMondayThursdayFasting('white_days_monday_thursday_fasting');

  const IslamicEventKind(this.key);

  final String key;

  static IslamicEventKind? tryParse(String key) {
    for (final kind in values) {
      if (kind.key == key) return kind;
    }
    return null;
  }

  bool get isFast => switch (this) {
    whiteDaysFasting ||
    mondayThursdayFasting ||
    whiteDaysMondayThursdayFasting => true,
    _ => false,
  };

  bool get isEid => this == eidAlFitr || this == eidAlAdha;
}
