import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/data/models/sales_approval.dart';
import 'package:perioxia_crm/data/repositories/sales_approval_repository.dart';
import 'package:perioxia_crm/features/deals/providers/pipeline_revision.dart';

final pendingApprovalsProvider = FutureProvider.autoDispose<PendingApprovals>((
  ref,
) {
  ref.refreshOnPipelineWrite();
  return ref.watch(salesApprovalRepositoryProvider).pending();
});
