import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

final sharerProvider = Provider<Sharer>((ref) => Sharer());

/// The system share sheet. Tests replace it.
class Sharer {
  Future<void> pdf(Uint8List bytes, String filename, Rect? origin) =>
      SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(bytes, mimeType: 'application/pdf')],
          fileNameOverrides: [filename],
          sharePositionOrigin: origin,
        ),
      );

  Future<void> file(
    Uint8List bytes,
    String filename,
    String mimeType,
    Rect? origin,
  ) => SharePlus.instance.share(
    ShareParams(
      files: [XFile.fromData(bytes, mimeType: mimeType)],
      fileNameOverrides: [filename],
      sharePositionOrigin: origin,
    ),
  );

  Future<void> text(String text, Rect? origin) => SharePlus.instance.share(
    ShareParams(text: text, sharePositionOrigin: origin),
  );
}
