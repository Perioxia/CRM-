import 'package:perioxia_crm/core/constants/app_constants.dart';

/// Pages a company shares with its own customers, as the web app's
/// `publicPaths.cjs`.
const _customerPrefixes = ['/f', '/w', '/p', '/book', '/c'];

bool _isCustomerPath(String path) => _customerPrefixes.any(
  (prefix) => path == prefix || path.startsWith('$prefix/'),
);

/// Screens anyone may open, signed in or not.
bool isPublicPath(String path) =>
    _isCustomerPath(path) || path == '/privacy' || path == '/about';

/// The in-app location of a link to a customer page on our own host, or null
/// for anything else.
String? customerPageLocation(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null) return null;
  if (uri.hasAuthority && uri.host != Uri.parse(AppConstants.apiBaseUrl).host) {
    return null;
  }
  return _isCustomerPath(uri.path) ? uri.path : null;
}
