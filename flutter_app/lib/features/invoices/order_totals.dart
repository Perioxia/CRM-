/// What an order comes to before it is saved, worked out as the server does it
/// (`backend/app/services/finance/invoice_totals.py`): in paise, the discount
/// comes off each line pro rata and that line is then taxed, rounding half up.
({num subtotal, num tax, num discount, num total}) orderTotals({
  required List<({int quantity, num unitPrice, num taxRate})> lines,
  num discount = 0,
  num? taxOverride,
}) {
  BigInt paise(num value) => BigInt.from((value * 100).round());
  BigInt half(BigInt numerator, BigInt denominator) =>
      (BigInt.two * numerator + denominator) ~/ (BigInt.two * denominator);
  num rupees(BigInt value) => value.toInt() / 100;

  final amounts = [
    for (final line in lines)
      paise(line.unitPrice) * BigInt.from(line.quantity),
  ];
  final subtotal = amounts.fold(BigInt.zero, (sum, amount) => sum + amount);
  final off = paise(discount);
  var running = BigInt.zero;
  var given = BigInt.zero;
  var tax = BigInt.zero;
  for (final (index, line) in lines.indexed) {
    running += amounts[index];
    final due = subtotal > BigInt.zero && off <= subtotal
        ? half(off * running, subtotal)
        : BigInt.zero;
    final taxable = amounts[index] - (due - given);
    given = due;
    tax += half(taxable * paise(line.taxRate), BigInt.from(10000));
  }
  if (taxOverride != null) tax = paise(taxOverride);
  return (
    subtotal: rupees(subtotal),
    tax: rupees(tax),
    discount: rupees(off),
    total: rupees(subtotal - off + tax),
  );
}
