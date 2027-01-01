import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/features/approvals/presentation/sales_approval_list.dart';

/// The MD's approval queue. Admins reach the same lists from their Approvals.
class SalesApprovalsScreen extends StatelessWidget {
  const SalesApprovalsScreen({super.key, this.tab});

  /// `quotes` or `deals`, from a notification link.
  final String? tab;

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    initialIndex: tab == 'deals' ? 1 : 0,
    child: Scaffold(
      appBar: AppBar(
        title: Text(context.t('Approvals')),
        bottom: TabBar(
          tabs: [
            Tab(text: context.t('Quotes')),
            Tab(text: context.t('Deals')),
          ],
        ),
      ),
      body: const TabBarView(
        children: [
          SalesApprovalList(deals: false),
          SalesApprovalList(deals: true),
        ],
      ),
    ),
  );
}
