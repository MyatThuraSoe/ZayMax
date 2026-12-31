import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/logging/app_logger.dart';
import '../../l10n/app_localizations.dart';

const appLocalePreferenceKey = 'app_locale';
const supportedAppLocales = [Locale('en'), Locale('my')];
const appLocalizationDelegates = <LocalizationsDelegate<dynamic>>[
  AppLocalizations.delegate,
  ...GlobalMaterialLocalizations.delegates,
];

final appLocaleProvider = NotifierProvider<AppLocaleController, Locale>(
  AppLocaleController.new,
);

class AppLocaleController extends Notifier<Locale> {
  bool _selectionMade = false;

  @override
  Locale build() {
    unawaited(_restorePreference());
    return supportedAppLocales.first;
  }

  Future<void> setLocale(Locale locale) async {
    final languageCode = locale.languageCode;
    if (!supportedAppLocales.any((item) => item.languageCode == languageCode)) {
      return;
    }
    _selectionMade = true;
    state = Locale(languageCode);
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(appLocalePreferenceKey, languageCode);
    } catch (error, stackTrace) {
      AppLogger.error(
        'Could not save the selected application language',
        error: error,
        stackTrace: stackTrace,
      );
      rethrow;
    }
  }

  Future<void> _restorePreference() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final languageCode = preferences.getString(appLocalePreferenceKey);
      if (!_selectionMade &&
          supportedAppLocales
              .any((item) => item.languageCode == languageCode)) {
        state = Locale(languageCode!);
      }
    } catch (error, stackTrace) {
      AppLogger.error(
        'Could not restore the saved application language; using English.',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }
}
