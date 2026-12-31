import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/locale_provider.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/storage/preferences.dart';
import 'package:perioxia_crm/core/theme/app_theme.dart';
import 'package:perioxia_crm/core/theme/theme_mode_provider.dart';
import 'package:perioxia_crm/main.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';
import 'package:perioxia_crm/shared/widgets/search_field.dart';

Widget _app(Widget child) => MaterialApp(
  theme: AppTheme.light,
  home: Scaffold(body: child),
);

const _refusal = ApiException(statusCode: 403, message: 'Not your lead');

void main() {
  testWidgets('AsyncView covers loading, error, empty and data', (
    tester,
  ) async {
    var retries = 0;
    Widget view(AsyncValue<List<String>> value) => _app(
      AsyncView<List<String>>(
        value: value,
        onRetry: () => retries++,
        isEmpty: (rows) => rows.isEmpty,
        emptyTitle: 'No leads',
        data: (rows) => Text(rows.first),
      ),
    );

    await tester.pumpWidget(view(const AsyncValue.loading()));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pumpWidget(
      view(const AsyncValue.error(_refusal, StackTrace.empty)),
    );
    expect(find.text('Not your lead'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    expect(retries, 1);
    await tester.pumpWidget(view(const AsyncValue.data([])));
    expect(find.text('No leads'), findsOneWidget);
    await tester.pumpWidget(view(const AsyncValue.data(['Asha'])));
    expect(find.text('Asha'), findsOneWidget);
  });

  testWidgets('WriteButton disables while writing and reports the outcome', (
    tester,
  ) async {
    var fail = true;
    var writes = 0;
    var done = 0;
    await tester.pumpWidget(
      _app(
        WriteButton(
          label: 'Save',
          success: 'Saved',
          onSuccess: () => done++,
          write: () async {
            writes++;
            await Future<void>.delayed(const Duration(seconds: 1));
            if (fail) throw _refusal;
          },
        ),
      ),
    );

    await tester.tap(find.byType(FilledButton));
    await tester.pump();
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).enabled,
      false,
    );
    await tester.tap(find.byType(FilledButton), warnIfMissed: false);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect((writes, done), (1, 0));
    expect(find.text('Not your lead'), findsOneWidget);

    fail = false;
    await tester.pumpAndSettle(const Duration(seconds: 5));
    await tester.tap(find.byType(FilledButton));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(done, 1);
    expect(find.text('Saved'), findsOneWidget);
  });

  testWidgets('a failed write inside a sheet shows above the sheet', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              builder: (_) =>
                  WriteButton(label: 'Save', write: () async => throw _refusal),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Not your lead'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('Save'), findsOneWidget);
  });

  testWidgets('SearchField reports once typing pauses', (tester) async {
    final queries = <String>[];
    await tester.pumpWidget(_app(SearchField(onChanged: queries.add)));
    await tester.enterText(find.byType(TextField), 'as');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(find.byType(TextField), 'asha ');
    await tester.pump(const Duration(milliseconds: 400));
    expect(queries, ['asha']);
    await tester.tap(find.byTooltip('Clear search'));
    expect(queries, ['asha', '']);
  });

  test('both font licences are bundled and registered', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final licences = await fontLicenses().toList();
    expect(licences.expand((licence) => licence.packages), [
      'Source Sans 3',
      'Outfit',
    ]);
    for (final licence in licences) {
      expect(
        licence.paragraphs.map((p) => p.text).join(' '),
        contains('SIL OPEN FONT LICENSE'),
      );
    }
  });

  test('language and theme are remembered on the device', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    FlutterSecureStorage.setMockInitialValues({});
    await Preferences.load();
    final first = ProviderContainer(retry: noRetry);
    addTearDown(first.dispose);
    expect(first.read(localeProvider), const Locale('en'));
    expect(first.read(themeModeProvider), ThemeMode.system);
    await first.read(localeProvider.notifier).select(const Locale('hi'));
    await first.read(themeModeProvider.notifier).select(ThemeMode.dark);

    await Preferences.load();
    final next = ProviderContainer(retry: noRetry);
    addTearDown(next.dispose);
    expect(next.read(localeProvider), const Locale('hi'));
    expect(next.read(themeModeProvider), ThemeMode.dark);
  });
}
