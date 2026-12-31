import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/storage/secure_storage.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/auth/sso.dart';

/// Where the browser lands after a Google or Microsoft sign-in.
class SsoReturnScreen extends ConsumerStatefulWidget {
  const SsoReturnScreen({super.key, this.code, this.errorCode});

  final String? code;
  final String? errorCode;

  @override
  ConsumerState<SsoReturnScreen> createState() => _SsoReturnScreenState();
}

class _SsoReturnScreenState extends ConsumerState<SsoReturnScreen> {
  bool _started = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // The startup check must finish first, or it would overwrite the sign-in.
    ref.listenManual(authProvider.select((auth) => auth.status), (_, status) {
      if (_started ||
          status == AuthStatus.initial ||
          status == AuthStatus.loading) {
        return;
      }
      _started = true;
      Future.microtask(_finish);
    }, fireImmediately: true);
  }

  Future<void> _finish() async {
    if (!mounted) return;
    final auth = ref.read(authProvider.notifier);
    final errorCode = widget.errorCode;
    final code = widget.code;
    final verifier = await SecureStorage.read(ssoVerifierKey);
    await SecureStorage.delete(ssoVerifierKey);
    if (errorCode != null || code == null || verifier == null) {
      if (mounted) {
        setState(() => _error = ssoErrorMessage(errorCode ?? ''));
      }
      return;
    }
    await auth.completeAppSso(code, verifier);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(authProvider);
    final error =
        _error ?? (state.status == AuthStatus.error ? state.error : null);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: error == null
              ? const CircularProgressIndicator()
              : Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        context.t(error),
                        textAlign: TextAlign.center,
                        style: TextStyle(color: context.desk.error),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () => context.go('/login'),
                        child: Text(context.t('Back to sign in')),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}
