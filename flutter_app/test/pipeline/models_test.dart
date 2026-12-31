import 'package:flutter_test/flutter_test.dart';
import 'package:perioxia_crm/data/models/account.dart';
import 'package:perioxia_crm/data/models/deal.dart';
import 'package:perioxia_crm/data/models/forecast.dart';
import 'package:perioxia_crm/data/models/quote.dart';

import 'support.dart';

List<Map<String, dynamic>> _items(String name) =>
    (fixture(name)['items'] as List).cast<Map<String, dynamic>>();

void main() {
  test('deals, board and stages parse the captured responses', () {
    final deal = Deal.fromJson(fixture('deal'));
    expect(deal.amount, 125000);
    expect(deal.probability, isNull);
    expect(deal.effectiveProbability, 10);
    expect(deal.missingNextActivity, isTrue);
    expect(deal.nextActivity, isNull);

    final board = DealBoard.fromJson(fixture('board'));
    expect(board.stages.first.name, 'Qualification');
    expect(board.stages.first.total, 2535000);
    expect(board.stages.first.weighted, 253500);
    expect(board.stages.first.deals, isNotEmpty);

    expect(_items('pipelines').map(Pipeline.fromJson).first.isDefault, isTrue);
    expect(_items('stages').map(DealStage.fromJson).first.type, 'open');
    expect(_items('timeline').map(ActivityItem.fromJson).first.kind, 'audit');
    expect(DealScore.fromJson(fixture('score')).hasRules, isFalse);
    expect(DealPrediction.fromJson(fixture('prediction')).isBaseline, isTrue);
  });

  test('a deal without an amount or a date has neither', () {
    final deal = Deal.fromJson({
      ...fixture('deal'),
      'amount': null,
      'expected_close': null,
    });
    expect(deal.amount, isNull);
    expect(deal.expectedClose, isNull);
  });

  test('accounts, quotes and forecast parse the captured responses', () {
    final account = Account.fromJson(fixture('account'));
    expect(account.contactCount, 2);
    expect(account.contacts.first.name, 'Neel Motors');
    expect(account.gstin, isNull);

    final quote = Quote.fromJson(fixture('quote'));
    expect(quote.total, 9437.64);
    expect(quote.tax, 1439.64);
    expect(quote.lines, hasLength(2));
    expect(quote.lines.first.hsn, '9987');
    expect(quote.approvalStatus, isNull);

    final row = ForecastRow.fromJson(_items('forecast').first);
    expect(row.openWeighted, 2984000);
    expect(row.closedRatio, isNull);
  });
}
