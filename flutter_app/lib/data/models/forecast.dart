import 'package:perioxia_crm/data/models/json_num.dart';

class ForecastRow {
  const ForecastRow({
    required this.userId,
    required this.fullName,
    this.email,
    this.quota,
    this.closedWon,
    this.openWeighted,
    this.closedRatio,
    this.pipelineRatio,
  });

  final int userId;
  final String fullName;
  final String? email;
  final num? quota;
  final num? closedWon;
  final num? openWeighted;

  /// Share of the quota, 1.0 being all of it. Null when there is no quota.
  final num? closedRatio;
  final num? pipelineRatio;

  factory ForecastRow.fromJson(Map<String, dynamic> json) => ForecastRow(
    userId: json['user_id'] as int,
    fullName: json['full_name'] as String? ?? '',
    email: json['email'] as String?,
    quota: parseNum(json['quota']),
    closedWon: parseNum(json['closed_won']),
    openWeighted: parseNum(json['open_weighted']),
    closedRatio: parseNum(json['closed_pct']),
    pipelineRatio: parseNum(json['pipeline_pct']),
  );
}
