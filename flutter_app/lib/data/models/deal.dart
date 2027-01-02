import 'package:perioxia_crm/data/models/json_num.dart';
import 'package:perioxia_crm/data/repositories/record_tools_repository.dart';

class NextActivity {
  const NextActivity({required this.kind, required this.title, this.at});

  final String kind;
  final String title;
  final String? at;

  factory NextActivity.fromJson(Map<String, dynamic> json) => NextActivity(
    kind: json['kind'] as String? ?? '',
    title: json['title'] as String? ?? '',
    at: json['at'] as String?,
  );
}

class Deal {
  const Deal({
    required this.id,
    required this.title,
    required this.pipelineId,
    required this.stageId,
    this.amount,
    this.stageName,
    this.stageType,
    this.probability,
    this.effectiveProbability,
    this.weightedValue,
    this.expectedClose,
    this.closedAt,
    this.clientId,
    this.assignedToId,
    this.source,
    this.approvalStatus,
    this.createdAt,
    this.missingNextActivity = false,
    this.nextActivity,
    this.customFields = const {},
  });

  final int id;
  final String title;
  final int pipelineId;
  final int stageId;
  final num? amount;
  final String? stageName;
  final String? stageType;
  final int? probability;
  final int? effectiveProbability;
  final num? weightedValue;
  final String? expectedClose;
  final String? closedAt;
  final int? clientId;
  final int? assignedToId;
  final String? source;
  final String? approvalStatus;
  final String? createdAt;
  final bool missingNextActivity;
  final NextActivity? nextActivity;
  final Map<String, String?> customFields;

  bool get approvalPending => approvalStatus == 'pending';
  bool get approvalRejected => approvalStatus == 'rejected';

  factory Deal.fromJson(Map<String, dynamic> json) => Deal(
    id: json['id'] as int,
    title: json['title'] as String? ?? '',
    pipelineId: json['pipeline_id'] as int,
    stageId: json['stage_id'] as int,
    amount: parseNum(json['amount']),
    stageName: json['stage_name'] as String?,
    stageType: json['stage_type'] as String?,
    probability: parseInt(json['probability']),
    effectiveProbability: parseInt(json['effective_probability']),
    weightedValue: parseNum(json['weighted_value']),
    expectedClose: json['expected_close'] as String?,
    closedAt: json['closed_at'] as String?,
    clientId: json['client_id'] as int?,
    assignedToId: json['assigned_to_id'] as int?,
    source: json['source'] as String?,
    approvalStatus: json['approval_status'] as String?,
    createdAt: json['created_at'] as String?,
    customFields: customValues(json['custom_fields']),
    missingNextActivity: json['missing_next_activity'] == true,
    nextActivity: json['next_activity'] == null
        ? null
        : NextActivity.fromJson(json['next_activity'] as Map<String, dynamic>),
  );
}

class Pipeline {
  const Pipeline({
    required this.id,
    required this.name,
    this.isDefault = false,
    this.blueprintEnabled = false,
  });

  final int id;
  final String name;
  final bool isDefault;
  final bool blueprintEnabled;

  factory Pipeline.fromJson(Map<String, dynamic> json) => Pipeline(
    id: json['id'] as int,
    name: json['name'] as String? ?? '',
    isDefault: json['is_default'] == true,
    blueprintEnabled: json['blueprint_enabled'] == true,
  );
}

class DealStage {
  const DealStage({
    required this.id,
    required this.name,
    this.type = 'open',
    this.isActive = true,
  });

  final int id;
  final String name;
  final String type;
  final bool isActive;

  factory DealStage.fromJson(Map<String, dynamic> json) => DealStage(
    id: json['id'] as int,
    name: json['name'] as String? ?? '',
    type: json['stage_type'] as String? ?? 'open',
    isActive: json['is_active'] != false,
  );
}

class BoardStage {
  const BoardStage({
    required this.id,
    required this.name,
    required this.deals,
    this.total,
    this.weighted,
    this.requiredFields = const [],
  });

  final int id;
  final String name;
  final List<Deal> deals;
  final num? total;
  final num? weighted;
  final List<String> requiredFields;

  factory BoardStage.fromJson(Map<String, dynamic> json) => BoardStage(
    id: json['stage_id'] as int,
    name: json['name'] as String? ?? '',
    total: parseNum(json['stage_total']),
    weighted: parseNum(json['weighted_value']),
    requiredFields: [
      for (final field in json['required_fields'] as List) field as String,
    ],
    deals: [
      for (final row in json['deals'] as List? ?? const [])
        Deal.fromJson(row as Map<String, dynamic>),
    ],
  );
}

class DealBoard {
  const DealBoard({
    required this.pipelineId,
    required this.stages,
    this.openForecast,
    this.wonValue,
  });

  final int pipelineId;
  final List<BoardStage> stages;
  final num? openForecast;
  final num? wonValue;

  factory DealBoard.fromJson(Map<String, dynamic> json) => DealBoard(
    pipelineId: json['pipeline_id'] as int,
    openForecast: parseNum(json['open_forecast']),
    wonValue: parseNum(json['won_value']),
    stages: [
      for (final row in json['stages'] as List? ?? const [])
        BoardStage.fromJson(row as Map<String, dynamic>),
    ],
  );
}

class ScoreRule {
  const ScoreRule({
    required this.field,
    required this.operator,
    required this.points,
    this.value,
  });

  final String field;
  final String operator;
  final String? value;
  final int points;
}

class DealScore {
  const DealScore({
    required this.score,
    required this.hasRules,
    required this.matched,
  });

  final int score;
  final bool hasRules;
  final List<ScoreRule> matched;

  factory DealScore.fromJson(Map<String, dynamic> json) {
    final breakdown = (json['breakdown'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    return DealScore(
      score: parseInt(json['score']) ?? 0,
      hasRules: breakdown.isNotEmpty,
      matched: [
        for (final row in breakdown)
          if (row['matched'] == true)
            ScoreRule(
              field: '${row['field']}',
              operator: '${row['operator']}',
              value: row['value']?.toString(),
              points: parseInt(row['points']) ?? 0,
            ),
      ],
    );
  }
}

class PredictionFactor {
  const PredictionFactor({
    required this.feature,
    required this.value,
    required this.contribution,
  });

  final String feature;
  final String value;
  final num contribution;
}

class DealPrediction {
  const DealPrediction({
    required this.probability,
    required this.isBaseline,
    required this.factors,
  });

  final num probability;
  final bool isBaseline;
  final List<PredictionFactor> factors;

  factory DealPrediction.fromJson(Map<String, dynamic> json) => DealPrediction(
    probability: parseNum(json['probability']) ?? 0,
    isBaseline: json['model'] == 'fallback',
    factors: [
      for (final row
          in (json['factors'] as List? ?? const [])
              .cast<Map<String, dynamic>>())
        PredictionFactor(
          feature: '${row['feature']}',
          value: '${row['value']}',
          contribution: parseNum(row['contribution']) ?? 0,
        ),
    ],
  );
}

class ActivityItem {
  const ActivityItem({
    required this.kind,
    required this.title,
    this.body,
    this.occurredAt,
  });

  final String kind;
  final String title;
  final String? body;
  final String? occurredAt;

  factory ActivityItem.fromJson(Map<String, dynamic> json) => ActivityItem(
    kind: json['kind'] as String? ?? '',
    title: json['title'] as String? ?? '',
    body: json['body'] as String?,
    occurredAt: json['occurred_at'] as String?,
  );
}

/// A client as the pickers and detail rows need it.
class ClientRef {
  const ClientRef({required this.id, required this.name, this.company});

  final int id;
  final String name;
  final String? company;

  factory ClientRef.fromJson(Map<String, dynamic> json) => ClientRef(
    id: json['id'] as int,
    name: json['name'] as String? ?? '',
    company: json['company'] as String?,
  );
}

class ProductRef {
  const ProductRef({
    required this.id,
    required this.name,
    this.sku,
    this.unitPrice,
  });

  final int id;
  final String name;
  final String? sku;
  final num? unitPrice;

  factory ProductRef.fromJson(Map<String, dynamic> json) => ProductRef(
    id: json['id'] as int,
    name: json['name'] as String? ?? '',
    sku: json['sku'] as String?,
    unitPrice: parseNum(json['unit_price']),
  );
}
