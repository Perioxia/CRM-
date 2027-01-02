import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/constants/api_endpoints.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/i18n/locale_provider.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/theme_mode_provider.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/more/menu/menu_item.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

const _webSettingsExtras = {'/campaigns', '/mass-email', '/cases'};
const _commerceSettings = {
  '/price-books',
  '/quote-plans',
  '/approval-settings',
};

/// Every area's `/settings/...` menu entry, so a new settings screen only needs
/// its menu row. The web also links campaigns, mass email and cases here for
/// the admin and MD, and commerce setup pages wherever the role can open them.
List<AppMenuItem> settingsLinks(AppRole? role) {
  final extras = role == AppRole.admin || role == AppRole.md;
  final seen = <String>{};
  return [
    for (final section in menuSections(role))
      for (final item in section.items)
        if ((item.path.startsWith('/settings/') ||
                _commerceSettings.contains(item.path) &&
                    canAccess(item.path, role) ||
                extras && _webSettingsExtras.contains(item.path)) &&
            seen.add(item.path))
          item,
  ];
}

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _clearPasswords() {
    _current.clear();
    _next.clear();
    _confirm.clear();
  }

  Widget _passwordField(
    TextEditingController controller,
    String label,
    IconData icon,
    String? Function(String value) validate,
  ) {
    return TextFormField(
      controller: controller,
      obscureText: true,
      decoration: InputDecoration(
        labelText: context.t(label),
        prefixIcon: Icon(icon, size: 20),
      ),
      validator: (value) {
        final message = validate(value ?? '');
        return message == null ? null : context.t(message);
      },
    );
  }

  Widget _heading(String title) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 12),
    child: Text(
      context.t(title),
      style: Theme.of(context).textTheme.titleMedium,
    ),
  );

  Widget _link(IconData icon, String label, VoidCallback onTap) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon),
    title: Text(context.t(label)),
    trailing: const Icon(Icons.chevron_right, size: 20),
    onTap: onTap,
  );

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    final themeMode = ref.watch(themeModeProvider);
    final role = appRoleOf(ref.watch(authProvider).user);
    final links = settingsLinks(role);

    return Scaffold(
      appBar: AppBar(title: Text(context.t('Settings'))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.t('Language'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 'en', label: Text('English')),
                ButtonSegment(value: 'hi', label: Text('हिन्दी')),
              ],
              selected: {locale.languageCode},
              onSelectionChanged: (selection) => runWrite(
                context,
                () => ref
                    .read(localeProvider.notifier)
                    .select(Locale(selection.first)),
              ),
            ),
            _heading('Theme'),
            SegmentedButton<ThemeMode>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: ThemeMode.system,
                  label: Text(context.t('System')),
                ),
                ButtonSegment(
                  value: ThemeMode.light,
                  label: Text(context.t('Light')),
                ),
                ButtonSegment(
                  value: ThemeMode.dark,
                  label: Text(context.t('Dark')),
                ),
              ],
              selected: {themeMode},
              onSelectionChanged: (selection) => runWrite(
                context,
                () => ref
                    .read(themeModeProvider.notifier)
                    .select(selection.first),
              ),
            ),
            if (links.isNotEmpty) _heading('Setup & integrations'),
            for (final item in links)
              _link(item.icon, item.label, () => context.push(item.path)),
            _heading('Change Password'),
            Form(
              key: _form,
              child: Column(
                children: [
                  _passwordField(
                    _current,
                    'Current Password',
                    Icons.lock_outline,
                    (value) => value.isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 12),
                  _passwordField(
                    _next,
                    'New Password',
                    Icons.lock_reset,
                    (value) => value.length < 8
                        ? 'New password must be at least 8 characters'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  _passwordField(
                    _confirm,
                    'Confirm New Password',
                    Icons.lock_reset,
                    (value) =>
                        value != _next.text ? 'Passwords do not match' : null,
                  ),
                  const SizedBox(height: 16),
                  WriteBuilder(
                    builder: (context, run) => SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(64, 48),
                        ),
                        onPressed: run == null
                            ? null
                            : () {
                                if (!_form.currentState!.validate()) return;
                                run(
                                  () => ref
                                      .read(apiClientProvider)
                                      .post(
                                        ApiEndpoints.changePassword,
                                        data: {
                                          'current_password': _current.text,
                                          'new_password': _next.text,
                                        },
                                      ),
                                  success: 'Password changed successfully',
                                  onSuccess: _clearPasswords,
                                );
                              },
                        child: Text(context.t('Update Password')),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            _heading('Account & support'),
            _link(
              Icons.phonelink_lock_outlined,
              'Two-factor authentication',
              () => context.push('/settings/2fa'),
            ),
            if (canAccess('/settings/leave', role))
              _link(
                Icons.event_busy_outlined,
                'Leave requests',
                () => context.push('/settings/leave'),
              ),
            if (role != AppRole.platformAdmin)
              _link(
                Icons.notifications_active_outlined,
                'Notification categories',
                () => context.push('/settings/notification-preferences'),
              ),
            _link(
              Icons.bug_report_outlined,
              'Report Bug',
              () => context.push('/report-bug'),
            ),
            if (canAccess('/finance-ledgers', role))
              _link(
                Icons.menu_book_outlined,
                'Financial Ledgers',
                () => context.push('/finance-ledgers'),
              ),
            _heading('App'),
            _link(
              Icons.description_outlined,
              'Open-source licences',
              () => showLicensePage(
                context: context,
                applicationName: 'Perioxia CRM',
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.info_outline),
              title: Text(context.t('Version')),
              subtitle: const Text('1.0.0'),
            ),
          ],
        ),
      ),
    );
  }
}
