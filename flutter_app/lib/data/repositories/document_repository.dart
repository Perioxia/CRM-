import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/constants/api_endpoints.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/data/models/sales_json.dart';

/// The file types the server accepts.
const documentExtensions = [
  'pdf',
  'png',
  'jpg',
  'jpeg',
  'webp',
  'txt',
  'csv',
  'doc',
  'docx',
  'xls',
  'xlsx',
  'ppt',
  'pptx',
];

const maxDocumentBytes = 10 * 1024 * 1024;

class CrmDocument {
  const CrmDocument({
    required this.id,
    required this.filename,
    this.uploadedById,
    this.uploadedByName,
    this.createdAt,
  });

  final int id;
  final String filename;
  final int? uploadedById;
  final String? uploadedByName;
  final DateTime? createdAt;

  factory CrmDocument.fromJson(Map<String, dynamic> json) => CrmDocument(
    id: json['id'] as int,
    filename: json['filename'] as String,
    uploadedById: json['uploaded_by_id'] as int?,
    uploadedByName: json['uploaded_by_name'] as String?,
    createdAt: parseApiDate(json['created_at']),
  );
}

/// A lead or client: `('lead', 4)`.
typedef DocumentOwner = ({String type, int id});

class DocumentRepository {
  DocumentRepository(this._api);

  final ApiClient _api;

  Future<List<CrmDocument>> list(DocumentOwner owner) async {
    final response = await _api.get(
      '${ApiEndpoints.documents}/${owner.type}/${owner.id}',
    );
    return jsonRows(response.data, CrmDocument.fromJson);
  }

  Future<void> upload(DocumentOwner owner, String name, Uint8List bytes) =>
      _api.post(
        '${ApiEndpoints.documents}/upload',
        data: FormData.fromMap({
          'file': MultipartFile.fromBytes(bytes, filename: name),
          '${owner.type}_id': owner.id,
        }),
        options: Options(
          sendTimeout: const Duration(seconds: 90),
          receiveTimeout: const Duration(seconds: 90),
        ),
      );

  Future<Uint8List> download(int id) async {
    try {
      final response = await _api.dio.get<List<int>>(
        '${ApiEndpoints.documents}/download/$id',
        options: Options(
          responseType: ResponseType.bytes,
          receiveTimeout: const Duration(seconds: 90),
        ),
      );
      return Uint8List.fromList(response.data!);
    } on DioException catch (error) {
      // A refused download carries the server's message as bytes.
      final response = error.response;
      final data = response?.data;
      if (response == null || data is! List<int>) rethrow;
      final text = utf8.decode(data, allowMalformed: true);
      if (!text.startsWith('{')) rethrow;
      response.data = jsonDecode(text);
      throw ApiException.fromDioError(error);
    }
  }

  Future<void> delete(int id) => _api.delete('${ApiEndpoints.documents}/$id');
}

final documentRepositoryProvider = Provider<DocumentRepository>(
  (ref) => DocumentRepository(ref.watch(apiClientProvider)),
);

final documentsProvider = FutureProvider.autoDispose
    .family<List<CrmDocument>, DocumentOwner>(
      (ref, owner) => ref.watch(documentRepositoryProvider).list(owner),
    );
