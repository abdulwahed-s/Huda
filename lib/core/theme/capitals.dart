import 'package:flutter/widgets.dart';

String capitals(String text, String language) =>
    (language.startsWith('tr') ? text.replaceAll('i', 'İ') : text)
        .toUpperCase();

extension CapitalsContext on BuildContext {
  String capitals(String text) =>
      _capitals(text, Localizations.maybeLocaleOf(this)?.languageCode ?? 'en');
}

const _capitals = capitals;
