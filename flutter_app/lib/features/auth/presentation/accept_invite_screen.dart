import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/repositories/auth_repository.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';

class AcceptInviteScreen extends ConsumerStatefulWidget {
  final String token;

  const AcceptInviteScreen({super.key, required this.token});

  @override
  ConsumerState<AcceptInviteScreen> createState() => _AcceptInviteScreenState();
}

class _AcceptInviteScreenState extends ConsumerState<AcceptInviteScreen> {
  final _pwCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _loading = false;
  String? _error;

  /// The account exists now; the person signs in on the login screen.
  bool _accepted = false;

  @override
  void dispose() {
    _pwCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final email = await ref
          .read(authRepositoryProvider)
          .acceptInvite(token: widget.token, password: _pwCtrl.text);
      if (!mounted) return;
      await ref.read(authProvider.notifier).login(email, _pwCtrl.text);
      // The router redirects a completed or two-factor sign-in by itself.
      if (mounted && ref.read(authProvider).status == AuthStatus.error) {
        context.go('/login');
      }
    } catch (e) {
      _failed(e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Accepts with the temporary password that came in the invitation email,
  /// which is what opening the link on the web does.
  Future<void> _keepEmailedPassword() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref
          .read(authRepositoryProvider)
          .acceptInvite(token: widget.token, password: '');
      if (mounted) setState(() => _accepted = true);
    } catch (e) {
      _failed(e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _failed(Object error) {
    if (!mounted) return;
    final message = errorMessage(error);
    setState(() {
      _accepted =
          message.contains('already been accepted') ||
          message.contains('already exists');
      _error = _accepted ? null : message;
    });
  }

  Widget _acceptedBody(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.check_circle, size: 48, color: context.desk.success),
          const SizedBox(height: 12),
          Text(
            context.t('Invitation accepted'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            context.t(
              'Your account is ready. Log in with your email and the password you received with your invitation.',
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: () => context.go('/login'),
            child: Text(context.t('Go to login')),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: context.t('Back to sign in'),
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/login'),
        ),
        title: Text(context.t('Accept invitation')),
      ),
      body: SafeArea(
        child: _accepted
            ? _acceptedBody(context)
            : SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 400),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 8),
                        Text(
                          context.t(
                            'Set a password for your account (at least 8 characters).',
                          ),
                          style: TextStyle(
                            fontSize: 14,
                            color: context.desk.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 24),
                        if (_error != null)
                          Container(
                            padding: const EdgeInsets.all(12),
                            margin: const EdgeInsets.only(bottom: 16),
                            decoration: BoxDecoration(
                              color: context.desk.error.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              context.t(_error!),
                              style: TextStyle(
                                color: context.desk.error,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        TextFormField(
                          controller: _pwCtrl,
                          obscureText: true,
                          decoration: InputDecoration(
                            labelText: context.t('Password'),
                            prefixIcon: const Icon(
                              Icons.lock_outline,
                              size: 20,
                            ),
                          ),
                          validator: (v) => (v == null || v.length < 8)
                              ? context.t('At least 8 characters')
                              : null,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _confirmCtrl,
                          obscureText: true,
                          decoration: InputDecoration(
                            labelText: context.t('Confirm password'),
                            prefixIcon: const Icon(
                              Icons.lock_outline,
                              size: 20,
                            ),
                          ),
                          validator: (v) => v != _pwCtrl.text
                              ? context.t('Passwords do not match')
                              : null,
                        ),
                        const SizedBox(height: 28),
                        FilledButton(
                          onPressed: _loading ? null : _submit,
                          child: _loading
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Text(context.t('Activate account')),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: _loading ? null : _keepEmailedPassword,
                          child: Text(
                            context.t(
                              'Use the password from my invitation email',
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}
