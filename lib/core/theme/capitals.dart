import 'package:flutter/widgets.dart';

/// [text] in capitals, by the rules of [language]. Dart's own `toUpperCase`
/// turns the Turkish "i" into "I", a different letter, instead of "İ".
String capitals(String text, String language) =>
    (language.startsWith('tr') ? text.replaceAll('i', 'İ') : text)
        .toUpperCase();

extension CapitalsContext on BuildContext {
  /// [text] in capitals, by the rules of the app's language.
  String capitals(String text) =>
      _capitals(text, Localizations.maybeLocaleOf(this)?.languageCode ?? 'en');
}

const _capitals = capitals;
