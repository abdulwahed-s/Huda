import 'package:flutter_localizations/flutter_localizations.dart' as legacy;
import 'package:huda/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// What every [MaterialApp] of Huda needs to show its languages.
///
/// The legacy ones are for flutter_markdown_plus, which still uses Flutter's own
/// Material library: the menu for selected text opens in the app's overlay, so
/// a bridge around the text itself does not reach it.
const hudaLocalizationsDelegates = <LocalizationsDelegate<dynamic>>[
  AppLocalizations.delegate,
  ...GlobalMaterialLocalizations.delegates,
  // ignore: deprecated_member_use
  legacy.GlobalMaterialLocalizations.delegate,
  // ignore: deprecated_member_use
  legacy.GlobalCupertinoLocalizations.delegate,
];
