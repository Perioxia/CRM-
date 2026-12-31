import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/admin_company.dart';
import 'package:perioxia_crm/data/repositories/company_admin_repository.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/company_admin/providers/company_admin_providers.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';
import 'package:perioxia_crm/shared/widgets/search_field.dart';
import 'package:perioxia_crm/shared/widgets/status_badge.dart';

class AdminUsersScreen extends ConsumerStatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  ConsumerState<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends ConsumerState<AdminUsersScreen>
    with SingleTickerProviderStateMixin {
  late final _tabs = TabController(length: 2, vsync: this);
  String _search = '';
  String? _status;
  String? _role;
  String? _team;

  late final _users = PagedListController<AdminUser>((skip, limit) {
    final repo = ref.read(companyAdminRepositoryProvider);
    Future<PageResult<AdminUser>> page(int skip, int limit) =>
        repo.users(skip: skip, limit: limit, status: _status, role: _role);
    if (_search.isEmpty && _team == null) return page(skip, limit);
    // The server cannot search by employee code or filter by team.
    final needle = _search.toLowerCase();
    return everyMatch(
      page,
      (user) =>
          (_team == null || user.team == _team) &&
          (needle.isEmpty ||
              user.name.toLowerCase().contains(needle) ||
              user.email.toLowerCase().contains(needle) ||
              user.code.toLowerCase().contains(needle)),
    );
  });
  late final _invites = PagedListController<Invite>(
    (skip, limit) => ref
        .read(companyAdminRepositoryProvider)
        .invites(skip: skip, limit: limit),
  );

  @override
  void dispose() {
    _tabs.dispose();
    _users.dispose();
    _invites.dispose();
    super.dispose();
  }

  void _filter(VoidCallback change) {
    setState(change);
    _users.reload();
  }

  Future<void> _open(int id) async {
    await context.push('/admin-users/$id');
    if (mounted) await _users.refresh();
  }

  Future<void> _invite() async {
    final emailSent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _InviteSheet(),
    );
    if (emailSent == null || !mounted) return;
    showNote(
      context,
      context.t(
        emailSent
            ? 'Invite sent'
            : 'Invite saved, but the email could not be sent.',
      ),
    );
    _tabs.animateTo(1);
    if (_invites.started) await _invites.refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t('Staff')),
        actions: [
          IconButton(
            tooltip: context.t('Invite member'),
            icon: const Icon(Icons.person_add_outlined),
            onPressed: _invite,
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          tabs: [
            Tab(text: context.t('Staff')),
            Tab(text: context.t('Invites')),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [_staff(context), _inviteList(context)],
      ),
    );
  }

  Widget _picker({
    required String label,
    required String? value,
    required Map<String?, String> options,
    required ValueChanged<String?> onChanged,
  }) => Expanded(
    child: DropdownButtonFormField<String?>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: context.t(label), isDense: true),
      items: [
        for (final option in options.entries)
          DropdownMenuItem(
            value: option.key,
            child: Text(
              context.t(option.value),
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: onChanged,
    ),
  );

  Widget _teamFilter() => ref
      .watch(companyAdminTeamListProvider)
      .when(
        loading: () => const LinearProgressIndicator(),
        error: (error, _) => TextButton(
          onPressed: () => ref.invalidate(companyAdminTeamListProvider),
          child: Text(context.t('Could not load teams. Tap to retry.')),
        ),
        data: (teams) => Row(
          children: [
            _picker(
              label: 'Team',
              value: _team,
              options: {
                null: 'All',
                for (final team in teams) team.name: team.name,
              },
              onChanged: (value) => _filter(() => _team = value),
            ),
          ],
        ),
      );

  Widget _staff(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Column(
          children: [
            SearchField(
              hint: 'Search by name, email or ID',
              initialValue: _search,
              onChanged: (value) => _filter(() => _search = value),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _picker(
                  label: 'Status',
                  value: _status,
                  options: const {
                    null: 'All',
                    'active': 'Active',
                    'pending': 'Pending',
                    'disabled': 'Disabled',
                  },
                  onChanged: (value) => _filter(() => _status = value),
                ),
                const SizedBox(width: 8),
                _picker(
                  label: 'Role',
                  value: _role,
                  options: {
                    null: 'All',
                    for (final role in tenantRoles) role: roleLabel(role),
                  },
                  onChanged: (value) => _filter(() => _role = value),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _teamFilter(),
          ],
        ),
      ),
      Expanded(
        child: PagedListView<AdminUser>(
          controller: _users,
          emptyTitle: 'No users found',
          emptyIcon: Icons.people_outline,
          itemBuilder: (context, user) => AdminCard(
            onTap: () => _open(user.id),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: context.desk.accentSubtle,
                  foregroundColor: context.desk.accent,
                  child: Text(initialOf(user.name)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Muted(user.email),
                      Muted(
                        [
                          context.t(roleLabel(user.role)),
                          ?user.team,
                          user.code,
                        ].join(' · '),
                      ),
                      if (user.phone case final phone?) Muted(phone),
                      Muted(
                        context.t('Joined {date} · Last active {active}', {
                          'date': formatDate(user.joinedAt),
                          'active': user.lastActive == null
                              ? '—'
                              : formatDateTime(user.lastActive),
                        }),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                StatusBadge(label: statusLabel(user.status)),
              ],
            ),
          ),
        ),
      ),
    ],
  );

  Widget _inviteList(BuildContext context) => PagedListView<Invite>(
    controller: _invites,
    emptyTitle: 'No invites yet',
    emptyIcon: Icons.mail_outline,
    itemBuilder: (context, invite) => AdminCard(
      key: ValueKey(invite.id),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                invite.name,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              StatusBadge(label: statusLabel(invite.status)),
            ],
          ),
          Muted(invite.email),
          Muted(
            [
              context.t(roleLabel(invite.role)),
              ?invite.teamName,
              context.t('Expires {date}', {
                'date': formatDate(invite.expiresAt),
              }),
            ].join(' · '),
          ),
          if (invite.status != 'accepted') _inviteActions(context, invite),
        ],
      ),
    ),
  );

  Widget _inviteActions(BuildContext context, Invite invite) => WriteBuilder(
    builder: (context, run) => Wrap(
      spacing: 8,
      children: [
        TextButton(
          onPressed: run == null
              ? null
              : () async {
                  final sent = context.t('Invite sent');
                  final failed = context.t(
                    'Invite saved, but the email could not be sent.',
                  );
                  var emailSent = false;
                  await run(
                    () async => emailSent = await ref
                        .read(companyAdminRepositoryProvider)
                        .resendInvite(invite.id),
                    onSuccess: () {
                      showNote(context, emailSent ? sent : failed);
                      _invites.refresh();
                    },
                  );
                },
          child: Text(context.t('Resend')),
        ),
        if (invite.status != 'cancelled')
          TextButton(
            style: TextButton.styleFrom(foregroundColor: context.desk.error),
            onPressed: run == null
                ? null
                : () async {
                    final ok = await confirmAction(
                      context,
                      title: context.t('Cancel invite?'),
                      message: context.t(
                        'The invite for {name} ({email}) stops working.',
                        {'name': invite.name, 'email': invite.email},
                      ),
                      confirm: context.t('Cancel invite'),
                      destructive: true,
                    );
                    if (!ok || !context.mounted) return;
                    await run(
                      () => ref
                          .read(companyAdminRepositoryProvider)
                          .cancelInvite(invite.id),
                      success: 'Invite cancelled',
                      onSuccess: _invites.refresh,
                    );
                  },
            child: Text(context.t('Cancel invite')),
          ),
      ],
    ),
  );
}

class _InviteSheet extends ConsumerStatefulWidget {
  const _InviteSheet();

  @override
  ConsumerState<_InviteSheet> createState() => _InviteSheetState();
}

class _InviteSheetState extends ConsumerState<_InviteSheet> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  String _role = 'sales';
  int? _teamId;

  bool get _takesTeam => _role == 'sales' || _role == 'manager';

  @override
  void dispose() {
    _email.dispose();
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    TextInputType? keyboard,
    bool email = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: controller,
      keyboardType: keyboard,
      decoration: InputDecoration(labelText: context.t(label)),
      validator: (value) {
        final text = value?.trim() ?? '';
        if (text.isEmpty) return context.t('Required');
        if (email && !text.contains('@')) {
          return context.t('Enter a valid email');
        }
        return null;
      },
    ),
  );

  Widget _teamField() => ref
      .watch(companyAdminTeamListProvider)
      .when(
        loading: () => const LinearProgressIndicator(),
        error: (error, _) => TextButton(
          onPressed: () => ref.invalidate(companyAdminTeamListProvider),
          child: Text(context.t('Could not load teams. Tap to retry.')),
        ),
        data: (teams) => DropdownButtonFormField<int?>(
          initialValue: _teamId,
          isExpanded: true,
          decoration: InputDecoration(labelText: context.t('Team')),
          items: [
            DropdownMenuItem<int?>(child: Text(context.t('No team'))),
            for (final team in teams)
              DropdownMenuItem<int?>(value: team.id, child: Text(team.name)),
          ],
          onChanged: (value) => _teamId = value,
        ),
      );

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        MediaQuery.viewInsetsOf(context).bottom + 16,
      ),
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.t('Invite member'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            _field(
              _email,
              'Email',
              keyboard: TextInputType.emailAddress,
              email: true,
            ),
            _field(_name, 'Full name'),
            _field(_phone, 'Phone', keyboard: TextInputType.phone),
            DropdownButtonFormField<String>(
              initialValue: _role,
              isExpanded: true,
              decoration: InputDecoration(labelText: context.t('Role')),
              items: [
                for (final role in tenantRoles)
                  DropdownMenuItem(
                    value: role,
                    child: Text(context.t(roleLabel(role))),
                  ),
              ],
              onChanged: (value) => setState(() => _role = value!),
            ),
            const SizedBox(height: 12),
            if (_takesTeam) _teamField(),
            const SizedBox(height: 16),
            WriteBuilder(
              builder: (context, run) {
                var emailSent = false;
                return FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(64, 48),
                  ),
                  onPressed: run == null
                      ? null
                      : () {
                          if (!_form.currentState!.validate()) return;
                          run(
                            () async => emailSent = await ref
                                .read(companyAdminRepositoryProvider)
                                .createInvite(
                                  email: _email.text.trim(),
                                  name: _name.text.trim(),
                                  phone: _phone.text.trim(),
                                  role: _role,
                                  teamId: _takesTeam ? _teamId : null,
                                ),
                            onSuccess: () => Navigator.pop(context, emailSent),
                          );
                        },
                  child: Text(context.t('Send invite')),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
