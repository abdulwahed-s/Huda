import 'package:flutter_localizations/flutter_localizations.dart' as legacy;
import 'package:huda/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

const hudaLocalizationsDelegates = <LocalizationsDelegate<dynamic>>[
  AppLocalizations.delegate,
  ...GlobalMaterialLocalizations.delegates,
  // ignore: deprecated_member_use
  legacy.GlobalMaterialLocalizations.delegate,
  // ignore: deprecated_member_use
  legacy.GlobalCupertinoLocalizations.delegate,
];
