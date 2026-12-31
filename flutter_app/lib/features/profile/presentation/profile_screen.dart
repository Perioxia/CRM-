import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/profile/presentation/delete_account_dialog.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';
import 'package:url_launcher/url_launcher.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;

    Widget link(IconData icon, String label, String path) => ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon),
      title: Text(context.t(label)),
      trailing: const Icon(Icons.chevron_right, size: 20),
      onTap: () => context.push(path),
    );

    return Scaffold(
      appBar: AppBar(title: Text(context.t('Profile'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: CircleAvatar(
              radius: 40,
              backgroundColor: context.desk.accentSubtle,
              foregroundColor: context.desk.accent,
              child: Text(
                initialOf(user?.fullName ?? ''),
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            user?.fullName ?? '—',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Text(
            user?.email ?? '',
            textAlign: TextAlign.center,
            style: TextStyle(color: context.desk.textSecondary),
          ),
          const SizedBox(height: 16),
          InfoRow(context.t('Phone'), user?.phone ?? context.t('Not set')),
          InfoRow(
            context.t('Role'),
            user == null ? '—' : context.t(roleLabel(user.role)),
          ),
          const Divider(height: 32),
          link(Icons.lock_outline, 'Change Password', '/settings'),
          link(
            Icons.phonelink_lock_outlined,
            'Two-factor authentication',
            '/settings/2fa',
          ),
          link(
            Icons.notifications_outlined,
            'Notification categories',
            '/settings/notification-preferences',
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.support_agent_outlined),
            title: Text(context.t('Contact Support')),
            subtitle: Text(
              context.t(
                "If you're having trouble with your account or permissions, please contact your organization's admin.",
              ),
            ),
            trailing: const Icon(Icons.open_in_new, size: 20),
            onTap: () => runWrite(context, () async {
              final opened = await launchUrl(
                Uri(scheme: 'mailto', path: 'support@perioxia.com'),
              );
              if (!opened) {
                throw const ApiException(
                  message: 'No email app can open this address.',
                );
              }
            }),
          ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(64, 48),
              foregroundColor: context.desk.error,
            ),
            onPressed: () async {
              await ref.read(authProvider.notifier).logout();
              if (context.mounted) context.go('/login');
            },
            icon: const Icon(Icons.logout, size: 18),
            label: Text(context.t('Sign Out')),
          ),
          // The platform admin's account is managed on the server.
          if (user != null && !user.isPlatformAdmin) ...[
            const SizedBox(height: 8),
            TextButton(
              style: TextButton.styleFrom(
                minimumSize: const Size(64, 48),
                foregroundColor: context.desk.error,
              ),
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => const DeleteAccountDialog(),
              ),
              child: Text(context.t('Delete account')),
            ),
          ],
        ],
      ),
    );
  }
}
