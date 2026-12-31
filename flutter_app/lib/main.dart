import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/app.dart';
import 'package:perioxia_crm/core/storage/preferences.dart';

/// Riverpod retries failed providers by default; errors must show at once.
Duration? noRetry(int retryCount, Object error) => null;

Stream<LicenseEntry> fontLicenses() async* {
  for (final (family, file) in const [
    ('Source Sans 3', 'assets/fonts/OFL-SourceSans3.txt'),
    ('Outfit', 'assets/fonts/OFL-Outfit.txt'),
  ]) {
    yield LicenseEntryWithLineBreaks([
      family,
    ], await rootBundle.loadString(file));
  }
}

Stream<LicenseEntry> softphoneLicense() async* {
  yield LicenseEntryWithLineBreaks(
    ['Twilio Voice SDK'],
    await rootBundle.loadString('assets/softphone/LICENSE-twilio-voice-sdk.md'),
  );
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(fontLicenses);
  LicenseRegistry.addLicense(softphoneLicense);
  try {
    await Preferences.load();
  } catch (error, stack) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'preferences',
      ),
    );
  }
  runApp(const ProviderScope(retry: noRetry, child: PerioxiaCRM()));
}
