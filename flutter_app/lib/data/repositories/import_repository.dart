import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/data/models/sales_json.dart';

const _imports = '/api/import';

class ImportRow {
  const ImportRow({required this.status, required this.values, this.reason});

  /// `new`, `duplicate` or `invalid`.
  final String status;
  final Map<String, String> values;
  final String? reason;

  factory ImportRow.fromJson(Map<String, dynamic> json) => ImportRow(
    status: json['status'] as String,
    reason: json['reason'] as String?,
    values: {
      for (final entry in (json['values'] as Map<String, dynamic>).entries)
        if (entry.value != null && '${entry.value}'.isNotEmpty)
          entry.key: '${entry.value}',
    },
  );
}

class ImportPreview {
  const ImportPreview({
    required this.headers,
    required this.suggested,
    required this.rows,
    required this.newCount,
    required this.duplicateCount,
    required this.invalidCount,
  });

  final List<String> headers;

  /// Field to column, as the server guessed it.
  final Map<String, String> suggested;
  final List<ImportRow> rows;
  final int newCount;
  final int duplicateCount;
  final int invalidCount;

  factory ImportPreview.fromJson(Map<String, dynamic> json) {
    final counts = json['counts'] as Map<String, dynamic>;
    return ImportPreview(
      headers: [for (final header in json['headers'] as List) header as String],
      suggested: (json['suggested_mapping'] as Map<String, dynamic>).map(
        (field, column) => MapEntry(field, column as String),
      ),
      rows: jsonRows(json['rows'], ImportRow.fromJson),
      newCount: counts['new'] as int,
      duplicateCount: counts['duplicate'] as int,
      invalidCount: counts['invalid'] as int,
    );
  }
}

/// The newest import this person may undo.
class ImportBatch {
  const ImportBatch({required this.entityType, required this.itemCount});

  /// `lead`, `client` or `deal`.
  final String entityType;
  final int itemCount;

  factory ImportBatch.fromJson(Map<String, dynamic> json) => ImportBatch(
    entityType: json['entity_type'] as String,
    itemCount: json['item_count'] as int,
  );
}

class ImportRepository {
  ImportRepository(this._api);

  final ApiClient _api;

  /// [entity] is `leads`, `clients` or `deals`.
  Future<Response<dynamic>> _send(
    String entity,
    String step,
    String name,
    Uint8List bytes,
    Map<String, Object>? mapping,
  ) => _api.post<dynamic>(
    '$_imports/$entity/$step',
    data: FormData.fromMap({
      'file': MultipartFile.fromBytes(bytes, filename: name),
      if (mapping != null) 'mapping': jsonEncode(mapping),
    }),
    options: Options(
      sendTimeout: const Duration(seconds: 90),
      receiveTimeout: const Duration(seconds: 90),
    ),
  );

  Future<ImportPreview> preview(
    String entity,
    String name,
    Uint8List bytes, {
    Map<String, Object>? mapping,
  }) async {
    final response = await _send(entity, 'preview', name, bytes, mapping);
    return ImportPreview.fromJson(jsonObject(response.data));
  }

  /// Returns how many rows were created.
  Future<int> commit(
    String entity,
    String name,
    Uint8List bytes,
    Map<String, Object> mapping,
  ) async {
    final response = await _send(entity, 'commit', name, bytes, mapping);
    return jsonObject(response.data)['created'] as int;
  }

  Future<ImportBatch?> last() async {
    final response = await _api.get('$_imports/last');
    final body = jsonObject(response.data);
    if (!body.containsKey('batch')) {
      throw const FormatException('batch is missing');
    }
    final batch = body['batch'] as Map<String, dynamic>?;
    return batch == null ? null : ImportBatch.fromJson(batch);
  }

  /// Removes the records of the last import that nothing else uses yet.
  Future<({int removed, int skipped})> undo() async {
    final response = await _api.post('$_imports/undo');
    final body = jsonObject(response.data);
    return (removed: body['removed'] as int, skipped: body['skipped'] as int);
  }
}

final importRepositoryProvider = Provider<ImportRepository>(
  (ref) => ImportRepository(ref.watch(apiClientProvider)),
);

final lastImportProvider = FutureProvider.autoDispose<ImportBatch?>(
  (ref) => ref.watch(importRepositoryProvider).last(),
);
