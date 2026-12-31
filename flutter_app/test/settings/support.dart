import 'dart:convert';
import 'dart:io';

import '../admin/harness.dart';

dynamic sample(String name) =>
    jsonDecode(File('test/settings/fixtures/$name.json').readAsStringSync());

/// The captured responses, by the path each was taken from.
Map<String, Object?> get samples => {
  '/api/api-keys': sample('api_keys'),
  '/api/webhooks/endpoints': sample('webhooks'),
  '/api/saml/config': sample('saml'),
  '/api/accounting/connection': sample('accounting'),
  '/api/accounting/items': sample('accounting_items'),
  '/api/einvoice/connection': sample('einvoice'),
  '/api/territories': sample('territories'),
  '/api/admin/teams': sample('admin_teams'),
  '/api/sandbox': sample('sandbox_none'),
  '/api/scoring/rules': sample('scoring_rules'),
  '/api/predictions/models': sample('prediction_models'),
  '/api/predictions/churn': sample('churn'),
  '/api/marketplace/apps': sample('marketplace'),
  '/api/modules': sample('modules'),
  '/api/modules/2/fields': sample('module_fields'),
  '/api/modules/2/records': sample('module_records'),
  '/api/custom-fields': sample('custom_fields'),
  '/api/company/security': sample('company_security'),
  '/api/privacy/retention': sample('retention'),
  '/api/privacy/me': sample('privacy_me'),
};

AdminServer settingsServer() => AdminServer(samples);

/// `METHOD path body` of everything that changed something.
List<String> writes(AdminServer server) => [
  for (final call in server.writes)
    [
      call.method,
      call.path,
      if (call.body != null) jsonEncode(call.body),
    ].join(' '),
];
