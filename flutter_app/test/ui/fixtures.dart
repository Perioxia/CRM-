import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/data/models/user.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';

User userFor(AppRole role) => User(
  id: 1,
  email: 'qa@manualtest.local',
  fullName: 'Quality Assurance With A Long Name',
  role: role == AppRole.platformAdmin ? 'admin' : role.name,
  companyId: role == AppRole.platformAdmin ? null : 1,
);

AuthState signedIn(AppRole role) =>
    AuthState(status: AuthStatus.authenticated, user: userFor(role));

class FixedAuth extends AuthNotifier {
  FixedAuth(this.initial);

  final AuthState initial;
  int retries = 0;

  @override
  AuthState build() => initial;

  @override
  Future<void> retry() async => retries++;
}
