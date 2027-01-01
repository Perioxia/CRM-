import 'package:flutter_test/flutter_test.dart';
import 'package:perioxia_crm/features/invoices/order_totals.dart';

void main() {
  const mixed = [
    (quantity: 1, unitPrice: 900, taxRate: 18),
    (quantity: 1, unitPrice: 100, taxRate: 0),
    (quantity: 1, unitPrice: 750, taxRate: 28),
  ];

  test(
    'the discount comes off each line before tax, as the server does it',
    () {
      expect(orderTotals(lines: mixed, discount: 100), (
        subtotal: 1750,
        tax: 350.74,
        discount: 100,
        total: 2000.74,
      ));
    },
  );

  test('a typed tax replaces the line taxes', () {
    expect(
      orderTotals(lines: mixed, discount: 100, taxOverride: 5).total,
      1655,
    );
  });
}
