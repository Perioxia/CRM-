import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/hi.dart';
import 'package:perioxia_crm/core/i18n/hi_admin.dart';
import 'package:perioxia_crm/core/i18n/hi_catalog.dart';
import 'package:perioxia_crm/core/i18n/hi_common.dart';
import 'package:perioxia_crm/core/i18n/hi_inbox.dart';
import 'package:perioxia_crm/core/i18n/hi_pipeline.dart';
import 'package:perioxia_crm/core/i18n/hi_sales.dart';
import 'package:perioxia_crm/core/i18n/hi_web_crm.dart';
import 'package:perioxia_crm/core/i18n/hi_web_commerce.dart';
import 'package:perioxia_crm/core/i18n/hi_web_insights.dart';
import 'package:perioxia_crm/core/i18n/hi_web_outreach.dart';
import 'package:perioxia_crm/core/i18n/hi_web_settings.dart';
import 'package:perioxia_crm/core/i18n/hi_web_public.dart';

const supportedLocales = [Locale('en'), Locale('hi')];

// The web catalogue is last so that an area file cannot override its wording.
final _hiCatalog = <String, String>{
  ...hiCommon,
  ...hiSales,
  ...hiPipeline,
  ...hiCatalog,
  ...hiInbox,
  ...hiAdmin,
  ...hiWebCrm,
  ...hiWebCommerce,
  ...hiWebInsights,
  ...hiWebOutreach,
  ...hiWebSettings,
  ...hiWebPublic,
  ...hi,
};

/// Message ids are the English source; a missing key falls back to it.
/// `{name}` placeholders are filled from [args].
String translate(
  String languageCode,
  String source, [
  Map<String, Object?> args = const {},
]) {
  var text = languageCode == 'hi' ? _hiCatalog[source] ?? source : source;
  for (final entry in args.entries) {
    text = text.replaceAll('{${entry.key}}', '${entry.value}');
  }
  return text;
}

extension I18nContext on BuildContext {
  String t(String source, [Map<String, Object?> args = const {}]) => translate(
    Localizations.maybeLocaleOf(this)?.languageCode ?? 'en',
    source,
    args,
  );
}
