import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Device settings that survive logout. Read once by [load] before the app starts.
class Preferences {
  Preferences._();

  static const localeKey = 'pref_locale';
  static const themeKey = 'pref_theme';

  static const _storage = FlutterSecureStorage();
  static final _values = <String, String>{};

  static String? get(String key) => _values[key];

  static Future<void> load() async {
    _values.clear();
    for (final key in [localeKey, themeKey]) {
      final value = await _storage.read(key: key);
      if (value != null) _values[key] = value;
    }
  }

  static Future<void> write(String key, String value) async {
    _values[key] = value;
    await _storage.write(key: key, value: value);
  }
}
