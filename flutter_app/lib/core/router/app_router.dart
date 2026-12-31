import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/router/go_router_refresh.dart';
import 'package:perioxia_crm/core/router/not_found_screen.dart';
import 'package:perioxia_crm/core/router/offline_screen.dart';
import 'package:perioxia_crm/core/router/route_names.dart';
import 'package:perioxia_crm/core/router/routes/admin_routes.dart';
import 'package:perioxia_crm/core/router/routes/catalog_routes.dart';
import 'package:perioxia_crm/core/router/routes/inbox_routes.dart';
import 'package:perioxia_crm/core/router/routes/pipeline_routes.dart';
import 'package:perioxia_crm/core/router/routes/sales_routes.dart';
import 'package:perioxia_crm/core/router/routes/crm_web_routes.dart';
import 'package:perioxia_crm/core/router/routes/commerce_web_routes.dart';
import 'package:perioxia_crm/core/router/routes/insights_web_routes.dart';
import 'package:perioxia_crm/core/router/routes/outreach_web_routes.dart';
import 'package:perioxia_crm/core/router/routes/settings_web_routes.dart';
import 'package:perioxia_crm/core/router/routes/public_web_routes.dart';
import 'package:perioxia_crm/core/router/sales_home.dart';
import 'package:perioxia_crm/features/auth/presentation/accept_invite_screen.dart';
import 'package:perioxia_crm/features/auth/presentation/forgot_password_screen.dart';
import 'package:perioxia_crm/features/auth/presentation/login_screen.dart';
import 'package:perioxia_crm/features/auth/presentation/mfa_setup_screen.dart';
import 'package:perioxia_crm/features/auth/presentation/mfa_verify_screen.dart';
import 'package:perioxia_crm/features/auth/presentation/signup_screen.dart';
import 'package:perioxia_crm/features/auth/presentation/sso_return_screen.dart';
import 'package:perioxia_crm/features/auth/presentation/sso_screen.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/public/public_links.dart';
import 'package:perioxia_crm/features/shell/app_shell.dart';

bool _isSignedOutPath(String path) =>
    path == '/login' ||
    path == '/login/2fa' ||
    path == '/login/2fa-setup' ||
    path == '/login/sso' ||
    path == '/sso' ||
    path == '/signup' ||
    path == '/forgot-password' ||
    path.startsWith('/accept-invite/');

/// Where [path] must be sent for this session, or null to stay.
String? authRedirect(AuthState auth, String path) {
  String? goTo(String target) => path == target ? null : target;
  // Customer pages open for anyone, whatever state the sign-in is in.
  if (isPublicPath(path)) return null;
  switch (auth.status) {
    case AuthStatus.initial:
    case AuthStatus.loading:
      return null;
    case AuthStatus.offline:
      return goTo('/offline');
    case AuthStatus.mfaChallenge:
      return goTo('/login/2fa');
    case AuthStatus.mfaSetup:
      return goTo('/login/2fa-setup');
    case AuthStatus.error:
    case AuthStatus.unauthenticated:
      return _isSignedOutPath(path) ? null : '/login';
    case AuthStatus.authenticated:
      final home = homePathForUser(auth.user);
      if (path == '/' || path == '/offline' || _isSignedOutPath(path)) {
        return home;
      }
      // Paths missing from the table are left to the not-found screen.
      if (!routeAccess.containsKey(sectionOf(path))) return null;
      return canAccess(path, appRoleOf(auth.user)) ? null : home;
  }
}

/// Every route that renders inside the bottom-navigation shell.
List<RouteBase> get shellRoutes => [
  ...salesRoutes,
  ...pipelineRoutes,
  ...catalogRoutes,
  ...inboxRoutes,
  ...adminRoutes,
  ...crmWebRoutes,
  ...commerceWebRoutes,
  ...insightsWebRoutes,
  ...outreachWebRoutes,
  ...settingsWebRoutes,
];

final appRouterProvider = Provider<GoRouter>((ref) {
  final refresh = ref.watch(goRouterRefreshProvider);
  final router = GoRouter(
    initialLocation: '/login',
    refreshListenable: refresh,
    redirect: (context, state) =>
        authRedirect(ref.read(authProvider), state.uri.path),
    errorBuilder: (_, _) => const NotFoundScreen(),
    routes: [
      GoRoute(
        path: '/login',
        name: RouteNames.login,
        builder: (_, _) => const LoginScreen(),
      ),
      GoRoute(
        path: '/login/2fa',
        name: RouteNames.login2fa,
        builder: (_, _) => const MfaVerifyScreen(),
      ),
      GoRoute(
        path: '/login/2fa-setup',
        name: RouteNames.login2faSetup,
        builder: (_, _) => const MfaSetupScreen(),
      ),
      GoRoute(
        path: '/login/sso',
        builder: (_, state) => SsoScreen(
          startPath:
              '/api/auth/saml/${Uri.encodeComponent(state.uri.queryParameters['company'] ?? '')}/start',
        ),
      ),
      GoRoute(
        path: '/sso',
        builder: (_, state) => SsoReturnScreen(
          code: state.uri.queryParameters['code'],
          errorCode: state.uri.queryParameters['oauth_error'],
        ),
      ),
      GoRoute(
        path: '/forgot-password',
        name: RouteNames.forgotPassword,
        builder: (_, _) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/signup',
        name: RouteNames.signup,
        builder: (_, _) => const SignupScreen(),
      ),
      GoRoute(
        path: '/accept-invite/:token',
        name: RouteNames.acceptInvite,
        builder: (_, state) =>
            AcceptInviteScreen(token: state.pathParameters['token']!),
      ),
      GoRoute(path: '/offline', builder: (_, _) => const OfflineScreen()),
      ...publicWebRoutes,
      ShellRoute(
        builder: (_, _, child) => AppShell(child: child),
        routes: shellRoutes,
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
