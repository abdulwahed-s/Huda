import 'dart:ui';

import 'package:huda/data/zakat/zakat_currency_data.dart';

abstract final class ZakatCurrencies {
  static const String fallback = 'USD';

  static const Set<String> unsteady = {
    'SYP',
    'SDG',
    'LBP',
    'EGP',
    'ARS',
    'VES',
    'YER',
  };

  static List<String> get all => zakatCurrencyCodes;

  static bool supports(String code) => zakatCurrencyCodes.contains(code);

  static String name(String code, String languageCode) =>
      zakatCurrencyNames[languageCode]?[code] ??
      zakatCurrencyNames['en']?[code] ??
      code;

  static String forLocales(List<Locale> locales) {
    for (final locale in locales) {
      final region = locale.countryCode?.toUpperCase();
      final code = region == null ? null : zakatRegionCurrency[region];
      if (code != null) return code;
    }
    return fallback;
  }

  static List<String> suggested({
    required String current,
    required String languageCode,
    String? region,
    int limit = 5,
  }) {
    final list = <String>[current];
    void add(String? code) {
      if (code != null && supports(code) && !list.contains(code)) {
        list.add(code);
      }
    }

    add(region == null ? null : zakatRegionCurrency[region.toUpperCase()]);
    for (final code in zakatLanguageCurrencies[languageCode] ?? const []) {
      if (list.length >= limit) break;
      add(code);
    }
    return list;
  }
}
