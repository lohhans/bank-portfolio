import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:lastro/app/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Delegates de localização. O `material_ui` (Flutter 3.50) tem os próprios
/// tipos de localização Material/Cupertino, diferentes dos do
/// `flutter_localizations`; por isso a lista não vem do arquivo gerado.
const appLocalizationsDelegates = <LocalizationsDelegate<Object?>>[
  AppLocalizations.delegate,
  GlobalMaterialLocalizations.delegate,
  GlobalCupertinoLocalizations.delegate,
  GlobalWidgetsLocalizations.delegate,
];
