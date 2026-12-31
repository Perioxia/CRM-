import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:perioxia_crm/data/models/insights.dart';
import 'package:share_plus/share_plus.dart';

/// Hands a CSV to the system sheet, where it can be saved, opened or sent.
/// [origin] anchors the sheet on tablets. Tests replace it.
typedef CsvSharer = Future<void> Function(CsvFile file, Rect? origin);

final csvSharerProvider = Provider<CsvSharer>(
  (ref) => (csv, origin) async {
    final directory = await getTemporaryDirectory();
    final safeName = csv.name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final file = File('${directory.path}/$safeName');
    await file.writeAsBytes(csv.bytes, flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'text/csv')],
        sharePositionOrigin: origin,
      ),
    );
  },
);

/// Where a share sheet should point: the widget that asked for it.
Rect? shareOrigin(BuildContext context) {
  final box = context.findRenderObject();
  return box is RenderBox && box.hasSize
      ? box.localToGlobal(Offset.zero) & box.size
      : null;
}
