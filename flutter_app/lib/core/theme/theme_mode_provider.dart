import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/storage/preferences.dart';

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);

class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() =>
      ThemeMode.values.asNameMap()[Preferences.get(Preferences.themeKey)] ??
      ThemeMode.system;

  Future<void> select(ThemeMode mode) async {
    state = mode;
    await Preferences.write(Preferences.themeKey, mode.name);
  }
}
