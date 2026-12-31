import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:perioxia_crm/data/models/quote.dart';
import 'package:perioxia_crm/data/repositories/quote_repository.dart';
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

/// Fetches the quote's PDF and hands it to the system sheet, anchored on the
/// widget of [context].
Future<void> shareQuotePdf(
  WidgetRef ref,
  BuildContext context,
  Quote quote,
) async {
  final share = ref.read(pdfSharerProvider);
  final box = context.findRenderObject() as RenderBox?;
  final origin = box == null || !box.hasSize
      ? null
      : box.localToGlobal(Offset.zero) & box.size;
  final bytes = await ref.read(quoteRepositoryProvider).pdf(quote.id);
  await share(bytes, '${quote.number}.pdf', origin);
}
