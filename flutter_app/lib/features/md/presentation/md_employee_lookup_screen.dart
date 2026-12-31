import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/admin_md.dart';
import 'package:perioxia_crm/data/repositories/md_repository.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';
import 'package:perioxia_crm/shared/widgets/search_field.dart';

class MdEmployeeLookupScreen extends ConsumerStatefulWidget {
  const MdEmployeeLookupScreen({super.key});

  @override
  ConsumerState<MdEmployeeLookupScreen> createState() =>
      _MdEmployeeLookupScreenState();
}

class _MdEmployeeLookupScreenState
    extends ConsumerState<MdEmployeeLookupScreen> {
  String _search = '';
  late final _people = PagedListController<MdEmployee>(_fetch);

  /// `BGP003` or `003` is an employee ID, which the server cannot match.
  Future<PageResult<MdEmployee>> _fetch(int skip, int limit) async {
    final repository = ref.read(mdRepositoryProvider);
    if (!RegExp(r'^[A-Za-z]{0,6} ?\d+$').hasMatch(_search)) {
      return repository.employees(skip: skip, limit: limit, search: _search);
    }
    final found = await repository.employeesByCode(_search);
    return (items: found, total: found.length);
  }

  @override
  void dispose() {
    _people.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Employee Lookup'))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: SearchField(
              hint: 'Name, email or employee ID',
              onChanged: (value) {
                _search = value;
                _people.reload();
              },
            ),
          ),
          Expanded(
            child: PagedListView<MdEmployee>(
              controller: _people,
              emptyTitle: 'No users found',
              emptyIcon: Icons.badge_outlined,
              itemBuilder: (context, person) => AdminCard(
                onTap: () => context.push('/employee-lookup/${person.id}'),
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: context.desk.accentSubtle,
                      foregroundColor: context.desk.accent,
                      child: Text(initialOf(person.name)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            person.name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Muted(person.email),
                          Muted(
                            [
                              context.t(roleLabel(person.role)),
                              ?person.team,
                              person.code,
                            ].join(' · '),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
