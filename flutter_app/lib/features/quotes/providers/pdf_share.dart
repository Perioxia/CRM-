import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Hands a PDF to the system sheet, where it can be opened or sent. [origin]
/// anchors the sheet on tablets.
typedef PdfSharer = Future<void> Function(
  Uint8List bytes,
  String name,
  Rect? origin,
);

final pdfSharerProvider = Provider<PdfSharer>(
  (ref) => (bytes, name, origin) async {
    final directory = await getTemporaryDirectory();
    final safeName = name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final file = File('${directory.path}/$safeName');
    await file.writeAsBytes(bytes, flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'application/pdf')],
        sharePositionOrigin: origin,
      ),
    );
  },
);
