import 'dart:ui';

import 'package:locale_names/locale_names.dart';

String languageNameIn(Locale locale, String code) {
  var table = '$locale';
  while (true) {
    final name = (DisplayNames.tables[table] as Map<String, String>?)?[code];
    if (name != null) return name;
    final cut = table.lastIndexOf('_');
    if (cut < 0) return Locale(code).defaultDisplayLanguage;
    table = table.substring(0, cut);
  }
}
