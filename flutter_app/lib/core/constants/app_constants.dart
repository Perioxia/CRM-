class AppConstants {
  AppConstants._();

  static const String appName = 'Perioxia CRM';
  static const String appVersion = '1.0.0';

  /// Override with `--dart-define=API_BASE_URL=...`.
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://crm.perioxia.com',
  );

  /// Notification polling interval.
  static const Duration notificationPollInterval = Duration(seconds: 30);

  static const String tokenStorageKey = 'access_token';
  static const String refreshTokenKey = 'refresh_token';

  /// Bearer for `/api/platform/*` (CRM / tenant operator). Obtained via platform login.
  static const String platformAccessTokenKey = 'platform_access_token';
  static const String activeTeamKey = 'active_team_id';

  /// Pagination defaults.
  static const int defaultPageSize = 20;
  static const int maxPageSize = 100;
}
