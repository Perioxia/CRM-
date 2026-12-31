import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/features/md/presentation/md_monitoring_tab.dart';
import 'package:perioxia_crm/features/md/presentation/md_sales_tab.dart';

/// The web's `/md/sales` and `/md/monitoring`.
class MdPerformanceScreen extends ConsumerWidget {
  const MdPerformanceScreen({super.key, this.tab});

  /// `monitoring` opens the second tab.
  final String? tab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 2,
      initialIndex: tab == 'monitoring' ? 1 : 0,
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.t('Performance')),
          bottom: TabBar(
            tabs: [
              Tab(text: context.t('Sales')),
              Tab(text: context.t('Monitoring')),
            ],
          ),
        ),
        body: const TabBarView(children: [MdSalesTab(), MdMonitoringTab()]),
      ),
    );
  }
}
