import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_riverpod/misc.dart';
import 'package:perioxia_crm/features/documents/files.dart';

import '../sales/harness.dart';

Map<String, dynamic> _read(String name) =>
    jsonDecode(File('test/crm/fixtures/$name.json').readAsStringSync())
        as Map<String, dynamic>;

/// A body captured from the live backend.
Map<String, dynamic> live(String name) => _read(name);

List<dynamic> liveList(String name) =>
    jsonDecode(File('test/crm/fixtures/$name.json').readAsStringSync())
        as List<dynamic>;

/// Stands in for the file picker and the share sheet.
class Phone implements FileSharer {
  Phone({this.pick, this.content = 'Name\nAsha\n'});

  /// Name of the file the person chooses; null cancels.
  String? pick;
  String content;
  final files = <String, Uint8List>{};
  final texts = <String>[];

  @override
  Future<void> file(Uint8List bytes, String name, Rect? origin) async =>
      files[name] = bytes;

  @override
  Future<void> text(String text, Rect? origin) async => texts.add(text);

  List<Override> get overrides => [
    fileSharerProvider.overrideWithValue(this),
    uploadPickerProvider.overrideWithValue((_) async {
      final name = pick;
      if (name == null) return null;
      final bytes = utf8.encode(content);
      return PickedUpload(
        name: name,
        size: bytes.length,
        read: () async => bytes,
      );
    }),
  ];
}

/// The sales server with the answers these screens also ask for.
SalesServer crmServer() {
  final server = salesServer();
  server
    ..get('/api/documents/lead/2', liveList('documents'))
    ..get('/api/documents/client/1', <Object>[])
    ..get('/api/cases', live('cases'))
    ..get('/api/cases/form', live('case_form'))
    ..get('/api/lead-forms', live('lead_form'));
  return server;
}
