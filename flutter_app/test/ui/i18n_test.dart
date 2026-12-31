import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/hi.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';

void main() {
  test('Hindi comes from the catalogue and missing keys stay English', () {
    expect(translate('hi', 'Leads'), hi['Leads']);
    expect(
      translate('hi', 'Not in any catalogue 123'),
      'Not in any catalogue 123',
    );
    expect(translate('en', 'Leads'), 'Leads');
    expect(translate('fr', 'Leads'), 'Leads');
    expect(translate('hi', 'Sign Out'), 'साइन आउट');
  });

  test('placeholders are filled in both languages', () {
    expect(translate('en', '{count} members', {'count': 3}), '3 members');
    expect(translate('hi', '{count} members', {'count': 3}), contains('3'));
    expect(
      translate('hi', '{count} members', {'count': 3}),
      isNot(contains('{')),
    );
  });

  testWidgets('context.t follows the app locale', (tester) async {
    Widget app(Locale locale) => MaterialApp(
      locale: locale,
      supportedLocales: supportedLocales,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Builder(builder: (context) => Text(context.t('Leads'))),
    );

    await tester.pumpWidget(app(const Locale('en')));
    expect(find.text('Leads'), findsOneWidget);
    await tester.pumpWidget(app(const Locale('hi')));
    await tester.pumpAndSettle();
    expect(find.text(hi['Leads']!), findsOneWidget);
    // Loading the Hindi delegates registers date data; formats must not change.
    expect(formatDate('2027-01-05'), '5 Jan 2027');
    expect(formatInr(100000), '₹1,00,000');
  });
}
