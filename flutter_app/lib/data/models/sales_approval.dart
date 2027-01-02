import 'package:perioxia_crm/data/models/json_num.dart';

/// A quote or deal waiting for an MD or admin decision.
class SalesApproval {
  const SalesApproval({
    required this.id,
    required this.title,
    required this.amount,
    this.clientName,
    this.project,
    this.dealId,
  });

  factory SalesApproval.quote(Map<String, dynamic> json) => SalesApproval(
    id: json['id'] as int,
    title: json['quote_number'] as String,
    amount: parseNum(json['total']),
    clientName: json['client_name'] as String?,
    project: json['project'] as String?,
    dealId: json['deal_id'] as int?,
  );

  factory SalesApproval.deal(Map<String, dynamic> json) => SalesApproval(
    id: json['id'] as int,
    title: json['title'] as String,
    amount: parseNum(json['amount']),
    clientName: json['client_name'] as String?,
    dealId: json['id'] as int,
  );

  final int id;

  /// The quote number or the deal title.
  final String title;
  final num? amount;
  final String? clientName;
  final String? project;
  final int? dealId;
}

typedef PendingApprovals = ({
  List<SalesApproval> quotes,
  List<SalesApproval> deals,
});
