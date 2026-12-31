import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/settings.dart';
import 'package:perioxia_crm/data/repositories/settings_repository.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/settings/presentation/settings_widgets.dart';
import 'package:perioxia_crm/features/settings/providers/settings_providers.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

class ApiKeysScreen extends StatelessWidget {
  const ApiKeysScreen({super.key});

  @override
  Widget build(BuildContext context) => LoadedScreen<List<ApiKeyInfo>>(
    title: 'API keys',
    provider: apiKeysProvider,
    children: (context, keys) => [
      Text(
        context.t(
          'Authenticate integrations against {path} with a read or write key.',
          {'path': '/api/v1/'},
        ),
      ),
      const SizedBox(height: 12),
      const _CreateKey(),
      SectionTitle(context.t('Live keys')),
      if (keys.isEmpty) Muted(context.t('No live API keys yet.')),
      for (final key in keys) _KeyCard(key: ValueKey(key.id), apiKey: key),
    ],
  );
}

class _CreateKey extends ConsumerStatefulWidget {
  const _CreateKey();

  @override
  ConsumerState<_CreateKey> createState() => _CreateKeyState();
}

class _CreateKeyState extends ConsumerState<_CreateKey> {
  final _name = TextEditingController();
  String _access = 'read';

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _create(WriteRunner run) async {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    final ok = await confirmAction(
      context,
      title: context.t('Create key?'),
      message: context.t('The key "{name}" can {access} your company data.', {
        'name': name,
        'access': context.t(_access == 'read' ? 'read' : 'read and change'),
      }),
      confirm: context.t('Create key'),
    );
    if (!ok || !mounted) return;
    var token = '';
    await run(
      () async => token = await ref
          .read(settingsRepositoryProvider)
          .createApiKey(name, _access),
      onSuccess: () {
        _name.clear();
        ref.invalidate(apiKeysProvider);
        showSecret(
          context,
          title: context.t('Copy this token now'),
          values: {context.t('Token'): token},
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        controller: _name,
        maxLength: 80,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(labelText: context.t('Key name')),
      ),
      Picker<String>(
        label: 'Access',
        value: _access,
        options: const {
          'read': 'Read (GET only)',
          'write': 'Write (GET + POST/PATCH)',
        },
        onChanged: (value) => setState(() => _access = value),
      ),
      const SizedBox(height: 12),
      WriteBuilder(
        builder: (context, run) => FilledButton(
          style: tallButton,
          onPressed: run == null || _name.text.trim().isEmpty
              ? null
              : () => _create(run),
          child: Text(context.t('Create key')),
        ),
      ),
    ],
  );
}

class _KeyCard extends ConsumerWidget {
  const _KeyCard({super.key, required this.apiKey});

  final ApiKeyInfo apiKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AdminCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(apiKey.name, style: const TextStyle(fontWeight: FontWeight.w700)),
        Muted('${apiKey.prefix}…'),
        Muted(
          '${context.t(apiKey.access == 'read' ? 'Read' : 'Write')} · '
          '${apiKey.lastUsedAt == null ? context.t('never used') : context.t('last used {date}', {'date': formatDateTime(apiKey.lastUsedAt)})}',
        ),
        WriteBuilder(
          builder: (context, run) => TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: context.desk.error),
            onPressed: run == null
                ? null
                : () async {
                    final ok = await confirmAction(
                      context,
                      title: context.t('Revoke this key?'),
                      message: context.t(
                        'Integrations using "{name}" stop working immediately.',
                        {'name': apiKey.name},
                      ),
                      confirm: context.t('Revoke'),
                      destructive: true,
                    );
                    if (!ok || !context.mounted) return;
                    await run(
                      () => ref
                          .read(settingsRepositoryProvider)
                          .revokeApiKey(apiKey.id),
                      success: 'Key revoked',
                      onSuccess: () => ref.invalidate(apiKeysProvider),
                    );
                  },
            icon: const Icon(Icons.delete_outline, size: 18),
            label: Text(context.t('Revoke')),
          ),
        ),
      ],
    ),
  );
}
