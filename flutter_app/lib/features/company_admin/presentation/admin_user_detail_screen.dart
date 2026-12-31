import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/admin_company.dart';
import 'package:perioxia_crm/data/repositories/company_admin_repository.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/company_admin/providers/company_admin_providers.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';
import 'package:perioxia_crm/shared/widgets/status_badge.dart';

class AdminUserDetailScreen extends ConsumerWidget {
  const AdminUserDetailScreen({super.key, required this.userId});

  final int userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ownAccount = ref.watch(authProvider).user?.id == userId;
    return Scaffold(
      appBar: AppBar(title: Text(context.t('User'))),
      body: AsyncView<AdminUserDetail>(
        value: ref.watch(companyAdminUserDetailProvider(userId)),
        onRetry: () => ref.invalidate(companyAdminUserDetailProvider(userId)),
        data: (user) => _UserBody(user: user, ownAccount: ownAccount),
      ),
    );
  }
}

class _UserBody extends ConsumerWidget {
  const _UserBody({required this.user, required this.ownAccount});

  final AdminUserDetail user;
  final bool ownAccount;

  CompanyAdminRepository _repo(WidgetRef ref) =>
      ref.read(companyAdminRepositoryProvider);

  void _reload(WidgetRef ref) =>
      ref.invalidate(companyAdminUserDetailProvider(user.id));

  /// Confirms, writes, then shows [done] or the sentence the server returned.
  Future<void> _apply(
    BuildContext context,
    WidgetRef ref,
    WriteRunner run, {
    required String title,
    required String message,
    required String confirm,
    required Future<String?> Function() write,
    String? done,
    bool destructive = false,
    bool leave = false,
  }) async {
    final ok = await confirmAction(
      context,
      title: title,
      message: message,
      confirm: confirm,
      destructive: destructive,
    );
    if (!ok || !context.mounted) return;
    String? reply;
    await run(
      () async => reply = await write(),
      onSuccess: () {
        showNote(context, done ?? reply!);
        if (leave) {
          context.pop();
        } else {
          _reload(ref);
        }
      },
    );
  }

  Widget _rolePicker(
    BuildContext context,
    WidgetRef ref,
    WriteRunner? run,
  ) => InputDecorator(
    decoration: InputDecoration(labelText: context.t('Role')),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: user.role,
        isExpanded: true,
        isDense: true,
        items: [
          for (final role in {...tenantRoles, user.role})
            DropdownMenuItem(
              value: role,
              child: Text(context.t(roleLabel(role))),
            ),
        ],
        onChanged: run == null || ownAccount
            ? null
            : (role) {
                if (role == null || role == user.role) return;
                _apply(
                  context,
                  ref,
                  run,
                  title: context.t('Change role?'),
                  message: context.t('{name} changes from {from} to {to}.', {
                    'name': user.name,
                    'from': context.t(roleLabel(user.role)),
                    'to': context.t(roleLabel(role)),
                  }),
                  confirm: context.t('Change'),
                  done: context.t('Saved'),
                  write: () async {
                    await _repo(ref)
                        .updateUser(user.id, role: role, teamId: user.teamId);
                    return null;
                  },
                );
              },
      ),
    ),
  );

  Widget _teamPicker(BuildContext context, WidgetRef ref, WriteRunner? run) =>
      ref
          .watch(companyAdminTeamListProvider)
          .when(
            loading: () => const LinearProgressIndicator(),
            error: (error, _) => TextButton(
              onPressed: () => ref.invalidate(companyAdminTeamListProvider),
              child: Text(context.t('Could not load teams. Tap to retry.')),
            ),
            data: (teams) {
              final names = {for (final team in teams) team.id: team.name};
              final current = user.teamId;
              if (current != null) {
                names.putIfAbsent(current, () => user.teamName ?? '#$current');
              }
              return InputDecorator(
                decoration: InputDecoration(
                  labelText: context.t('Primary team'),
                  helperText: context.t(
                    'Membership is managed in Team Management.',
                  ),
                  helperMaxLines: 2,
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int?>(
                    value: current,
                    isExpanded: true,
                    isDense: true,
                    items: [
                      DropdownMenuItem<int?>(child: Text(context.t('No team'))),
                      for (final team in names.entries)
                        DropdownMenuItem<int?>(
                          value: team.key,
                          child: Text(team.value),
                        ),
                    ],
                    onChanged: run == null
                        ? null
                        : (teamId) {
                            if (teamId == current) return;
                            _apply(
                              context,
                              ref,
                              run,
                              title: context.t('Change primary team?'),
                              message: context.t(
                                '{name}: primary team becomes {team}.',
                                {
                                  'name': user.name,
                                  'team': names[teamId] ?? context.t('No team'),
                                },
                              ),
                              confirm: context.t('Change'),
                              done: context.t('Saved'),
                              write: () async {
                                await _repo(ref)
                                    .updateUser(user.id, teamId: teamId);
                                return null;
                              },
                            );
                          },
                  ),
                ),
              );
            },
          );

  List<Widget> _accountActions(
    BuildContext context,
    WidgetRef ref,
    WriteRunner? run,
  ) {
    Widget button(
      String label, {
      required String title,
      required String message,
      required Future<String?> Function() write,
      String? done,
      bool destructive = false,
      bool leave = false,
    }) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 48),
          foregroundColor: destructive ? context.desk.error : null,
        ),
        onPressed: run == null
            ? null
            : () => _apply(
                context,
                ref,
                run,
                title: title,
                message: message,
                confirm: context.t(label),
                write: write,
                done: done,
                destructive: destructive,
                leave: leave,
              ),
        child: Text(context.t(label)),
      ),
    );
    final who = {'name': user.name, 'email': user.email};
    return [
      if (user.status != 'active')
        button(
          'Activate',
          title: context.t('Activate user?'),
          message: context.t('{name} ({email}) can sign in again.', who),
          write: () => _repo(ref).activateUser(user.id),
        ),
      if (user.status != 'pending')
        button(
          'Set to pending',
          title: context.t('Set to pending?'),
          message: context.t('{name} ({email}) waits for approval again.', who),
          write: () async {
            await _repo(ref)
                .setUserStatus(user.id, 'pending', teamId: user.teamId);
            return null;
          },
          done: context.t('Saved'),
          destructive: true,
        ),
      if (user.status != 'disabled')
        button(
          'Disable',
          title: context.t('Disable user?'),
          message: context.t('{name} ({email}) can no longer sign in.', who),
          write: () => _repo(ref).disableUser(user.id),
          destructive: true,
        ),
      button(
        'Delete user',
        title: context.t('Delete user?'),
        message: context.t(
          '{name} ({email}) is deleted. This cannot be undone.',
          who,
        ),
        write: () => _repo(ref).deleteUser(user.id),
        destructive: true,
        leave: true,
      ),
    ];
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return WriteBuilder(
      builder: (context, run) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(user.name, style: Theme.of(context).textTheme.headlineSmall),
          Muted(user.email),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: StatusBadge(label: statusLabel(user.status)),
          ),
          const SizedBox(height: 12),
          InfoRow(context.t('Employee ID'), user.code),
          InfoRow(context.t('Phone'), user.phone ?? '—'),
          InfoRow(context.t('Created'), formatDate(user.createdAt)),
          const SizedBox(height: 16),
          _rolePicker(context, ref, run),
          const SizedBox(height: 16),
          _teamPicker(context, ref, run),
          SectionTitle(context.t('Twilio softphone')),
          _Softphone(user: user),
          const SizedBox(height: 16),
          if (ownAccount)
            Muted(
              context.t(
                'This is your own account. Another admin has to change its role, disable or delete it.',
              ),
            )
          else
            ..._accountActions(context, ref, run),
        ],
      ),
    );
  }
}

class _Softphone extends ConsumerStatefulWidget {
  const _Softphone({required this.user});

  final AdminUserDetail user;

  @override
  ConsumerState<_Softphone> createState() => _SoftphoneState();
}

class _SoftphoneState extends ConsumerState<_Softphone> {
  late final _number = TextEditingController(text: widget.user.twilioNumber);
  late bool _ringMobile = widget.user.ringMobile;

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        controller: _number,
        keyboardType: TextInputType.phone,
        decoration: InputDecoration(
          labelText: context.t('Personal Twilio number'),
          hintText: context.t('optional'),
        ),
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(context.t('Also ring mobile for inbound')),
        value: _ringMobile,
        onChanged: (value) => setState(() => _ringMobile = value),
      ),
      WriteBuilder(
        builder: (context, run) => OutlinedButton(
          style: OutlinedButton.styleFrom(minimumSize: const Size(64, 48)),
          onPressed: run == null
              ? null
              : () => run(
                  () => ref
                      .read(companyAdminRepositoryProvider)
                      .saveSoftphone(
                        widget.user.id,
                        number: _number.text.trim(),
                        ringMobile: _ringMobile,
                        teamId: widget.user.teamId,
                      ),
                  success: 'Saved',
                  onSuccess: () => ref.invalidate(
                    companyAdminUserDetailProvider(widget.user.id),
                  ),
                ),
          child: Text(context.t('Save softphone')),
        ),
      ),
    ],
  );
}
