import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';

/// Self-service account deletion. The router leaves for sign-in once it succeeds.
class DeleteAccountDialog extends ConsumerStatefulWidget {
  const DeleteAccountDialog({super.key});

  @override
  ConsumerState<DeleteAccountDialog> createState() =>
      _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends ConsumerState<DeleteAccountDialog> {
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    final navigator = Navigator.of(context, rootNavigator: true);
    final auth = ref.read(authProvider.notifier);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await auth.deleteAccount(_password.text);
      if (navigator.mounted) navigator.pop();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = errorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.t('Delete your account?')),
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.t(
            'You will be signed out everywhere and your name, email and phone are removed. Records you worked on stay with your company. This cannot be undone.',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _password,
          enabled: !_busy,
          obscureText: true,
          autocorrect: false,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(labelText: context.t('Password')),
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(context.t(_error!), style: TextStyle(color: context.desk.error)),
        ],
      ],
    ),
    actions: [
      TextButton(
        onPressed: _busy ? null : () => Navigator.of(context).pop(),
        child: Text(context.t('Cancel')),
      ),
      FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: context.desk.error,
          foregroundColor: context.desk.textInverse,
        ),
        onPressed: _busy || _password.text.isEmpty ? null : _delete,
        child: Text(context.t('Delete account')),
      ),
    ],
  );
}
