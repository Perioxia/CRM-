import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/settings.dart';
import 'package:perioxia_crm/data/repositories/settings_repository.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/settings/presentation/settings_widgets.dart';
import 'package:perioxia_crm/features/settings/providers/settings_providers.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

class SsoScreen extends StatelessWidget {
  const SsoScreen({super.key});

  @override
  Widget build(BuildContext context) => LoadedScreen<SamlConfig>(
    title: 'SAML SSO',
    provider: samlProvider,
    children: (context, config) => [
      Text(
        context.t(
          'Company IdP login for existing users. Paste ACS URL and SP entity ID into your IdP.',
        ),
      ),
      const SizedBox(height: 12),
      CopyRow(context.t('Company code'), config.companyCode),
      CopyRow(context.t('ACS URL'), config.acsUrl ?? '—'),
      CopyRow(context.t('SP entity ID'), config.spEntityId ?? '—'),
      const SizedBox(height: 12),
      _SamlForm(config: config),
    ],
  );
}

class _SamlForm extends ConsumerStatefulWidget {
  const _SamlForm({required this.config});

  final SamlConfig config;

  @override
  ConsumerState<_SamlForm> createState() => _SamlFormState();
}

class _SamlFormState extends ConsumerState<_SamlForm> {
  final _form = GlobalKey<FormState>();
  late final _entity = TextEditingController(text: widget.config.idpEntityId);
  late final _sso = TextEditingController(text: widget.config.idpSsoUrl);
  final _certificate = TextEditingController();
  late bool _enabled = widget.config.enabled;

  @override
  void dispose() {
    _entity.dispose();
    _sso.dispose();
    _certificate.dispose();
    super.dispose();
  }

  Widget _field(TextEditingController controller, String label) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: controller,
      autocorrect: false,
      decoration: InputDecoration(labelText: context.t(label)),
      validator: (value) =>
          (value?.trim() ?? '').isEmpty ? context.t('Required') : null,
    ),
  );

  Future<void> _save(WriteRunner run) async {
    if (!_form.currentState!.validate()) return;
    final ok = await confirmAction(
      context,
      title: context.t('Save SAML settings?'),
      message: context.t(
        _enabled
            ? 'People can sign in to your company through {idp}.'
            : 'SAML login through {idp} will be off.',
        {'idp': _entity.text.trim()},
      ),
      confirm: context.t('Save'),
    );
    if (!ok || !mounted) return;
    final certificate = _certificate.text.trim();
    await run(
      () => ref.read(settingsRepositoryProvider).saveSaml({
        'idp_entity_id': _entity.text.trim(),
        'idp_sso_url': _sso.text.trim(),
        'enabled': _enabled,
        if (certificate.isNotEmpty) 'idp_certificate_pem': certificate,
      }),
      success: 'Saved',
      onSuccess: () {
        _certificate.clear();
        ref.invalidate(samlProvider);
      },
    );
  }

  @override
  Widget build(BuildContext context) => Form(
    key: _form,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _field(_entity, 'IdP entity ID'),
        _field(_sso, 'IdP SSO URL'),
        TextFormField(
          controller: _certificate,
          autocorrect: false,
          minLines: 4,
          maxLines: 6,
          decoration: InputDecoration(
            labelText: context.t('IdP certificate (PEM)'),
            helperText: widget.config.certificateSet
                ? context.t('Already saved; paste to replace')
                : null,
            alignLabelWithHint: true,
          ),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(context.t('Enable SAML login')),
          value: _enabled,
          onChanged: (value) => setState(() => _enabled = value),
        ),
        WriteBuilder(
          builder: (context, run) => FilledButton(
            style: tallButton,
            onPressed: run == null ? null : () => _save(run),
            child: Text(context.t('Save')),
          ),
        ),
      ],
    ),
  );
}
