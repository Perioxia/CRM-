import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/storage/preferences.dart';

final localeProvider = NotifierProvider<LocaleNotifier, Locale>(
  LocaleNotifier.new,
);

class LocaleNotifier extends Notifier<Locale> {
  @override
  Locale build() =>
      Locale(Preferences.get(Preferences.localeKey) == 'hi' ? 'hi' : 'en');

  Future<void> select(Locale locale) async {
    state = locale;
    await Preferences.write(Preferences.localeKey, locale.languageCode);
  }
}
