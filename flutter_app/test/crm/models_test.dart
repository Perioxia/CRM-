import 'package:flutter_test/flutter_test.dart';
import 'package:perioxia_crm/data/models/deal.dart';
import 'package:perioxia_crm/data/models/lead.dart';
import 'package:perioxia_crm/data/repositories/case_repository.dart';
import 'package:perioxia_crm/data/repositories/deal_repository.dart';
import 'package:perioxia_crm/data/repositories/document_repository.dart';
import 'package:perioxia_crm/data/repositories/import_repository.dart';
import 'package:perioxia_crm/data/repositories/record_tools_repository.dart';

import '../sales/fixtures.dart';
import 'support.dart';

void main() {
  test('live bodies parse', () {
    final preview = ImportPreview.fromJson(live('import_preview'));
    expect(preview.headers, ['Name', 'Email', 'Phone', 'Extra']);
    expect(preview.newCount, 1);
    expect(preview.invalidCount, 1);
    expect(preview.rows.last.reason, 'missing name');
    expect(preview.rows.first.values.containsKey('company'), isFalse);

    final batch = ImportBatch.fromJson(
      live('import_last')['batch'] as Map<String, dynamic>,
    );
    expect(batch.entityType, 'lead');

    final document = CrmDocument.fromJson(
      liveList('documents').first as Map<String, dynamic>,
    );
    expect(document.filename, 'crm.txt');

    final case_ = SupportCase.fromJson(
      (live('cases')['items'] as List).first as Map<String, dynamic>,
    );
    expect(case_.status, 'pending');
    expect(CaseForm.fromJson(live('case_form')).publicPath, startsWith('/c/'));

    final form = LeadForm.fromJson(live('lead_form'));
    expect(form.teams.single.name, 'QA Alpha');

    final field = CustomFieldDef.fromJson(
      (live('custom_fields')['items'] as List).first as Map<String, dynamic>,
    );
    expect(field.type, 'number');
    expect(field.options, isEmpty);

    final view = SavedView.fromJson(
      (live('saved_filters')['items'] as List).first as Map<String, dynamic>,
    );
    expect((view.view, view.pipelineId), ('rotting', 1));

    final board = DealBoard.fromJson(live('board_blueprint'));
    expect(board.stages.first.requiredFields, ['amount', 'client_id']);
  });

  test('a lead carries its company details and custom values', () {
    final lead = LeadDetail.fromJson({
      ...fixture('lead_detail'),
      'website': 'https://example.com',
      'custom_fields': {'budget': 25},
    });
    expect(lead.website, 'https://example.com');
    expect(lead.customFields, {'budget': '25'});
    expect(
      () => LeadDetail.fromJson(
        {...fixture('lead_detail')}..remove('custom_fields'),
      ),
      throwsA(isA<TypeError>()),
    );
  });
}
